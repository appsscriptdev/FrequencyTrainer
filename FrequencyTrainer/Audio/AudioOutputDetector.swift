import Foundation
import AVFoundation
import Combine
#if os(macOS)
import CoreAudio
#endif

// MARK: - Audio Output Route Classification

enum AudioOutputRouteKind: String, Codable, Equatable, Sendable {
    case internalSpeaker = "Internal Speaker"
    case headphonesOrExternal = "Headphones / External Audio"

    /// Recommended minimum frequency (Hz) to avoid inaudible sub-bass on tiny internal speakers
    var recommendedMinFrequencyHz: Double {
        switch self {
        case .internalSpeaker:
            #if os(iOS)
            return 100.0 // iPhone/iPad built-in speakers roll off sharply below ~100 Hz
            #else
            return 85.0  // Mac built-in speakers roll off below ~85 Hz
            #endif
        case .headphonesOrExternal:
            return 20.0
        }
    }

    var iconName: String {
        switch self {
        case .internalSpeaker:
            #if os(iOS)
            return "iphone.gen3.radiowaves.left.and.right"
            #else
            return "laptopcomputer"
            #endif
        case .headphonesOrExternal:
            return "headphones"
        }
    }
}

// MARK: - AudioOutputDetector

@MainActor
final class AudioOutputDetector: ObservableObject {
    @Published private(set) var routeKind: AudioOutputRouteKind = .internalSpeaker
    @Published private(set) var deviceName: String = "Built-in Speaker"
    /// When enabled (default), automatically raises the low-frequency floor to 85-100 Hz on internal speakers
    @Published var autoProtectInternalSpeakerLowEnd: Bool = true

    private var pollTimer: Timer?

    init() {
        refreshOutputRoute()
        startMonitoringRouteChanges()
    }

    /// Effective minimum frequency floor based on detected hardware route
    var effectiveMinFrequencyFloor: Double {
        guard autoProtectInternalSpeakerLowEnd else { return 20.0 }
        return routeKind.recommendedMinFrequencyHz
    }

    var isInternalSpeakerProtectionActive: Bool {
        autoProtectInternalSpeakerLowEnd && routeKind == .internalSpeaker
    }

    var statusSummaryText: String {
        if isInternalSpeakerProtectionActive {
            return "\(deviceName) • Low-End Guard ≥ \(Int(effectiveMinFrequencyFloor)) Hz"
        } else {
            return "\(deviceName) • Full Range (20 Hz – 20 kHz)"
        }
    }

    private func applyDetectedRoute(kind: AudioOutputRouteKind, name: String) {
        if routeKind != kind {
            routeKind = kind
        }
        if deviceName != name {
            deviceName = name
        }
    }

    func refreshOutputRoute() {
        #if os(iOS)
        detectIOSOutputRoute()
        #elseif os(macOS)
        detectMacOSOutputRoute()
        #endif
    }

    private func startMonitoringRouteChanges() {
        #if os(iOS)
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshOutputRoute()
            }
        }
        #elseif os(macOS)
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshOutputRoute()
            }
        }
        #endif
    }

    #if os(iOS)
    private func detectIOSOutputRoute() {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs

        guard !outputs.isEmpty else {
            applyDetectedRoute(kind: .internalSpeaker, name: "iPhone Speaker")
            return
        }

        // Check if any output is external (Headphones, AirPods/Bluetooth, USB, AirPlay, LineOut)
        if let externalPort = outputs.first(where: {
            $0.portType != .builtInSpeaker && $0.portType != .builtInReceiver
        }) {
            applyDetectedRoute(kind: .headphonesOrExternal, name: externalPort.portName)
        } else if let builtIn = outputs.first {
            applyDetectedRoute(kind: .internalSpeaker, name: builtIn.portName)
        } else {
            applyDetectedRoute(kind: .internalSpeaker, name: "iPhone Speaker")
        }
    }
    #endif

    #if os(macOS)
    private func detectMacOSOutputRoute() {
        var defaultDeviceID = AudioDeviceID(0)
        var propertySize = UInt32(MemoryLayout<AudioDeviceID>.size)

        var defaultDeviceAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &defaultDeviceAddress,
            0,
            nil,
            &propertySize,
            &defaultDeviceID
        )

        guard status == noErr, defaultDeviceID != kAudioObjectUnknown else {
            applyDetectedRoute(kind: .internalSpeaker, name: "Mac Internal Speaker")
            return
        }

        let name = getAudioDeviceName(deviceID: defaultDeviceID) ?? "Mac Audio Output"

        var transportType: UInt32 = 0
        var transportSize = UInt32(MemoryLayout<UInt32>.size)
        var transportAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let transportStatus = AudioObjectGetPropertyData(
            defaultDeviceID,
            &transportAddress,
            0,
            nil,
            &transportSize,
            &transportType
        )

        var dataSourceCode: UInt32 = 0
        var dataSourceSize = UInt32(MemoryLayout<UInt32>.size)
        var dataSourceAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDataSource,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        let sourceStatus = AudioObjectGetPropertyData(
            defaultDeviceID,
            &dataSourceAddress,
            0,
            nil,
            &dataSourceSize,
            &dataSourceCode
        )

        let internalSpeakerFourCC: UInt32 = 0x6973706B // 'ispk'
        let headphoneFourCC: UInt32 = 0x6864706E       // 'hdpn'

        let lowerName = name.lowercased()
        if sourceStatus == noErr && dataSourceCode == headphoneFourCC {
            applyDetectedRoute(kind: .headphonesOrExternal, name: name)
            return
        }
        if lowerName.contains("headphone") || lowerName.contains("airpods") || lowerName.contains("earpods") {
            applyDetectedRoute(kind: .headphonesOrExternal, name: name)
            return
        }
        if sourceStatus == noErr && dataSourceCode == internalSpeakerFourCC {
            applyDetectedRoute(kind: .internalSpeaker, name: name)
            return
        }
        if transportStatus == noErr && transportType == kAudioDeviceTransportTypeBuiltIn {
            applyDetectedRoute(kind: .internalSpeaker, name: name)
            return
        }
        if lowerName.contains("speaker") && (lowerName.contains("mac") || lowerName.contains("built-in") || lowerName.contains("internal")) {
            applyDetectedRoute(kind: .internalSpeaker, name: name)
            return
        }

        applyDetectedRoute(kind: .headphonesOrExternal, name: name)
    }

    private func getAudioDeviceName(deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfName: CFString = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.size)
        let status = withUnsafeMutablePointer(to: &cfName) { ptr in
            AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, ptr)
        }
        guard status == noErr else { return nil }
        return cfName as String
    }
    #endif
}
