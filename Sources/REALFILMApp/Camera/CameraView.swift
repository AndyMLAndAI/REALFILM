import SwiftUI
import UIKit
import RealFilmCore

struct CameraView: View {
    @EnvironmentObject private var lab: LabStore
    @EnvironmentObject private var camera: CameraController
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var shutterBlink = false
    @State private var showNegativeSheet = false
    @State private var showSettingsSheet = false
    @State private var lastThumb: UIImage?
    @State private var focusReticlePoint: CGPoint?
    @State private var countdownRemaining: Int = 0
    @State private var timerTask: Task<Void, Never>?

    private var reduceMotion: Bool { systemReduceMotion || lab.reduceMotionOverride }
    private let shutterOptions = [125, 250, 500, 1000]
    private let isoOptions = [50, 100, 200, 400, 800]
    private let evOptions: [Float] = [-2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.0]
    private let timerOptions = [0, 3, 10]

    var body: some View {
        ZStack {
            RFTheme.wellBg.ignoresSafeArea()

            VStack(spacing: 0) {
                // TOP EDGE: VIRTUAL FILM SETTINGS (strictly separated from physical camera!)
                filmBar
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(RFTheme.wellBg)
                    .overlay(Rectangle().fill(RFTheme.wellBorder).frame(height: 1), alignment: .bottom)

                // CENTER: Unobstructed 3:2 optical viewfinder
                Spacer(minLength: 12)
                viewfinderArea
                    .padding(.horizontal, 8)
                Spacer(minLength: 12)

                // BOTTOM DECK: PHYSICAL CAMERA SETTINGS (square dials, distinct container)
                physicalDeck
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 16)
                    .background(RFTheme.wellSurface)
                    .overlay(Rectangle().fill(RFTheme.wellBorder).frame(height: 1), alignment: .top)
            }
        }
        .task {
            await camera.prepare()
            lastThumb = lab.negativePreviewImage
        }
        .onChange(of: lab.negativePreviewImage) { _, newImg in
            lastThumb = newImg
        }
        .onDisappear {
            timerTask?.cancel()
            countdownRemaining = 0
        }
        .sheet(isPresented: $showNegativeSheet) {
            NavigationStack {
                NegativeViewerView()
                    .environmentObject(lab)
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            NavigationStack {
                SettingsView()
                    .environmentObject(lab)
                    .environmentObject(camera)
            }
        }
    }

