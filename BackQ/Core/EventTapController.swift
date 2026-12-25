import AppKit
import CoreGraphics
import Carbon.HIToolbox

struct EngineLifecycle {
    private(set) var generation = 0
    mutating func beginStart() -> Int { generation += 1; return generation }
    mutating func beginStop() -> Int { generation += 1; return generation }
    func accepts(_ value: Int) -> Bool { generation == value }
}

/// Translate the *layout*, never the user's input. An IME exposes its underlying layout.
/// The Command mapping may differ from the plain layout (e.g. Dvorak - QWERTY ⌘).
enum QuitKey {
    @MainActor static func current() -> Int64? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else { return nil }
        return resolve(source, keyboardType: UInt32(LMGetKbdType()))
    }

    static func resolve(_ source: TISInputSource, keyboardType: UInt32) -> Int64? {
        guard let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data), CFDataGetLength(data) >= MemoryLayout<UCKeyboardLayout>.size else {
            return nil
        }
        return withExtendedLifetime((source, data)) {
            let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
            for key in UInt16(0)...127 {
                var state: UInt32 = 0
                var length = 0
                var character: UniChar = 0
                let status = UCKeyTranslate(layout, key, UInt16(kUCKeyActionDown),
                                            UInt32(cmdKey >> 8), keyboardType,
                                            OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                            &state, 1, &length, &character)
                if status == noErr, length == 1, character == 113 || character == 81 {
                    return Int64(key)
                }
            }
            return nil
        }
    }
}

struct QuitDecisionEngine {
    enum Verdict: Equatable { case passThrough, swallow, intercept, blockSelfQuit }
    private var consumedKey: Int64?

    mutating func release(_ key: Int64) {
        if consumedKey == key { consumedKey = nil }
    }

    /// Laziness is intentional. Ordinary typing and repeats must not query LaunchServices.
    mutating func decide(keycode: Int64, flags: CGEventFlags, isRepeat: Bool,
                         config: EventTapController.Config, target: () -> String?) -> Verdict {
        if !isRepeat { release(keycode) }
        guard config.enabled, flags.contains(.maskCommand),
              flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskSecondaryFn]).isEmpty
        else { return .passThrough }
        if isRepeat { return consumedKey == keycode ? .swallow : .passThrough }
        guard keycode == config.quitKey, let id = target(), !id.isEmpty else { return .passThrough }
        if id == config.selfBundleID {
            guard config.blockSelfQuit else { return .passThrough }
            consumedKey = keycode
            return .blockSelfQuit
        }
        guard config.includes(id) else { return .passThrough }
        consumedKey = keycode
        return .intercept
    }
}

/// A positive but stale PID is not an invitation to quit a different foreground app.
enum QuitTarget {
    static func resolve<T>(_ rawPID: Int64, lookup: (pid_t) -> T?, front: () -> T?) -> T? {
        if rawPID == 0 { return front() }
        guard let pid = pid_t(exactly: rawPID), pid > 0 else { return nil }
        return lookup(pid)
    }

    static func application(for event: CGEvent) -> NSRunningApplication? {
        let value = event.getIntegerValueField(.eventTargetUnixProcessID)
        let app = resolve(value, lookup: { NSRunningApplication(processIdentifier: $0) },
                          front: { NSWorkspace.shared.frontmostApplication })
        guard let app, app.processIdentifier > 0, !app.isTerminated,
              let id = app.bundleIdentifier, !id.isEmpty else { return nil }
        return app
    }
}

@MainActor
protocol TapDriving: AnyObject {
    var onStateChange: ((EventTapController.State) -> Void)? { get set }
    var onIntercept: ((NSRunningApplication) -> Void)? { get set }
    var onSelfQuitBlocked: (() -> Void)? { get set }
    func apply(_ config: EventTapController.Config)
    func stop()
}

/// Owner and all UI callbacks stay on the main actor. Every start has its own port,
/// run loop and held-key state. A stopped session cannot send a queued quit.
@MainActor
final class EventTapController: TapDriving {
    enum Mode: String { case global, list }
    struct Config: Equatable {
        var enabled = false
        var quitKey: Int64?
        var mode: Mode = .global
        var bundleIDs: Set<String> = []
        var protectedBundleIDs: Set<String> = []
        var selfBundleID = Bundle.main.bundleIdentifier ?? "com.julian.backq"
        var blockSelfQuit = false

        func includes(_ id: String) -> Bool {
            guard enabled, id != selfBundleID, !protectedBundleIDs.contains(id) else { return false }
            return mode == .global ? !bundleIDs.contains(id) : bundleIDs.contains(id)
        }
    }
    enum State { case stopped, running, failed }
    var onIntercept: ((NSRunningApplication) -> Void)?
    var onSelfQuitBlocked: (() -> Void)?
    var onStateChange: ((State) -> Void)?
    private var worker: TapWorker?
    private var life = EngineLifecycle()

