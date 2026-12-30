import Foundation
import IOKit

enum RumbleFrequency: Int, CaseIterable, Codable {
    case low = 120, mid = 160, high = 200, highest = 240
    // Whole cycles at each preset. Keep time for the motor to rest between pulses.
    static let durationMS = 75
    static let spacingMS = 175
}

/// Optional output-only backend for the built-in Force Touch trackpad.
/// These private symbols may change. Never load them in standard mode.
final class DirectTrackpad {
    private typealias Create = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias Connection = @convention(c) (CFTypeRef) -> IOReturn
    private typealias Pulse = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> IOReturn
    private typealias MakeWave = @convention(c) (CFDictionary, Int32) -> UnsafeMutableRawPointer?
    private typealias PlayWave = @convention(c) (UnsafeMutableRawPointer, UnsafeMutableRawPointer, UInt32, Float, Float) -> IOReturn

    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
        RTLD_NOW | RTLD_LOCAL)
    private let device: CFTypeRef
    private let close: Connection
    private let pulse: Pulse
    private static let waves: (make: MakeWave, play: PlayWave)? = {
        guard let library, let make = dlsym(library, "MTActuationCreateFromDictionary"),
              let play = dlsym(library, "MTActuationActuate") else { return nil }
        return (unsafeBitCast(make, to: MakeWave.self), unsafeBitCast(play, to: PlayWave.self))
    }()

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

    // Leave the built-in effects' undocumented waveform parameters at zero.
    enum Tap: Int32 { case click = 2, light = 4, medium = 5, firm = 6, thud = 16 }

    func send(_ tap: Tap) -> Bool {
        pulse(device, tap.rawValue, 0, 0, 0) == KERN_SUCCESS
    }

    // Adapted from Cody Collier's No Speaker (MIT, see Resources/NoSpeaker-LICENSE.txt).
    // Submit one finite waveform to the driver; no streaming or per-cycle timer.
    func rumble(_ frequency: RumbleFrequency) -> Bool {
        guard let waves = Self.waves else { return false }
        let ms = Double(RumbleFrequency.durationMS)
        let tone: [String: Any] = [
            "Type": "Sine", "Amplitude": 1.0, "DurationMS": ms,
            "DelayMS": 0.0, "FrequencykHz": Double(frequency.rawValue) / 1000
        ]
        let shape: [String: Any] = [
            "BaseWaveform": ["Type": "Gaussian", "Amplitude": 0.0, "DurationMS": ms],
            "Tones": [tone]
        ]
        guard let wave = waves.make(shape as CFDictionary, 0) else { return false }
        defer { Unmanaged<AnyObject>.fromOpaque(wave).release() }
        let motor = Unmanaged.passUnretained(device).toOpaque()
        return waves.play(wave, motor, 0, 1, 0) == KERN_SUCCESS
    }
}
