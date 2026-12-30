import Foundation
import AVFoundation
import UIKit

struct DetectedLens: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let focalLengthMM: Int
    let deviceTypeRaw: String
}

/// Runtime AVFoundation hardware capability report.
/// Never assumes iPhone 17 Pro and iPhone 17 base share the same camera hardware.
struct DeviceCapabilities: Equatable, Sendable {
    let modelName: String
    let isSimulator: Bool
    let supportsBayerRAW: Bool
    let rawPixelFormatCount: Int
    let supportsAppleProRAW: Bool
    let supportsManualFocus: Bool
    let supportsCustomExposure: Bool
    let minISO: Float
    let maxISO: Float
    let availableLenses: [DetectedLens]
    let detectionNote: String

    static func detectRuntime() -> DeviceCapabilities {
        #if targetEnvironment(simulator)
        return DeviceCapabilities(
            modelName: UIDevice.current.model + " (Simulator)",
            isSimulator: true,
            supportsBayerRAW: false,
            rawPixelFormatCount: 0,
            supportsAppleProRAW: false,
            supportsManualFocus: false,
            supportsCustomExposure: false,
            minISO: 50,
            maxISO: 1600,
            availableLenses: [
                DetectedLens(id: "sim_24", label: "24", focalLengthMM: 24, deviceTypeRaw: "simulatedWide")
            ],
            detectionNote: "Running on iOS Simulator. Hardware RAW sensors are unavailable; shutter captures generate a deterministic linear test plate so the full .rfneg pipeline remains testable."
        )
        #else
        var lenses: [DetectedLens] = []
        let candidates: [(AVCaptureDevice.DeviceType, String, Int)] = [
            (.builtInUltraWideCamera, "13", 13),
            (.builtInWideAngleCamera, "24", 24),
            (.builtInTelephotoCamera, "100", 100)
        ]
        for (type, label, mm) in candidates {
            if let dev = AVCaptureDevice.default(type, for: .video, position: .back) {
                lenses.append(DetectedLens(id: dev.uniqueID, label: label, focalLengthMM: mm, deviceTypeRaw: type.rawValue))
            }
        }

        let wide = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        var rawCount = 0
        var proRAW = false

        let session = AVCaptureSession()
        let output = AVCapturePhotoOutput()
        session.beginConfiguration()
        session.sessionPreset = .photo
        if let dev = wide,
           let input = try? AVCaptureDeviceInput(device: dev),
           session.canAddInput(input),
           session.canAddOutput(output) {
            session.addInput(input)
            session.addOutput(output)
            rawCount = output.availableRawPhotoPixelFormatTypes.count
            proRAW = output.isAppleProRAWSupported
        }
        session.commitConfiguration()

        let minISO = wide?.activeFormat.minISO ?? 50
        let maxISO = wide?.activeFormat.maxISO ?? 1600
        let manualFocus = wide?.isFocusModeSupported(.locked) ?? false
        let customExp = wide?.isExposureModeSupported(.custom) ?? false

        return DeviceCapabilities(
            modelName: Self.hardwareModelIdentifier(),
            isSimulator: false,
            supportsBayerRAW: rawCount > 0,
            rawPixelFormatCount: rawCount,
            supportsAppleProRAW: proRAW,
            supportsManualFocus: manualFocus,
            supportsCustomExposure: customExp,
            minISO: minISO,
            maxISO: maxISO,
            availableLenses: lenses.isEmpty ? [DetectedLens(id: "fallback", label: "24", focalLengthMM: 24, deviceTypeRaw: "wide")] : lenses,
            detectionNote: "Queried directly from AVFoundation at launch. Unavailable features are gated automatically."
        )
        #endif
    }

    static func hardwareModelIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
    }
}
