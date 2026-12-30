import Foundation
import AVFoundation
import SwiftUI
import UIKit

enum CameraPermissionState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case simulator
}

struct CapturedRAWFrame: Sendable {
    let rawData: Data?
    let isRaw: Bool
    let fileExtension: String
    let linearRGB: [Float]
    let width: Int
    let height: Int
    let formatLabel: String
}

/// Thread-confined AVFoundation session coordinator so Swift 6 strict concurrency is cleanly satisfied.
/// Every mutation of `session`, `photoOutput`, and `activeDevice` runs exclusively on `queue`.
final class CameraSessionCoordinator: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "com.realfilm.camera.session")
    private var activeDevice: AVCaptureDevice?
    private var pendingCallback: (@Sendable (Result<CapturedRAWFrame, Error>) -> Void)?

    func configureAndQuery(onResult: @escaping @Sendable (Bool, DeviceCapabilities, String?) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.session.sessionPreset = .photo
            if let existing = self.session.inputs.first {
                self.session.removeInput(existing)
            }
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device),
                  self.session.canAddInput(input) else {
                self.session.commitConfiguration()
                onResult(false, DeviceCapabilities.detectRuntime(), "Back camera could not be initialized.")
                return
            }
            self.session.addInput(input)
            if self.session.outputs.isEmpty, self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }
            if self.photoOutput.isAppleProRAWSupported {
                self.photoOutput.isAppleProRAWEnabled = true
            }
            self.session.commitConfiguration()
            self.activeDevice = device

            if !self.session.isRunning {
                self.session.startRunning()
            }
            let caps = self.queryActiveCapabilities(device: device)
            onResult(self.session.isRunning, caps, nil)
        }
    }

    func selectLens(deviceTypeRaw: String, onCaps: @escaping @Sendable (DeviceCapabilities) -> Void) {
        queue.async { [weak self] in
            guard let self,
                  let dev = AVCaptureDevice.default(AVCaptureDevice.DeviceType(rawValue: deviceTypeRaw), for: .video, position: .back) else {
                return
            }
            self.session.beginConfiguration()
            if let old = self.session.inputs.first { self.session.removeInput(old) }
            if let input = try? AVCaptureDeviceInput(device: dev), self.session.canAddInput(input) {
                self.session.addInput(input)
                self.activeDevice = dev
            }
            if self.photoOutput.isAppleProRAWSupported {
                self.photoOutput.isAppleProRAWEnabled = true
            }
            self.session.commitConfiguration()
            onCaps(self.queryActiveCapabilities(device: dev))
        }
    }

    func applyControls(useManualExposure: Bool, iso: Float, shutterDenom: Int, evBias: Float, manualFocus: Bool, lensPosition: Float, onError: @escaping @Sendable (String) -> Void) {
        queue.async { [weak self] in
            guard let device = self?.activeDevice else { return }
            do {
                try device.lockForConfiguration()
                if useManualExposure && device.isExposureModeSupported(.custom) {
                    let clampedISO = max(device.activeFormat.minISO, min(device.activeFormat.maxISO, iso))
                    let targetDur = CMTime(value: 1, timescale: CMTimeScale(max(1, shutterDenom)))
                    let range = CMTimeRange(start: device.activeFormat.minExposureDuration, end: device.activeFormat.maxExposureDuration)
                    let clampedDur = CMTimeClampToRange(targetDur, range: range)
                    device.setExposureModeCustom(duration: clampedDur, iso: clampedISO, completionHandler: nil)
                } else if !useManualExposure && device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                    let clampedBias = max(device.minExposureTargetBias, min(device.maxExposureTargetBias, evBias))
                    device.setExposureTargetBias(clampedBias, completionHandler: nil)
                }
                if manualFocus && device.isFocusModeSupported(.locked) {
                    device.setFocusModeLocked(lensPosition: max(0, min(1, lensPosition)), completionHandler: nil)
                } else if !manualFocus && device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
                device.unlockForConfiguration()
            } catch {
                onError("Camera control lock failed: \(error.localizedDescription)")
            }
        }
    }

    func focusAndExpose(normalizedPoint: CGPoint, keepManualFocus: Bool, onError: @escaping @Sendable (String) -> Void) {
        queue.async { [weak self] in
            guard let device = self?.activeDevice else { return }
            do {
                try device.lockForConfiguration()
                let clamped = CGPoint(x: max(0, min(1, normalizedPoint.x)), y: max(0, min(1, normalizedPoint.y)))
                if !keepManualFocus && device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.autoFocus) {
                    device.focusPointOfInterest = clamped
                    device.focusMode = .autoFocus
                }
                if device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.autoExpose) {
                    device.exposurePointOfInterest = clamped
                    device.exposureMode = .autoExpose
                }
                device.unlockForConfiguration()
            } catch {
                onError("Tap-to-focus failed: \(error.localizedDescription)")
            }
        }
    }

    func capture(preferProRAW: Bool, completion: @escaping @Sendable (Result<CapturedRAWFrame, Error>) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            self.pendingCallback = completion
            let settings: AVCapturePhotoSettings
            if preferProRAW, self.photoOutput.isAppleProRAWSupported,
               let proType = self.photoOutput.availableRawPhotoPixelFormatTypes.first(where: { AVCapturePhotoOutput.isAppleProRAWPixelFormat($0) }) {
                settings = AVCapturePhotoSettings(rawPixelFormatType: proType)
            } else if let bayer = self.photoOutput.availableRawPhotoPixelFormatTypes.first(where: { AVCapturePhotoOutput.isBayerRAWPixelFormat($0) }) {
                settings = AVCapturePhotoSettings(rawPixelFormatType: bayer)
            } else {
                settings = AVCapturePhotoSettings()
            }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func queryActiveCapabilities(device: AVCaptureDevice) -> DeviceCapabilities {
        var lenses: [DetectedLens] = []
        let candidates: [(AVCaptureDevice.DeviceType, String, Int)] = [
            (.builtInUltraWideCamera, "13", 13),
            (.builtInWideAngleCamera, "24", 24),
            (.builtInTelephotoCamera, "100", 100)
        ]
        for (type, label, mm) in candidates {
            if let d = AVCaptureDevice.default(type, for: .video, position: .back) {
                lenses.append(DetectedLens(id: d.uniqueID, label: label, focalLengthMM: mm, deviceTypeRaw: type.rawValue))
            }
        }
        return DeviceCapabilities(
            modelName: DeviceCapabilities.hardwareModelIdentifier(),
            isSimulator: false,
            supportsBayerRAW: !photoOutput.availableRawPhotoPixelFormatTypes.isEmpty,
            rawPixelFormatCount: photoOutput.availableRawPhotoPixelFormatTypes.count,
            supportsAppleProRAW: photoOutput.isAppleProRAWSupported,
            supportsManualFocus: device.isFocusModeSupported(.locked),
            supportsCustomExposure: device.isExposureModeSupported(.custom),
            minISO: device.activeFormat.minISO,
            maxISO: device.activeFormat.maxISO,
            availableLenses: lenses.isEmpty ? [DetectedLens(id: "fallback", label: "24", focalLengthMM: 24, deviceTypeRaw: AVCaptureDevice.DeviceType.builtInWideAngleCamera.rawValue)] : lenses,
            detectionNote: "Queried live from active AVFoundation session. Unavailable features are gated automatically."
        )
    }
}

