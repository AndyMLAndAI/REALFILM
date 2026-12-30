import SwiftUI
import RealFilmCore

struct SettingsView: View {
    @EnvironmentObject private var lab: LabStore
    @EnvironmentObject private var camera: CameraController

    var body: some View {
        let caps = camera.capabilities
        List {
            Section {
                HStack {
                    Text("Device model")
                    Spacer()
                    Text(caps.modelName)
                        .font(.caption.monospaced())
                        .foregroundStyle(RFTheme.ink2)
                }
                HStack {
                    Text("RAW DNG capture")
                    Spacer()
                    capBadge(caps.supportsBayerRAW, availableText: "\(caps.rawPixelFormatCount) formats")
                }
                HStack {
                    Text("Apple ProRAW 12-bit")
                    Spacer()
                    capBadge(caps.supportsAppleProRAW, availableText: "Available")
                }
                HStack {
                    Text("Manual focus lock")
                    Spacer()
                    capBadge(caps.supportsManualFocus, availableText: "Available")
                }
                HStack {
                    Text("Custom ISO / shutter")
                    Spacer()
                    capBadge(caps.supportsCustomExposure, availableText: "\(Int(caps.minISO))–\(Int(caps.maxISO))")
                }
                HStack {
                    Text("Detected lenses")
                    Spacer()
                    Text(caps.availableLenses.map { "\($0.focalLengthMM)mm" }.joined(separator: " · "))
                        .font(.caption.monospaced())
                        .foregroundStyle(RFTheme.ink2)
                }
                Button {
                    Task { await camera.prepare() }
                } label: {
                    Label("Re-detect camera hardware", systemImage: "arrow.clockwise")
                        .font(.subheadline)
                        .foregroundStyle(RFTheme.accent)
                }
            } header: {
                Text("Detected camera hardware (AVFoundation)")
            } footer: {
                Text(caps.detectionNote)
            }

            Section("Capture preference") {
                Toggle("Prefer Apple ProRAW when supported", isOn: $camera.preferProRAW)
                    .tint(RFTheme.accent)
                    .disabled(!caps.supportsAppleProRAW)
            }

            Section("Storage & integrity") {
                HStack {
                    Text("Preserve original DNG")
                    Spacer()
                    Label("Always on", systemImage: "lock")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(RFTheme.ok)
                }
                HStack {
                    Text("Camera permission")
                    Spacer()
                    Text(permissionLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(camera.permission == .authorized || camera.permission == .simulator ? RFTheme.ok : RFTheme.warn)
                }
                HStack {
                    Text("Virtual negatives (.rfneg)")
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: lab.estimatedNegativeStorageBytes(), countStyle: .file))
                        .font(.caption.monospaced())
                        .foregroundStyle(RFTheme.ink2)
                }
                Button {
                    lab.clearThumbnailCache()
                } label: {
                    Text("Clear thumbnail cache (\(lab.thumbnailCache.count) cached)")
                        .font(.subheadline)
                        .foregroundStyle(RFTheme.accent)
                }
            }

            Section("Appearance & motion") {
                Picker("Theme", selection: $lab.appearance) {
                    ForEach(AppAppearance.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                Toggle("Reduce Motion", isOn: $lab.reduceMotionOverride)
                    .tint(RFTheme.accent)
            }

            Section("Calibration provenance legend") {
                HStack {
                    Text("Measured")
                    Spacer()
                    ProvenanceBadge(.experimentallyMeasured)
                }
                HStack {
                    Text("Manufacturer sheet")
                    Spacer()
                    ProvenanceBadge(.manufacturerPublished)
                }
                HStack {
                    Text("Estimated from graphs")
                    Spacer()
                    ProvenanceBadge(.estimatedFromPublishedGraphs)
                }
                HStack {
                    Text("Artistically tuned")
                    Spacer()
                    ProvenanceBadge(.artisticallyTuned)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(RFTheme.bg)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
    }

    private var permissionLabel: String {
        switch camera.permission {
        case .authorized: return "Authorized"
        case .denied: return "Denied"
        case .notDetermined: return "Not determined"
        case .simulator: return "Simulator"
        }
    }

    private func capBadge(_ available: Bool, availableText: String) -> some View {
        HStack(spacing: 4) {
            if available {
                Image(systemName: "checkmark")
                    .font(.caption2.weight(.bold))
                Text(availableText)
            } else {
                Text("Unavailable")
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(available ? RFTheme.ok : RFTheme.ink3)
    }
}
