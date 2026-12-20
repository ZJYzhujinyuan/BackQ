import AppKit
import CoreGraphics
import os

/// Pure start/stop bookkeeping for the event tap.
///
/// Every `start()` and `stop()` bumps the generation. State reports carry the
/// generation they were produced in, and a report is only delivered while its
/// generation is still current. That keeps a late "running" from a previous
/// start from overwriting a newer "stopped" (and vice versa) in the UI.
///
/// Deliberately free of CoreGraphics/AppKit so it can be unit-tested without
/// accessibility permission.
struct EngineLifecycle {
    private(set) var generation: Int = 0

    mutating func beginStart() -> Int {
        generation += 1
        return generation
    }

    mutating func beginStop() -> Int {
        generation += 1
        return generation
    }

    /// True when `gen` still identifies the current start/stop cycle.
    func accepts(_ gen: Int) -> Bool {
        gen == generation
    }
}

/// Pure ⌘Q decision table. Deliberately free of CoreGraphics/AppKit so the
/// whole interception matrix can be unit-tested without accessibility permission.
struct QuitDecisionEngine {
    enum Verdict: Equatable {
        case passThrough     // let the system deliver the event untouched
        case swallow         // consume the event silently
        case intercept       // consume and send a standard quit to the target app
        case blockSelfQuit   // consume and beep once (⌘Q on BackQ itself, guard on)
    }

    /// Keep swallowing repeats for a moment after a takeover so a held key
    /// cannot chain-quit the app that becomes frontmost next.
    static let repeatWindow: Double = 1.0

    private var lastInterceptAt: Double?

    mutating func decide(
        keycode: Int64,
        command: Bool,
        shift: Bool,
        option: Bool,
        control: Bool,
        isRepeat: Bool,
        targetBundleID: String?,
        config: EventTapController.Config,
        now: Double
    ) -> Verdict {
        // kVK_ANSI_Q == 12 is the only key BackQ ever looks at; exact ⌘Q only.
        guard keycode == 12,
              command, !shift, !option, !control,
              config.enabled,
              let bundleID = targetBundleID else {
            return .passThrough
        }

        if bundleID == config.selfBundleID {
            guard config.blockSelfQuit else { return .passThrough }
            return isRepeat ? .swallow : .blockSelfQuit
        }

        if config.protectedBundleIDs.contains(bundleID) {
            return .passThrough
        }

        // Scope first, auto-repeat second: an app that is not intercepted must
        // receive the *whole* held-key stream, otherwise its own long-press
        // repeat-count shortcut (the reason BackQ exists) silently breaks.
        let inScope: Bool
        switch config.mode {
        case .global: inScope = !config.bundleIDs.contains(bundleID)
        case .list:   inScope = config.bundleIDs.contains(bundleID)
        }
        guard inScope else {
            // Still swallow repeats briefly after an intercept: the target app
            // just quit, this repeat may now reach a different front app and
            // would otherwise chain-quit it.
            if isRepeat, let last = lastInterceptAt, now - last < Self.repeatWindow {
                return .swallow
            }
            return .passThrough
        }

        // Holding ⌘Q must not chain-quit apps: swallow auto-repeat silently.
        if isRepeat { return .swallow }

        lastInterceptAt = now
        return .intercept
    }
}

/// System-wide ⌘Q interception engine.
///
/// Design notes:
/// - Active filter tap on the session event stream; only keyDown events are observed.
/// - The callback inspects exactly one combination (keycode Q + Command). Every other
///   event passes through untouched. No keystroke content is ever read or stored.
/// - Matching events are swallowed and the target pid is handed to `onIntercept`,
///   which performs a *standard* quit (NSRunningApplication.terminate) on the main thread.
/// - The tap runs on a dedicated thread so UI stalls can never delay key handling.
final class EventTapController {
    enum Mode: String {
        case global
        case list
    }

