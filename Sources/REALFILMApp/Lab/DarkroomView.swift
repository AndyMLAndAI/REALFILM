import SwiftUI
import RealFilmCore

/// Strictly separates chemical Development (mutates `.rfneg` via stepped rectangular controls)
/// from Scanning (regenerable via continuous pill sliders; never alters `.rfneg`).
struct DarkroomView: View {
    @EnvironmentObject private var lab: LabStore
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    enum Domain { case development, scanner }
    @State private var domain: Domain = .development
    @State private var showCommitConfirm = false
    @State private var showHistorySheet = false
    @State private var compareSplit: Double = 1.0 // 1.0 = full positive scan, 0.5 = half negative / half positive

    private var reduceMotion: Bool { systemReduceMotion || lab.reduceMotionOverride }
    private let pushSteps: [Double] = [-1, 0, 1, 2]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Live uncluttered 3:2 print preview with optional before/after negative split comparison
                VStack(spacing: 6) {
                    GeometryReader { geo in
                        ZStack {
                            RFTheme.wellBg
                            if let negImg = lab.negativePreviewImage {
                                Image(uiImage: negImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: geo.size.width, height: geo.size.height)
                                    .clipped()
                            }
                            if let img = lab.positiveScanImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: geo.size.width, height: geo.size.height)
                                    .clipped()
                                    .mask(alignment: .leading) {
                                        Rectangle()
                                            .frame(width: geo.size.width * compareSplit)
                                    }
                            }
                            if compareSplit > 0.02 && compareSplit < 0.98 {
                                Rectangle()
                                    .fill(RFTheme.wellInk.opacity(0.85))
                                    .frame(width: 1.5, height: geo.size.height)
                                    .position(x: geo.size.width * compareSplit, y: geo.size.height / 2)
                            }
                            if lab.isProcessing {
                                ProgressView()
                                    .tint(RFTheme.wellInk)
                            }
                        }
                        .gesture(
                            DragGesture(minimumDistance: 6)
                                .onChanged { value in
                                    guard compareSplit < 0.99, abs(value.translation.width) >= abs(value.translation.height) else { return }
                                    compareSplit = max(0.01, min(0.98, value.location.x / max(1, geo.size.width)))
                                }
                        )
                    }
                    .aspectRatio(3.0 / 2.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                    .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))

                    HStack {
                        Text(compareSplit < 0.98 ? "Drag frame to compare .rfneg vs scan" : (domain == .development ? "Development preview · alters .rfneg" : "Scan preview · negative untouched"))
                            .font(.caption2)
                            .foregroundStyle(RFTheme.ink3)
                        Spacer()
                        Button(compareSplit < 0.98 ? "Full Scan" : "Split") {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                                compareSplit = compareSplit < 0.98 ? 1.0 : 0.5
                            }
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(RFTheme.accent)
                        .frame(minHeight: 44)
                        Text("\(lab.pendingProcessID.uppercased()) \(lab.pendingPushPullStops == 0 ? "N" : String(format: "%+.0f", lab.pendingPushPullStops))")
                            .font(.caption2.monospaced())
                            .foregroundStyle(RFTheme.ink2)
                    }
                }
                .padding(.horizontal, 16)

                // Differently shaped domain selector: rectangular Development vs pill Scanner
                HStack(spacing: 8) {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            domain = .development
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Development")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(domain == .development ? RFTheme.accent : RFTheme.ink)
                            Text("Alters .rfneg negative")
                                .font(.caption2)
                                .foregroundStyle(RFTheme.ink3)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 12)
                        .background(domain == .development ? RFTheme.accent.opacity(0.12) : RFTheme.surface,
                                    in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous)
                            .strokeBorder(domain == .development ? RFTheme.accent : RFTheme.border, lineWidth: 1))
                    }

                    Button {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            domain = .scanner
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Scanner")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(domain == .scanner ? RFTheme.accent : RFTheme.ink)
                            Text("Scan only · regenerable")
                                .font(.caption2)
                                .foregroundStyle(RFTheme.ink3)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 16)
                        .background(domain == .scanner ? RFTheme.accent.opacity(0.12) : RFTheme.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(domain == .scanner ? RFTheme.accent : RFTheme.border, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 16)

                if domain == .development {
                    developmentPanel
                } else {
                    scannerPanel
                }

                if let msg = lab.statusMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(lab.statusIsError ? RFTheme.err : RFTheme.ok)
                        .padding(.horizontal, 16)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(RFTheme.bg)
        .navigationTitle("Darkroom")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("History") {
                    showHistorySheet = true
                }
                .foregroundStyle(RFTheme.ink2)
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Export") {
                    ExportView()
                }
                .foregroundStyle(RFTheme.accent)
            }
        }
        .sheet(isPresented: $showHistorySheet) {
            NavigationStack {
                List {
                    if let history = lab.activeNegative?.manifest.developmentHistory, !history.isEmpty {
                        ForEach(Array(history.enumerated()), id: \.offset) { idx, entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("#\(idx + 1) · \(entry.processId.uppercased()) \(entry.pushPullStops == 0 ? "Normal" : String(format: "%+.0f", entry.pushPullStops))")
                                    .font(.subheadline.weight(.medium))
                                Text(entry.committedAtISO8601)
                                    .font(.caption2)
                                    .foregroundStyle(RFTheme.ink3)
                                Text("sha256: \(entry.resultingRasterSHA256.prefix(16))…")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(RFTheme.ink2)
                            }
                            .padding(.vertical, 2)
                        }
                    } else {
                        Text("No development commits yet.")
                            .foregroundStyle(RFTheme.ink2)
                    }
                }
                .navigationTitle("Development History")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showHistorySheet = false }
                    }
                }
            }
        }
        .confirmationDialog(
            "Commit development to .rfneg?",
            isPresented: $showCommitConfirm,
            titleVisibility: .visible
        ) {
            Button("Commit \(lab.pendingProcessID.uppercased()) (\(lab.pendingPushPullStops == 0 ? "Normal" : String(format: "%+.0f", lab.pendingPushPullStops)))") {
                lab.commitDevelopment()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This updates the persistent .rfneg density raster. Your original DNG capture remains untouched.")
        }
    }

    private var developmentPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("CHEMICAL PROCESS")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(RFTheme.ink3)
                HStack(spacing: 6) {
                    ForEach(lab.catalog.processes) { proc in
                        Button {
                            lab.pendingProcessID = proc.id
                        } label: {
                            Text(proc.name)
                                .font(.caption.monospaced().weight(.medium))
                                .foregroundStyle(lab.pendingProcessID == proc.id ? RFTheme.surface : RFTheme.ink)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(lab.pendingProcessID == proc.id ? RFTheme.ink : RFTheme.surface,
                                            in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous).strokeBorder(RFTheme.border, lineWidth: 1))
                        }
                    }
                }
                if let proc = lab.catalog.process(id: lab.pendingProcessID) {
                    Text(String(format: "Nominal %.1f °C · %@ · %@", proc.standardTempC, proc.formattedDuration, proc.provenance.shortLabel))
                        .font(.caption2)
                        .foregroundStyle(RFTheme.ink3)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("PUSH / PULL DEVELOPMENT")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(RFTheme.ink3)
                HStack(spacing: 6) {
                    ForEach(pushSteps, id: \.self) { step in
                        Button {
                            lab.pendingPushPullStops = step
                        } label: {
                            Text(step == 0 ? "N" : String(format: "%+.0f", step))
                                .font(.caption.monospaced().weight(.medium))
                                .foregroundStyle(lab.pendingPushPullStops == step ? RFTheme.surface : RFTheme.ink)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(lab.pendingPushPullStops == step ? RFTheme.ink : RFTheme.surface,
                                            in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous).strokeBorder(RFTheme.border, lineWidth: 1))
                        }
                    }
                }
            }

            Text("Committing re-renders the persistent .rfneg negative. Original linear DNG capture is never altered.")
                .font(.caption)
                .foregroundStyle(RFTheme.warn)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RFTheme.warnBg, in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous).strokeBorder(RFTheme.warn, lineWidth: 1))

            Button {
                showCommitConfirm = true
            } label: {
                Label("Commit development", systemImage: "lock")
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .tint(RFTheme.accent)
            .rfGlassButtonStyle(prominent: true)
            .disabled(lab.activeNegative == nil || lab.isProcessing)
        }
        .padding(.horizontal, 16)
    }

    private var scannerPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(lab.activeScanner?.name ?? "Scanner")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(RFTheme.ink)
                Spacer()
                Text("Regenerable")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(RFTheme.ok)
                    .background(RFTheme.okBg, in: Capsule())
            }

            sliderRow(title: "Density", value: $lab.scanAdjustments.density, range: -25...25, format: "%+.0f")
            sliderRow(title: "Warmth", value: $lab.scanAdjustments.warmth, range: -15...25, format: "%+.0f")
            sliderRow(title: "Black point", value: $lab.scanAdjustments.blackPoint, range: 0...20, format: "%.0f")

            NavigationLink {
                ScannerView()
            } label: {
                Text("Change scanner profile")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .rfGlassButtonStyle()
        }
        .padding(.horizontal, 16)
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(RFTheme.ink)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.caption.monospaced())
                    .foregroundStyle(RFTheme.ink2)
            }
            Slider(value: value, in: range, step: 1) { editing in
                if !editing { lab.refreshPreviews() }
            }
            .tint(RFTheme.accent)
        }
    }
}