    private var filmBar: some View {
        HStack(alignment: .center) {
            Button {
                lab.selectedTab = .library
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("FILM (VIRTUAL)")
                        .font(.caption2.weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(RFTheme.wellInk2)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(lab.activeStock?.shortName ?? "Gold 200")
                            .font(RFTheme.displayFont(.title3, weight: .medium))
                            .foregroundStyle(RFTheme.wellInk)
                        Text("EI \(lab.exposureIndexISO) · \(lab.activeProcess?.name ?? "C-41")")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(RFTheme.wellInk2)
                    }
                }
                .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityLabel("Virtual film: \(lab.activeStock?.name ?? "Gold 200"), EI \(lab.exposureIndexISO). Tap to change stock.")

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("FRAME")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(RFTheme.wellInk2)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(lab.activeRoll?.nextFrameNumber ?? 1)")
                        .font(RFTheme.displayFont(.title2, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(RFTheme.wellInk)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                    Text("/\(lab.activeRoll?.frameCapacity ?? 36)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(RFTheme.wellInk2)
                }
            }
        }
    }

    private var viewfinderArea: some View {
        VStack(spacing: 8) {
            ZStack {
                Color.black

                if camera.permission == .authorized {
                    CameraPreviewRepresentable(session: camera.coordinator.session) { layer in
                        camera.previewLayer = layer
                    }
                } else if camera.permission == .denied {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.metering.unknown")
                            .font(.title)
                            .foregroundStyle(RFTheme.wellInk2)
                        Text("Camera access required")
                            .font(RFTheme.displayFont(.headline))
                            .foregroundStyle(RFTheme.wellInk)
                        Text("Enable camera access in iOS Settings to capture RAW frames.")
                            .font(.caption)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(RFTheme.wellInk2)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .frame(minHeight: 44)
                        .rfGlassButtonStyle()
                    }
                    .padding(24)
                } else if let preview = lab.positiveScanImage {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                }

                if camera.showGrid {
                    ViewfinderGridOverlay()
                        .allowsHitTesting(false)
                }

                if shutterBlink {
                    Color.black.opacity(0.95)
                        .transition(.opacity)
                }

                if let pt = focusReticlePoint {
                    RoundedRectangle(cornerRadius: 2)
                        .strokeBorder(RFTheme.accent, lineWidth: 1.5)
                        .frame(width: 48, height: 48)
                        .position(pt)
                        .allowsHitTesting(false)
                }

                if countdownRemaining > 0 {
                    Text("\(countdownRemaining)")
                        .font(RFTheme.displayFont(.largeTitle, weight: .medium))
                        .foregroundStyle(RFTheme.wellInk)
                        .padding(18)
                        .rfGlassCapsule()
                }
            }
            .overlay {
                GeometryReader { geo in
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            SpatialTapGesture()
                                .onEnded { value in
                                    let pt = value.location
                                    focusReticlePoint = pt
                                    camera.tapToFocus(layerPoint: pt)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                                        if focusReticlePoint == pt { focusReticlePoint = nil }
                                    }
                                }
                        )
                }
            }
            .aspectRatio(3.0 / 2.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
            .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.wellBorder, lineWidth: 1))

            HStack {
                Text(camera.capabilities.isSimulator ? "Simulator · Linear reference scene" : "\(camera.activeFormatLabel) · Linear capture")
                    .font(.caption2)
                    .foregroundStyle(RFTheme.wellInk2)
                Spacer()
                if let err = camera.lastError {
                    Text(err)
                        .font(.caption2)
                        .foregroundStyle(RFTheme.err)
                        .lineLimit(1)
                } else if camera.isManualFocus {
                    Text(String(format: "MF %.2f", camera.manualLensPosition))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(RFTheme.accent)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var physicalDeck: some View {
        VStack(spacing: 12) {
            HStack {
                Text("CAMERA (PHYSICAL)")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(RFTheme.wellInk2)
                Spacer()
                RFGlassGroup(spacing: 8) {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                            camera.showGrid.toggle()
                        }
                    } label: {
                        Label("Grid", systemImage: "grid")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(camera.showGrid ? RFTheme.accent : RFTheme.wellInk2)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                    }
                    .rfGlassCapsule(interactive: true)
                    .accessibilityLabel("Composition grid")
                }
            }

            HStack(spacing: 6) {
                physDialButton(title: "SHUTTER", value: "1/\(camera.shutterDenom)", isActive: camera.useManualExposure) {
                    camera.useManualExposure = true
                    if let idx = shutterOptions.firstIndex(of: camera.shutterDenom) {
                        camera.shutterDenom = shutterOptions[(idx + 1) % shutterOptions.count]
                    } else { camera.shutterDenom = 250 }
                    camera.applyPhysicalControls()
                }
                physDialButton(title: "SENSOR ISO", value: "\(camera.sensorISO)", isActive: camera.useManualExposure) {
                    camera.useManualExposure = true
                    if let idx = isoOptions.firstIndex(of: camera.sensorISO) {
                        camera.sensorISO = isoOptions[(idx + 1) % isoOptions.count]
                    } else { camera.sensorISO = 100 }
                    camera.applyPhysicalControls()
                }
                physDialButton(title: "FOCUS", value: camera.isManualFocus ? "MF" : "AF", isActive: camera.isManualFocus) {
                    if !camera.capabilities.supportsManualFocus && !camera.capabilities.isSimulator {
                        camera.lastError = "Manual focus unavailable on this lens."
                        return
                    }
                    camera.isManualFocus.toggle()
                    camera.applyPhysicalControls()
                }
                physDialButton(title: "FORMAT", value: camera.activeFormatLabel) {
                    showSettingsSheet = true
                }
            }

            // Lens selector + optional manual focus slider
            if camera.isManualFocus {
                HStack(spacing: 10) {
                    Text("Near")
                        .font(.caption2)
                        .foregroundStyle(RFTheme.wellInk2)
                    Slider(value: $camera.manualLensPosition, in: 0...1)
                        .tint(RFTheme.accent)
                        .onChange(of: camera.manualLensPosition) { _, _ in
                            camera.applyPhysicalControls()
                        }
                    Text("∞")
                        .font(.caption)
                        .foregroundStyle(RFTheme.wellInk2)
                }
            }

            HStack(spacing: 8) {
                ForEach(Array(camera.capabilities.availableLenses.enumerated()), id: \.element.id) { idx, lens in
                    Button {
                        camera.selectLens(at: idx)
                    } label: {
                        Text(lens.label)
                            .font(.caption.monospaced().weight(.medium))
                            .foregroundStyle(camera.selectedLensIndex == idx ? RFTheme.wellInk : RFTheme.wellInk2)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(camera.selectedLensIndex == idx ? Color.white.opacity(0.12) : RFTheme.wellBg,
                                        in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous)
                                .strokeBorder(camera.selectedLensIndex == idx ? RFTheme.wellInk : RFTheme.wellBorder, lineWidth: 1))
                    }
                    .accessibilityLabel("\(lens.focalLengthMM) millimetre lens")
                }
                Spacer()
                Button {
                    camera.useManualExposure = false
                    if let idx = evOptions.firstIndex(of: camera.evCompensation) {
                        camera.evCompensation = evOptions[(idx + 1) % evOptions.count]
                    } else { camera.evCompensation = 0.0 }
                    camera.applyPhysicalControls()
                } label: {
                    Text(String(format: "EV %+.1f", camera.evCompensation))
                        .font(.caption2.monospaced().weight(.medium))
                        .foregroundStyle(camera.evCompensation == 0 ? RFTheme.wellInk2 : RFTheme.accent)
                        .frame(minWidth: 58, minHeight: 44)
                }
                Button {
                    if let idx = timerOptions.firstIndex(of: camera.timerSeconds) {
                        camera.timerSeconds = timerOptions[(idx + 1) % timerOptions.count]
                    } else { camera.timerSeconds = 0 }
                } label: {
                    Text(camera.timerSeconds == 0 ? "Timer" : "\(camera.timerSeconds)s")
                        .font(.caption2.monospaced().weight(.medium))
                        .foregroundStyle(camera.timerSeconds == 0 ? RFTheme.wellInk2 : RFTheme.accent)
                        .frame(minWidth: 44, minHeight: 44)
                }
                Text(camera.activeFormatLabel)
                    .font(.caption2.monospaced())
                    .foregroundStyle(RFTheme.wellInk2)
            }

            // Shutter row in thumb zone
            HStack {
                Button {
                    showNegativeSheet = true
                } label: {
                    Group {
                        if let thumb = lastThumb {
                            Image(uiImage: thumb)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Color.black
                        }
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                    .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.wellBorder, lineWidth: 1))
                }
                .accessibilityLabel("Inspect last exposed negative")

                Spacer()

                Button {
                    triggerCapture()
                } label: {
                    ZStack {
                        Circle()
                            .strokeBorder(RFTheme.wellInk, lineWidth: 3)
                            .frame(width: 72, height: 72)
                        Circle()
                            .fill(camera.isCapturing ? RFTheme.accent : RFTheme.wellInk)
                            .frame(width: 58, height: 58)
                    }
                }
                .disabled(camera.isCapturing || (camera.permission != .authorized && camera.permission != .simulator))
                .accessibilityLabel("Expose frame \(lab.activeRoll?.nextFrameNumber ?? 1) on \(lab.activeStock?.name ?? "film")")

                Spacer()

                RFGlassGroup {
                    Button {
                        showSettingsSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.body)
                            .foregroundStyle(RFTheme.wellInk)
                            .frame(width: 48, height: 48)
                    }
                    .rfGlassCapsule(interactive: true)
                    .accessibilityLabel("Settings and hardware detection")
                }
            }
            .padding(.top, 4)
        }
    }

    private func physDialButton(title: String, value: String, isActive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(RFTheme.wellInk2)
                Text(value)
                    .font(.caption.monospaced().weight(.medium))
                    .foregroundStyle(RFTheme.wellInk)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(RFTheme.wellBg, in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous)
                .strokeBorder(isActive ? RFTheme.accent : RFTheme.wellBorder, lineWidth: 1))
        }
    }

    private func triggerCapture() {
        if countdownRemaining > 0 {
            timerTask?.cancel()
            countdownRemaining = 0
            return
        }
        if camera.timerSeconds > 0 {
            countdownRemaining = camera.timerSeconds
            timerTask?.cancel()
            timerTask = Task { @MainActor in
                while countdownRemaining > 0 {
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                    countdownRemaining -= 1
                }
                executeShutter()
            }
            return
        }
        executeShutter()
    }

    private func executeShutter() {
        let feedback = UIImpactFeedbackGenerator(style: .medium)
        feedback.impactOccurred()
        if !reduceMotion {
            withAnimation(.easeOut(duration: 0.08)) { shutterBlink = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(.easeOut(duration: 0.10)) { shutterBlink = false }
            }
        }

        camera.captureFrame { captured in
            guard let captured else { return }
            let meta = CaptureMetadata(
                lensEquivalentMM: camera.activeLensLabel,
                shutterSpeedLabel: "1/\(camera.shutterDenom)",
                sensorISO: camera.sensorISO,
                focusMode: camera.isManualFocus ? "MF" : "AF",
                captureFormat: captured.formatLabel,
                deviceModel: camera.capabilities.modelName,
                capturedAtISO8601: ISO8601DateFormatter().string(from: Date())
            )
            lab.recordExposedFrame(
                rawData: captured.rawData,
                isRaw: captured.isRaw,
                fileExtension: captured.fileExtension,
                linearRGB: captured.linearRGB,
                width: captured.width,
                height: captured.height,
                captureMeta: meta
            )
        }
    }
}

private struct ViewfinderGridOverlay: View {
    var body: some View {
        GeometryReader { geo in
            Path { p in
                let w = geo.size.width
                let h = geo.size.height
                p.move(to: CGPoint(x: w / 3, y: 0)); p.addLine(to: CGPoint(x: w / 3, y: h))
                p.move(to: CGPoint(x: 2 * w / 3, y: 0)); p.addLine(to: CGPoint(x: 2 * w / 3, y: h))
                p.move(to: CGPoint(x: 0, y: h / 3)); p.addLine(to: CGPoint(x: w, y: h / 3))
                p.move(to: CGPoint(x: 0, y: 2 * h / 3)); p.addLine(to: CGPoint(x: w, y: 2 * h / 3))
            }
            .stroke(Color.white.opacity(0.32), lineWidth: 0.75)
        }
    }
}
