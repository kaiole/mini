import Foundation
import ServiceManagement

/// Launch at login, as a launch agent inside mini.app that starts mini with --login.
/// See docs/spec/configuration.md#a-login-launch-says-so.
@MainActor
enum LoginItem {
    nonisolated static let agent = "com.kaiole.mini.login.plist"
    private static let approval = "Allow mini in System Settings → General → Login Items & Extensions to launch it at login."

    /// Brings macOS in line with launch_at_login; returns what went wrong, for the message line.
    static func apply(_ wanted: Bool) -> String? {
        guard Bundle.main.bundleIdentifier != nil else {
            return wanted ? "launch_at_login works only when mini runs from mini.app." : nil
        }
        let service = SMAppService.agent(plistName: agent)
        if wanted {
            if service.status == .enabled { return nil }
            do {
                try service.register()
            } catch {
                if service.status == .requiresApproval { return approval }
                return "macOS did not add mini to Login Items: \(error.localizedDescription)"
            }
            return service.status == .requiresApproval ? approval : nil
        }
        guard service.status == .enabled || service.status == .requiresApproval else { return nil }
        do {
            try service.unregister()
        } catch {
            return "macOS did not remove mini from Login Items: \(error.localizedDescription)"
        }
        return nil
    }

    /// What macOS has for the login item now. The answer comes from another process.
    nonisolated static func status() -> SMAppService.Status {
        SMAppService.agent(plistName: agent).status
    }

    /// The message once the user may have changed mini's entry in System Settings: none when macOS
    /// agrees with launch_at_login, the request for approval when that is what is missing, and
    /// otherwise the one there was.
    static func message(wanted: Bool, status: SMAppService.Status, current: String?) -> String? {
        switch (wanted, status) {
        case (true, .enabled), (false, .notRegistered), (false, .notFound): nil
        case (true, .requiresApproval): approval
        default: current
        }
    }
}