    struct Config {
        var enabled: Bool = false
        var mode: Mode = .global
        /// Exclusion set in global mode, inclusion set in list mode.
        var bundleIDs: Set<String> = []
        var protectedBundleIDs: Set<String> = []
        /// Our own bundle ID, so ⌘Q can optionally be blocked for BackQ itself.
        var selfBundleID: String = Bundle.main.bundleIdentifier ?? "com.julian.backq"
        /// "⌘Q never quits BackQ" guard. Off by default.
        var blockSelfQuit: Bool = false
    }

    enum State {
        case stopped
        case running
        case failed
    }

    /// Called on the tap thread with the pid *and* bundle ID of the app whose
    /// ⌘Q was swallowed. The bundle ID lets the quit path verify the pid still
    /// belongs to the same app (pids get reused).
    var onIntercept: ((pid_t, String) -> Void)?
    /// Called on the tap thread when ⌘Q was blocked because the target is BackQ
    /// itself and the "⌘Q never quits BackQ" guard is on.
    var onSelfQuitBlocked: (() -> Void)?
    /// Always called on the main thread.
    var onStateChange: ((State) -> Void)?

    private let lock = NSLock()
    private let logger = Logger(subsystem: "com.julian.backq", category: "tap")
    private var config = Config()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var threadRunLoop: CFRunLoop?
    private var thread: Thread?
    /// Start/stop generation bookkeeping. Every state report carries the
    /// generation it belongs to, so a late "running" from a previous start can
    /// never overwrite a newer "stopped" in the UI.
    private var lifecycle = EngineLifecycle()
    /// Pure ⌘Q decision state. Only touched on the tap thread.
    private var decision = QuitDecisionEngine()

    func updateConfig(_ newConfig: Config) {
        lock.lock()
        config = newConfig
        lock.unlock()
    }

