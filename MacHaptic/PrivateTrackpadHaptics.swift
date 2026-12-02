#if os(macOS)
import Darwin
import Foundation

enum PrivateTrackpadHaptics {
    enum Pattern {
        case preset
        case custom
    }

    private enum Failure: Error {
        case frameworkUnavailable
        case symbolUnavailable(String)
        case noTrackpad
        case openFailed(Int32)
        case waveformCreationFailed
        case playbackFailed(Int32)
    }

    // HapticKey and nospeaker document these reverse-engineered signatures.
    private typealias CreateDeviceList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias IsBuiltIn = @convention(c) (CFTypeRef) -> Bool
    private typealias GetDeviceID = @convention(c) (CFTypeRef, UnsafeMutablePointer<UInt64>) -> Int32
    private typealias CreateActuator = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
    private typealias ActuatorOperation = @convention(c) (CFTypeRef) -> Int32
    private typealias PlayPreset = @convention(c) (CFTypeRef, Int32, UInt32, Float, Float) -> Int32
    private typealias CreateWaveform = @convention(c) (CFDictionary, Int32) -> Unmanaged<CFTypeRef>?
    private typealias PlayWaveform = @convention(c) (CFTypeRef, CFTypeRef, UInt32, Float, Float) -> Int32

    private static let framework = dlopen(
        "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
        RTLD_NOW | RTLD_LOCAL
    )

    static func play(_ pattern: Pattern) async throws {
        let close = try symbol("MTActuatorClose", as: ActuatorOperation.self)
        let actuator = try openTrackpadActuator()
        defer { _ = close(actuator) }

        let amplitude: Float = 1.0
        let result: Int32
        switch pattern {
        case .preset:
            let playPreset = try symbol("MTActuatorActuate", as: PlayPreset.self)
            result = playPreset(actuator, 16, 0, amplitude, 0)
        case .custom:
            let createWaveform = try symbol("MTActuationCreateFromDictionary", as: CreateWaveform.self)
            let playWaveform = try symbol("MTActuationActuate", as: PlayWaveform.self)
            let durationMS = 15.0
            let description: [String: Any] = [
                "BaseWaveform": ["Type": "Gaussian", "Amplitude": 0.0, "DurationMS": durationMS],
                "Tones": [[
                    "Type": "Sine",
                    "Amplitude": 1.0,
                    "DurationMS": durationMS,
                    "DelayMS": 0.0,
                    "FrequencykHz": 0.25,
                ]],
            ]
            guard let waveform = createWaveform(description as CFDictionary, 0)?.takeRetainedValue() else {
                throw Failure.waveformCreationFailed
            }
            result = playWaveform(waveform, actuator, 0, amplitude, 0)
        }

        guard result == 0 else { throw Failure.playbackFailed(result) }

        // Keep the actuator open until the short pulse has finished.
        try await Task.sleep(for: .milliseconds(160))
    }

    private static func openTrackpadActuator() throws -> CFTypeRef {
        let createList = try symbol("MTDeviceCreateList", as: CreateDeviceList.self)
        let isBuiltIn = try symbol("MTDeviceIsBuiltIn", as: IsBuiltIn.self)
        let getDeviceID = try symbol("MTDeviceGetDeviceID", as: GetDeviceID.self)
        let createActuator = try symbol("MTActuatorCreateFromDeviceID", as: CreateActuator.self)
        let open = try symbol("MTActuatorOpen", as: ActuatorOperation.self)

        guard let devices = createList()?.takeRetainedValue() else { throw Failure.noTrackpad }
        var builtInIDs: [UInt64] = []
        var externalIDs: [UInt64] = []

        for index in 0..<CFArrayGetCount(devices) {
            guard let rawDevice = CFArrayGetValueAtIndex(devices, index) else { continue }
            let device = Unmanaged<CFTypeRef>.fromOpaque(rawDevice).takeUnretainedValue()
            var id: UInt64 = 0
            guard getDeviceID(device, &id) == 0 else { continue }
            if isBuiltIn(device) {
                builtInIDs.append(id)
            } else {
                externalIDs.append(id)
            }
        }

        var failure = Failure.noTrackpad
        for id in builtInIDs + externalIDs {
            guard let actuator = createActuator(id)?.takeRetainedValue() else { continue }
            let result = open(actuator)
            if result == 0 { return actuator }
            failure = .openFailed(result)
        }
        throw failure
    }

    private static func symbol<T>(_ name: String, as type: T.Type) throws -> T {
        guard let framework else { throw Failure.frameworkUnavailable }
        guard let address = dlsym(framework, name) else { throw Failure.symbolUnavailable(name) }
        return unsafeBitCast(address, to: type)
    }
}
#endif