extension CameraSessionCoordinator: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let cb = pendingCallback
        pendingCallback = nil
        if let error {
            cb?(.failure(error))
            return
        }
        guard let data = photo.fileDataRepresentation(),
              let decoded = ImageBridge.decodeLinearFromImageData(data, maxDimension: 1200) else {
            let err = NSError(domain: "com.realfilm.camera", code: -1, userInfo: [NSLocalizedDescriptionKey: "Could not decode linear frame data."])
            cb?(.failure(err))
            return
        }
        let isRaw = photo.isRawPhoto
        let ext = isRaw ? "dng" : "heic"
        let fmt = isRaw ? "RAW/DNG" : "HEIF"
        cb?(.success(CapturedRAWFrame(rawData: data, isRaw: isRaw, fileExtension: ext, linearRGB: decoded.rgb, width: decoded.width, height: decoded.height, formatLabel: fmt)))
    }
}

@MainActor
final class CameraController: ObservableObject {
    @Published var permission: CameraPermissionState = .notDetermined
    @Published var isSessionRunning = false
    @Published var isCapturing = false
    @Published var lastError: String?
    @Published var capabilities: DeviceCapabilities = DeviceCapabilities.detectRuntime()

    // Physical camera settings (strictly separate from virtual film settings!)
    @Published var selectedLensIndex: Int = 0
    @Published var shutterDenom: Int = 250
    @Published var sensorISO: Int = 100
    @Published var isManualFocus = false
    @Published var useManualExposure = false
    @Published var manualLensPosition: Float = 0.72
    @Published var evCompensation: Float = 0.0
    @Published var timerSeconds: Int = 0
    @Published var preferProRAW = true
    @Published var showGrid = false

