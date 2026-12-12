import AudioToolbox
import Combine
import Foundation

/// Watches the output volume and shows a HUD in the island when it changes,
/// the way Alcove brings the system volume overlay into the notch.
/// Reading the volume needs no permission.
@MainActor
final class VolumeMonitor: ObservableObject {
    struct AudioOutput: Identifiable, Equatable {
        let id: AudioObjectID
        let name: String
    }

    @Published private(set) var isVisible = false
    @Published private(set) var level: Double = 0
    @Published private(set) var isMuted = false
    @Published private(set) var outputs: [AudioOutput] = []
    @Published private(set) var currentOutput = AudioObjectID(kAudioObjectUnknown)

    private var device = AudioObjectID(kAudioObjectUnknown)
    private var volumeAddress: AudioObjectPropertyAddress?
    private var muteAddress: AudioObjectPropertyAddress?
    private var volumeBlock: AudioObjectPropertyListenerBlock?
    private var muteBlock: AudioObjectPropertyListenerBlock?
    private var hideTask: Task<Void, Never>?
    private var started = false

    private static let outputScope = kAudioDevicePropertyScopeOutput
    private static let mainElement = kAudioObjectPropertyElementMain

    /// Muted counts as zero, so the bar and the icon always agree.
    var effectiveLevel: Double { isMuted ? 0 : level }

    var symbol: String {
        if isMuted || level < 0.02 { return "speaker.slash.fill" }
        if level < 0.34 { return "speaker.wave.1.fill" }
        if level < 0.7 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }

    func start() {
        guard !started else { return }
        started = true

        var defaultDevice = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: Self.mainElement
        )
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultDevice,
            DispatchQueue.main
        ) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.attach()
            }
        }

        attach()
    }

    // MARK: - Device

    private func attach() {
        detach()
        refreshOutputs()

        device = defaultOutputDevice()
        guard device != AudioObjectID(kAudioObjectUnknown) else {
            level = 0
            isMuted = false
            return
        }

        volumeAddress = resolvedVolumeAddress(on: device)
        muteAddress = isSettable(Self.mute, on: device) ? Self.mute : nil

        level = readVolume()
        isMuted = readMute()

        if var address = volumeAddress {
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.changed()
                }
            }
            if AudioObjectAddPropertyListenerBlock(device, &address, DispatchQueue.main, block) == noErr {
                volumeBlock = block
            }
        }

        if var address = muteAddress {
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.changed()
                }
            }
            if AudioObjectAddPropertyListenerBlock(device, &address, DispatchQueue.main, block) == noErr {
                muteBlock = block
            }
        }
    }

    private func detach() {
        if let block = volumeBlock, var address = volumeAddress {
            AudioObjectRemovePropertyListenerBlock(device, &address, DispatchQueue.main, block)
        }
        if let block = muteBlock, var address = muteAddress {
            AudioObjectRemovePropertyListenerBlock(device, &address, DispatchQueue.main, block)
        }
        volumeBlock = nil
        muteBlock = nil
        volumeAddress = nil
        muteAddress = nil
    }

    private func defaultOutputDevice() -> AudioObjectID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: Self.mainElement
        )
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &device
        )
        return status == noErr ? device : AudioObjectID(kAudioObjectUnknown)
    }

    /// External screens and some USB devices expose the volume on another element.
    private func resolvedVolumeAddress(on device: AudioObjectID) -> AudioObjectPropertyAddress? {
        let candidates = [
            AudioObjectPropertyAddress(
                mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                mScope: Self.outputScope,
                mElement: Self.mainElement
            ),
            AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: Self.outputScope,
                mElement: Self.mainElement
            ),
            AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: Self.outputScope,
                mElement: 1
            )
        ]
        return candidates.first { isSettable($0, on: device) }
    }

    private func isSettable(_ address: AudioObjectPropertyAddress, on device: AudioObjectID) -> Bool {
        var address = address
        var settable = DarwinBoolean(false)
        guard AudioObjectIsPropertySettable(device, &address, &settable) == noErr else { return false }
        return settable.boolValue
    }

    // MARK: - Outputs

    /// Lists the devices that can play sound, so the panel can switch output
    /// (AirPods, screen, interface) without opening System Settings.
    func refreshOutputs() {
        currentOutput = defaultOutputDevice()

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: Self.mainElement
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size
        ) == noErr else { return }

        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        guard count > 0 else {
            outputs = []
            return
        }

        var ids = [AudioObjectID](repeating: AudioObjectID(kAudioObjectUnknown), count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &ids
        ) == noErr else { return }

        outputs = ids.compactMap { id in
            guard hasOutputStreams(id), let name = deviceName(id), !name.isEmpty else { return nil }
            return AudioOutput(id: id, name: name)
        }
    }

    func selectOutput(_ id: AudioObjectID) {
        guard id != currentOutput else { return }

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: Self.mainElement
        )
        var device = id
        let size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            size,
            &device
        ) == noErr else { return }

        attach()
    }

    private func hasOutputStreams(_ device: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: Self.mainElement
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr else {
            return false
        }
        return size > 0
    }

    private func deviceName(_ device: AudioObjectID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: Self.mainElement
        )
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        guard status == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    // MARK: - Values

    private func readVolume() -> Double {
        guard let stored = volumeAddress else { return 0 }
        var address = stored
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        guard status == noErr, value.isFinite else { return 0 }
        return Double(min(max(value, 0), 1))
    }

    private func readMute() -> Bool {
        guard let stored = muteAddress else { return false }
        var address = stored
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr && value != 0
    }

    private func changed() {
        level = readVolume()
        isMuted = readMute()
        flash()
    }

    /// The HUD stays a moment, then the island returns to its compact size.
    private func flash() {
        isVisible = true
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            self?.isVisible = false
        }
    }
}

private extension VolumeMonitor {
    static let mute = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: outputScope,
        mElement: mainElement
    )
}
