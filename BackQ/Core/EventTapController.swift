import AppKit
import CoreGraphics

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

    /// Called on the tap thread with the pid of the app whose ⌘Q was swallowed.
    var onIntercept: ((pid_t) -> Void)?
    /// Called on the tap thread when ⌘Q was blocked because the target is BackQ
    /// itself and the "⌘Q never quits BackQ" guard is on.
    var onSelfQuitBlocked: (() -> Void)?
    /// Always called on the main thread.
    var onStateChange: ((State) -> Void)?

    private let lock = NSLock()
    private var config = Config()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var threadRunLoop: CFRunLoop?
    private var thread: Thread?
    /// When the last ⌘Q was intercepted. Used to swallow auto-repeat for a moment
    /// after a quit, so a held key cannot chain-quit the app that becomes frontmost.
    /// Only touched on the tap thread.
    private var lastInterceptAt: CFAbsoluteTime = 0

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
            report(.failed)
            return
        }
        tap = newTap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        runLoopSource = source
        lock.unlock()

        let worker = Thread { [weak self] in
            guard let self else { return }
            let runLoop = CFRunLoopGetCurrent()
            self.lock.lock()
            self.threadRunLoop = runLoop
            self.lock.unlock()
            CFRunLoopAddSource(runLoop, source, .commonModes)
            CGEvent.tapEnable(tap: newTap, enable: true)
            self.report(.running)
            CFRunLoopRun()
        }
        worker.name = "com.julian.backq.eventtap"
        worker.qualityOfService = .userInteractive
        thread = worker
        worker.start()
    }

    func stop() {
        lock.lock()
        guard let currentTap = tap else {
            lock.unlock()
            return
        }
        CGEvent.tapEnable(tap: currentTap, enable: false)
        if let source = runLoopSource {
            CFRunLoopSourceInvalidate(source)
        }
        if let runLoop = threadRunLoop {
            CFRunLoopStop(runLoop)
        }
        CFMachPortInvalidate(currentTap)
        tap = nil
        runLoopSource = nil
        threadRunLoop = nil
        thread = nil
        lock.unlock()
        report(.stopped)
    }

    private func report(_ state: State) {
        DispatchQueue.main.async { [weak self] in
            self?.onStateChange?(state)
        }
    }

    fileprivate func handle(type: CGEventType, event: CGEvent?) -> Unmanaged<CGEvent>? {
        guard let event else { return nil }

        // The system may disable a tap that stalls; re-enable immediately.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            lock.lock()
            let currentTap = tap
            lock.unlock()
            if let currentTap {
                CGEvent.tapEnable(tap: currentTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        // kVK_ANSI_Q == 12. This is the only keycode BackQ ever looks at.
        guard event.getIntegerValueField(.keyboardEventKeycode) == 12 else {
            return Unmanaged.passUnretained(event)
        }

        // Exact ⌘Q only: never touch ⌘⇧Q / ⌘⌥Q / ⌘⌃Q or plain Q.
        let flags = event.flags
        guard flags.contains(.maskCommand),
              !flags.contains(.maskShift),
              !flags.contains(.maskAlternate),
              !flags.contains(.maskControl) else {
            return Unmanaged.passUnretained(event)
        }

        lock.lock()
        let cfg = config
        lock.unlock()
        guard cfg.enabled else {
            return Unmanaged.passUnretained(event)
        }

        guard let front = NSWorkspace.shared.frontmostApplication,
              let bundleID = front.bundleIdentifier else {
            return Unmanaged.passUnretained(event)
        }
        let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0

        // Optional guard: ⌘Q must not quit BackQ itself. Applies only while
        // BackQ is frontmost (window open); when the guard is off, the event
        // passes through and the system quits the app as usual.
        if bundleID == cfg.selfBundleID {
            guard cfg.blockSelfQuit else { return Unmanaged.passUnretained(event) }
            if !isRepeat { onSelfQuitBlocked?() }  // beep once, not on every repeat
            return nil
        }

        if cfg.protectedBundleIDs.contains(bundleID) {
            return Unmanaged.passUnretained(event)
        }

        // Scope first, auto-repeat second: an app that is not intercepted must
        // receive the *whole* held-key stream, otherwise its own long-press ⁄
        // repeat-count shortcut (the reason BackQ exists) silently breaks.
        var inScope: Bool
        switch cfg.mode {
        case .global: inScope = !cfg.bundleIDs.contains(bundleID)
        case .list:   inScope = cfg.bundleIDs.contains(bundleID)
        }
        guard inScope else {
            // Still swallow repeats briefly after an intercept: the target app
            // just quit, this repeat may now reach a different front app and
            // would otherwise chain-quit it.
            if isRepeat, CFAbsoluteTimeGetCurrent() - lastInterceptAt < 1.0 {
                return nil
            }
            return Unmanaged.passUnretained(event)
        }

        // Holding ⌘Q must not chain-quit apps: swallow auto-repeat silently.
        if isRepeat { return nil }

        lastInterceptAt = CFAbsoluteTimeGetCurrent()
        onIntercept?(front.processIdentifier)
        return nil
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