    let coordinator = CameraSessionCoordinator()
    weak var previewLayer: AVCaptureVideoPreviewLayer?

    var activeFormatLabel: String {
        if capabilities.isSimulator { return "SIM-LIN" }
        if preferProRAW && capabilities.supportsAppleProRAW { return "ProRAW" }
        if capabilities.supportsBayerRAW { return "DNG" }
        return "HEIF"
    }

    var activeLensLabel: String {
        guard capabilities.availableLenses.indices.contains(selectedLensIndex) else { return "24mm" }
        return "\(capabilities.availableLenses[selectedLensIndex].focalLengthMM)mm"
    }

    func prepare() async {
        #if targetEnvironment(simulator)
        permission = .simulator
        isSessionRunning = false
        return
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            permission = .authorized
            coordinator.configureAndQuery { running, caps, err in
                Task { @MainActor in
                    self.isSessionRunning = running
                    self.capabilities = caps
                    self.lastError = err
                }
            }
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            permission = granted ? .authorized : .denied
            if granted {
                coordinator.configureAndQuery { running, caps, err in
                    Task { @MainActor in
                        self.isSessionRunning = running
                        self.capabilities = caps
                        self.lastError = err
                    }
                }
            }
        default:
            permission = .denied
        }
        #endif
    }

    func selectLens(at index: Int) {
        guard capabilities.availableLenses.indices.contains(index) else { return }
        selectedLensIndex = index
        #if !targetEnvironment(simulator)
        let target = capabilities.availableLenses[index]
        coordinator.selectLens(deviceTypeRaw: target.deviceTypeRaw) { caps in
            Task { @MainActor in
                self.capabilities = caps
                if !caps.supportsManualFocus && self.isManualFocus {
                    self.isManualFocus = false
                    self.lastError = "Manual focus unavailable on this lens."
                }
            }
        }
        #endif
    }

    func applyPhysicalControls() {
        #if !targetEnvironment(simulator)
        guard capabilities.supportsCustomExposure || capabilities.supportsManualFocus else { return }
        coordinator.applyControls(
            useManualExposure: useManualExposure,
            iso: Float(sensorISO),
            shutterDenom: shutterDenom,
            evBias: evCompensation,
            manualFocus: isManualFocus,
            lensPosition: manualLensPosition
        ) { msg in
            Task { @MainActor in self.lastError = msg }
        }
        #endif
    }

    func tapToFocus(layerPoint: CGPoint) {
        #if !targetEnvironment(simulator)
        let devicePt = previewLayer?.captureDevicePointConverted(fromLayerPoint: layerPoint) ?? CGPoint(x: 0.5, y: 0.5)
        coordinator.focusAndExpose(normalizedPoint: devicePt, keepManualFocus: isManualFocus) { msg in
            Task { @MainActor in self.lastError = msg }
        }
        #endif
    }

    func captureFrame(completion: @MainActor @escaping (CapturedRAWFrame?) -> Void) {
        guard !isCapturing else { return }
        guard permission == .authorized || permission == .simulator else {
            lastError = "Camera permission not granted."
            completion(nil)
            return
        }
        isCapturing = true
        lastError = nil

        #if targetEnvironment(simulator)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            let scene = ImageBridge.makeSyntheticLinearTestScene(width: 720, height: 480)
            self.isCapturing = false
            completion(CapturedRAWFrame(rawData: nil, isRaw: false, fileExtension: "rfraw", linearRGB: scene.rgb, width: scene.width, height: scene.height, formatLabel: "SIM-LIN"))
        }
        #else
        coordinator.capture(preferProRAW: preferProRAW) { result in
            Task { @MainActor in
                self.isCapturing = false
                switch result {
                case .success(let frame):
                    completion(frame)
                case .failure(let error):
                    self.lastError = "Capture failed: \(error.localizedDescription)"
                    completion(nil)
                }
            }
        }
        #endif
    }
}

struct CameraPreviewRepresentable: UIViewRepresentable {
    let session: AVCaptureSession
    var onLayerReady: ((AVCaptureVideoPreviewLayer) -> Void)? = nil

    func makeUIView(context: Context) -> PreviewUIView {
        let v = PreviewUIView()
        v.videoPreviewLayer.session = session
        v.videoPreviewLayer.videoGravity = .resizeAspectFill
        onLayerReady?(v.videoPreviewLayer)
        return v
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.videoPreviewLayer.session = session
        onLayerReady?(uiView.videoPreviewLayer)
    }

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