    func apply(_ config: Config) {
        guard config.enabled, config.quitKey != nil else {
            stop()
            if config.enabled { onStateChange?(.failed) }
            return
        }
        if let worker {
            worker.update(config)
            return
        }
        let generation = life.beginStart()
        let session = TapWorker(config: config) { [weak self] message in
            guard let self, self.life.accepts(generation) else { return }
            switch message {
            case .started: self.onStateChange?(.running)
            case .failed:
                self.worker = nil
                _ = self.life.beginStop()
                self.onStateChange?(.failed)
            case .blocked(let revision):
                if self.worker?.accepts(revision) == true { self.onSelfQuitBlocked?() }
            case .quit(let app, let revision):
                if self.worker?.accepts(revision) == true { self.onIntercept?(app) }
            }
        }
        worker = session
        session.start()
    }

    func stop() {
        _ = life.beginStop()
        worker?.cancel()
        worker = nil
        onStateChange?(.stopped)
    }

    deinit { worker?.cancel() }
}

/// Only the worker thread touches the port, decision and timeout timestamp.
/// The lock protects the config, cancellation, revision and published run loop.
private final class TapWorker: @unchecked Sendable {
    enum Message: Sendable {
        case started, failed, blocked(Int), quit(NSRunningApplication, Int)
    }
    private let send: @MainActor @Sendable (Message) -> Void
    private let lock = NSLock()
    private var config: EventTapController.Config
    private var revision = 0
    private var cancelled = false
    private var loop: CFRunLoop?
    private var port: CFMachPort?
    private var decision = QuitDecisionEngine()
    private var lastRecovery: TimeInterval?

    init(config: EventTapController.Config, send: @escaping @MainActor @Sendable (Message) -> Void) {
        self.config = config
        self.send = send
    }

    func update(_ value: EventTapController.Config) {
        lock.withLock {
            if config != value { revision += 1; config = value }
        }
    }

    func accepts(_ value: Int) -> Bool {
        lock.withLock { !cancelled && revision == value }
    }

    func cancel() {
        let running = lock.withLock {
            cancelled = true
            return loop
        }
        if let running {
            CFRunLoopPerformBlock(running, CFRunLoopMode.defaultMode.rawValue) {
                CFRunLoopStop(CFRunLoopGetCurrent())
            }
            CFRunLoopWakeUp(running)
        }
    }

    func start() {
        let thread = Thread { [self] in run() }
        thread.name = "com.julian.backq.eventtap"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func post(_ message: Message) {
        DispatchQueue.main.async { [send] in send(message) }
    }

    private func run() {
        defer {
            let failed = lock.withLock {
                loop = nil
                let failed = !cancelled
                cancelled = true
                return failed
            }
            if failed { post(.failed) }
        }
        guard !lock.withLock({ cancelled }) else { return }
        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
                 | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: { _, type, event, pointer in
                guard let pointer else { return Unmanaged.passUnretained(event) }
                let session = Unmanaged<TapWorker>.fromOpaque(pointer).takeUnretainedValue()
                let consume = autoreleasepool { session.consume(type, event) }
                return consume ? nil : Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }
        port = tap
        defer { CFMachPortInvalidate(tap); port = nil }
        guard let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return }
        defer { CFRunLoopSourceInvalidate(source) }
        let current = CFRunLoopGetCurrent()!
        CFRunLoopAddSource(current, source, .commonModes)
        guard lock.withLock({ loop = current; return !cancelled }) else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        guard CGEvent.tapIsEnabled(tap: tap) else { return }
        post(.started)
        CFRunLoopRun()
    }

    private func consume(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            let now = ProcessInfo.processInfo.systemUptime
            decision = QuitDecisionEngine()
            guard type == .tapDisabledByTimeout, let port,
                  !lock.withLock({ cancelled }), now - (lastRecovery ?? -.infinity) >= 1 else {
                CFRunLoopStop(CFRunLoopGetCurrent())
                return false
            }
            lastRecovery = now
            CGEvent.tapEnable(tap: port, enable: true)
            if !CGEvent.tapIsEnabled(tap: port) { CFRunLoopStop(CFRunLoopGetCurrent()) }
            return false
        }
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyUp { decision.release(key); return false }
        guard type == .keyDown else { return false }
        let (cfg, version, inactive) = lock.withLock { (config, revision, cancelled) }
        guard !inactive else { return false }
        var app: NSRunningApplication?
        let verdict = decision.decide(keycode: key, flags: event.flags,
                                      isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
                                      config: cfg) {
            app = QuitTarget.application(for: event)
            return app?.bundleIdentifier
        }
        switch verdict {
        case .passThrough: return false
        case .swallow: return true
        case .blockSelfQuit:
            guard accepts(version) else { return false }
            post(.blocked(version))
        case .intercept:
            guard let app, accepts(version) else { return false }
            post(.quit(app, version))
        }
        return true
    }
}
