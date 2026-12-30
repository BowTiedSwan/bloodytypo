import Foundation
import IOKit

/// Optional output-only backend for the built-in Force Touch trackpad.
/// These private symbols may change. Never load them in standard mode.
final class DirectTrackpad {
    private typealias Create = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias Connection = @convention(c) (CFTypeRef) -> IOReturn
    private typealias Pulse = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> IOReturn

    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
        RTLD_NOW | RTLD_LOCAL)
    private let device: CFTypeRef
    private let close: Connection
    private let pulse: Pulse

    private static func internalID() -> UInt64? {
        var devices: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleMultitouchDevice"),
                                           &devices) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(devices) }
        while true {
            let service = IOIteratorNext(devices)
            guard service != 0 else { return nil }
            defer { IOObjectRelease(service) }
            func value(_ key: String) -> AnyObject? {
                IORegistryEntryCreateCFProperty(service, key as CFString, nil, 0)?.takeRetainedValue()
            }
            if value("Product") as? String == "Apple Internal Keyboard / Trackpad",
               value("ActuationSupported") as? Bool == true,
               let id = value("Multitouch ID") as? NSNumber {
                return id.uint64Value
            }
        }
    }

    init?() {
        guard let id = Self.internalID(), let library = Self.library,
              let createPtr = dlsym(library, "MTActuatorCreateFromDeviceID"),
              let openPtr = dlsym(library, "MTActuatorOpen"),
              let closePtr = dlsym(library, "MTActuatorClose"),
              let pulsePtr = dlsym(library, "MTActuatorActuate") else { return nil }
        let create = unsafeBitCast(createPtr, to: Create.self)
        let connect = unsafeBitCast(openPtr, to: Connection.self)
        guard let handle = create(id)?.takeRetainedValue(), connect(handle) == KERN_SUCCESS else { return nil }
        device = handle
        close = unsafeBitCast(closePtr, to: Connection.self)
        pulse = unsafeBitCast(pulsePtr, to: Pulse.self)
    }

    deinit { _ = close(device) }

    // Built-in effects only. Leave the undocumented waveform parameters at zero.
    enum Tap: Int32 { case click = 2, light = 4, medium = 5, firm = 6, thud = 16 }

    func send(_ tap: Tap) -> Bool {
        pulse(device, tap.rawValue, 0, 0, 0) == KERN_SUCCESS
    }
}