    func start() {
        lock.lock()
        guard tap == nil else {
            lock.unlock()
            return
        }
        let gen = lifecycle.beginStart()
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: backqEventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            lock.unlock()
            logger.error("tapCreate failed (accessibility not granted?)")
            report(.failed, generation: gen)
            return
        }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0) else {
            lock.unlock()
            logger.error("CFMachPortCreateRunLoopSource failed")
            CFMachPortInvalidate(newTap)
            report(.failed, generation: gen)
            return
        }
        tap = newTap
        runLoopSource = source
        lock.unlock()

        let worker = Thread { [weak self] in
            guard let self else { return }
            let runLoop = CFRunLoopGetCurrent()

            // A stop() may already have happened between start() and this thread
            // waking up. Register only if this start is still the current one.
            self.lock.lock()
            let alive = self.lifecycle.generation == gen && self.tap == newTap
            if alive {
                self.threadRunLoop = runLoop
            }
            self.lock.unlock()
            guard alive else {
                self.logger.debug("event tap thread superseded before it started")
                return
            }

            CFRunLoopAddSource(runLoop, source, .commonModes)

            // tapEnable can fail (e.g. permission revoked). Report that instead
            // of claiming to be running.
            CGEvent.tapEnable(tap: newTap, enable: true)
            guard CGEvent.tapIsEnabled(tap: newTap) else {
                self.logger.error("tapEnable failed on start")
                self.fail(generation: gen, tap: newTap, source: source)
                return
            }
            self.report(.running, generation: gen)
            CFRunLoopRun()
        }
        worker.name = "com.julian.backq.eventtap"
        worker.qualityOfService = .userInteractive
        thread = worker
        worker.start()
    }

    func stop() {
        lock.lock()
        let gen = lifecycle.beginStop()
        let currentTap = tap
        let source = runLoopSource
        let runLoop = threadRunLoop
        tap = nil
        runLoopSource = nil
        threadRunLoop = nil
        thread = nil
        lock.unlock()

        if let currentTap {
            CGEvent.tapEnable(tap: currentTap, enable: false)
            CFMachPortInvalidate(currentTap)
        }
        if let source {
            CFRunLoopSourceInvalidate(source)
        }
        if let runLoop {
            CFRunLoopStop(runLoop)
        }
        report(.stopped, generation: gen)
    }

    /// Clears the engine after tapEnable/tapCreate failed and reports the failure
    /// for that generation only.
    private func fail(generation gen: Int, tap failedTap: CFMachPort, source: CFRunLoopSource) {
        var runLoopToStop: CFRunLoop?
        lock.lock()
        if lifecycle.generation == gen, tap == failedTap {
            runLoopToStop = threadRunLoop
            tap = nil
            runLoopSource = nil
            threadRunLoop = nil
            thread = nil
        }
        lock.unlock()
        CFRunLoopSourceInvalidate(source)
        CFMachPortInvalidate(failedTap)
        if let runLoopToStop {
            CFRunLoopStop(runLoopToStop)
        }
        report(.failed, generation: gen)
    }

    private func report(_ state: State, generation gen: Int) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let current = self.lifecycle.generation
            self.lock.unlock()
            guard gen == current else { return }
            self.onStateChange?(state)
        }
    }

    fileprivate func handle(type: CGEventType, event: CGEvent?) -> Unmanaged<CGEvent>? {
        guard let event else { return nil }

        // The system may disable a tap that stalls; re-enable immediately.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            lock.lock()
            let currentTap = tap
            let currentSource = runLoopSource
            let gen = lifecycle.generation
            lock.unlock()
            if let currentTap, let currentSource {
                CGEvent.tapEnable(tap: currentTap, enable: true)
                if CGEvent.tapIsEnabled(tap: currentTap) {
                    logger.debug("event tap re-enabled after system disable")
                } else {
                    // Permission is gone or the port is dead. Clear every piece
                    // of engine state through fail() so a later retry can start
                    // a fresh tap instead of hitting `guard tap == nil`.
                    logger.error("event tap could not be re-enabled; clearing engine for retry")
                    fail(generation: gen, tap: currentTap, source: currentSource)
                }
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        lock.lock()
        let cfg = config
        lock.unlock()

        let target = targetApplication(for: event)
        let flags = event.flags
        let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0

        let verdict = decision.decide(
            keycode: event.getIntegerValueField(.keyboardEventKeycode),
            command: flags.contains(.maskCommand),
            shift: flags.contains(.maskShift),
            option: flags.contains(.maskAlternate),
            control: flags.contains(.maskControl),
            isRepeat: isRepeat,
            targetBundleID: target?.bundleIdentifier,
            config: cfg,
            now: CFAbsoluteTimeGetCurrent()
        )

        switch verdict {
        case .passThrough:
            return Unmanaged.passUnretained(event)
        case .swallow:
            return nil
        case .blockSelfQuit:
            onSelfQuitBlocked?()  // beep once, not on every repeat
            return nil
        case .intercept:
            guard let target, let bundleID = target.bundleIdentifier else {
                return Unmanaged.passUnretained(event)
            }
            onIntercept?(target.processIdentifier, bundleID)
            return nil
        }
    }

    /// The app this key event is addressed to. The event's target pid is more
    /// accurate than `NSWorkspace.frontmostApplication` when apps switch
    /// quickly; fall back to the frontmost app for synthetic events without one.
    private func targetApplication(for event: CGEvent) -> NSRunningApplication? {
        let pid = pid_t(event.getIntegerValueField(.eventTargetUnixProcessID))
        if pid > 0,
           let app = NSRunningApplication(processIdentifier: pid),
           !app.isTerminated,
           app.bundleIdentifier != nil {
            return app
        }
        return NSWorkspace.shared.frontmostApplication
    }
}

private func backqEventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let controller = Unmanaged<EventTapController>.fromOpaque(userInfo).takeUnretainedValue()
    return controller.handle(type: type, event: event)
}