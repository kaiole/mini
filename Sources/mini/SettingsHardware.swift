import Foundation
import IOKit.hid
import IOKit.ps
import LocalAuthentication

struct SettingsHardware: Equatable {
    enum Login { case password, touchID }

    let battery: Bool
    let login: Login?
    let appleSilicon: Bool
    let mouse: Bool
    let trackpad: Bool

    fileprivate static func current(_ manager: IOHIDManager) -> SettingsHardware {
        let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []
        // The built-in trackpad advertises both the mouse and touchpad usages.
        let trackpads = devices.filter { IOHIDDeviceConformsTo($0, UInt32(kHIDPage_Digitizer), UInt32(kHIDUsage_Dig_TouchPad)) }
        let touchID = LAEnvironment.currentUser.state.biometry?.biometryType == .touchID
        let login: Login? = NSUserName() == "Guest" ? nil : (touchID ? .touchID : .password)
        return SettingsHardware(battery: hasBattery, login: login, appleSilicon: isAppleSilicon,
                                mouse: devices.count > trackpads.count, trackpad: !trackpads.isEmpty)
    }

    private static let isAppleSilicon: Bool = {
        var arm64: Int32 = 0
        var size = MemoryLayout.size(ofValue: arm64)
        sysctlbyname("hw.optional.arm64", &arm64, &size, nil, 0)
        return arm64 == 1
    }()

    private static let hasBattery: Bool = {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [AnyObject] else { return false }
        return sources.contains { source in
            let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any]
            return info?[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
        }
    }()
}

@MainActor
final class SettingsDevices: NSObject, LAEnvironment.Observer {
    private var manager: IOHIDManager?
    private var hardware: SettingsHardware?
    private(set) var panes: [SettingsPane] = []
    var onChange: () -> Void = {}

    // The app delegate owns this callback context for the life of the process. No device is opened.
    func start() {
        guard manager == nil else { return }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        self.manager = manager
        IOHIDManagerSetDeviceMatchingMultiple(manager, [
            [kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop, kIOHIDDeviceUsageKey: kHIDUsage_GD_Mouse],
            [kIOHIDDeviceUsagePageKey: kHIDPage_Digitizer, kIOHIDDeviceUsageKey: kHIDUsage_Dig_TouchPad],
        ] as CFArray)
        let changed: IOHIDDeviceCallback = { context, _, _, _ in
            guard let context else { return }
            let devices = Unmanaged<SettingsDevices>.fromOpaque(context).takeUnretainedValue()
            // IOKit removes the device from IOHIDManagerCopyDevices only after the callback returns.
            DispatchQueue.main.async { devices.refresh() }
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, changed, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, changed, context)
        IOHIDManagerSetDispatchQueue(manager, .main)
        IOHIDManagerSetCancelHandler(manager) { withExtendedLifetime(manager) {} }
        IOHIDManagerActivate(manager)
        LAEnvironment.currentUser.addObserver(self)
        refresh()
    }

    func stop() {
        guard let manager else { return }
        LAEnvironment.currentUser.removeObserver(self)
        IOHIDManagerCancel(manager)
        self.manager = nil
        hardware = nil
        panes = []
    }

    nonisolated func environment(_ environment: LAEnvironment, stateDidChangeFromOldState oldState: LAEnvironment.State) {
        guard oldState.biometry?.biometryType != environment.state.biometry?.biometryType else { return }
        DispatchQueue.main.async { self.refresh() }
    }

    private func refresh() {
        guard let manager else { return }
        let current = SettingsHardware.current(manager)
        guard hardware != current else { return }
        let initial = hardware == nil
        hardware = current
        panes = SettingsPane.destinations(for: current).filter(\.isInstalled)
        if !initial { onChange() }
    }
}
