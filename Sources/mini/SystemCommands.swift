import Carbon
import Foundation
import IOKit.pwr_mgt

enum SystemCommands {
    typealias LockScreen = @convention(c) () -> Int32

    /// Apple does not document login.framework. No documented call that locks the session was found.
    static let lockScreen: LockScreen? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY),
              let symbol = dlsym(handle, "SACLockScreenImmediate") else { return nil }
        return unsafeBitCast(symbol, to: LockScreen.self)
    }()

    static let pmset = "/usr/bin/pmset"
    static let canRunPmset = FileManager.default.isExecutableFile(atPath: pmset)

    /// Runs pmset with one argument, such as "sleepnow", and reports whether it succeeded.
    static func pmset(_ argument: String, completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: pmset)
        process.arguments = [argument]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { process in
            let succeeded = process.terminationStatus == 0
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(succeeded) } }
        }
        do {
            try process.run()
        } catch {
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(false) } }
        }
    }
}

enum PowerCommand: Sendable {
    case restart, shutDown, logOut

    var title: String {
        switch self {
        case .restart: "Restart"
        case .shutDown: "Shut Down"
        case .logOut: "Log Out"
        }
    }

    var question: String {
        switch self {
        case .restart: "Restart the Mac? Press Return to restart, or Escape to cancel."
        case .shutDown: "Shut down the Mac? Press Return to shut down, or Escape to cancel."
        case .logOut: "Log out of \(NSFullUserName())? Press Return to log out, or Escape to cancel."
        }
    }

    /// The requests that skip loginwindow's own dialog but still ask each app to quit, so an
    /// app can ask to save, or cancel.
    private var eventID: AEEventID {
        switch self {
        case .restart: AEEventID(kAERestart)
        case .shutDown: AEEventID(kAEShutDown)
        case .logOut: AEEventID(kAEReallyLogOut)
        }
    }

    /// Sends the request to loginwindow, off the main thread, and reports what went wrong.
    func send(completion: @escaping @MainActor @Sendable (String?) -> Void) {
        let eventID = eventID
        DispatchQueue.global(qos: .userInitiated).async {
            let target = NSAppleEventDescriptor(bundleIdentifier: "com.apple.loginwindow")
            let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: eventID,
                                               targetDescriptor: target, returnID: AEReturnID(kAutoGenerateReturnID),
                                               transactionID: AETransactionID(kAnyTransactionID))
            var failure: String?
            do {
                _ = try event.sendEvent(options: [.noReply], timeout: 10)
            } catch {
                failure = "macOS did not accept the request: \(error.localizedDescription)"
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(failure) } }
        }
    }
}

/// Holds off idle system sleep while a session is on.
@MainActor
final class Caffeine {
    private var assertion: IOPMAssertionID?

    var isOn: Bool { assertion != nil }

    /// macOS releases an assertion when the process that holds it exits, crashes included.
    func start() -> Bool {
        guard assertion == nil else { return true }
        var id = IOPMAssertionID(0)
        let status = IOPMAssertionCreateWithName("PreventUserIdleSystemSleep" as CFString,
                                                 IOPMAssertionLevel(kIOPMAssertionLevelOn), "mini Caffeine" as CFString, &id)
        guard status == kIOReturnSuccess else { return false }
        assertion = id
        return true
    }

    func stop() {
        guard let assertion else { return }
        IOPMAssertionRelease(assertion)
        self.assertion = nil
    }
}
