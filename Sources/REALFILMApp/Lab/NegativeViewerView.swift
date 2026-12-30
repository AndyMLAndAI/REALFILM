import SwiftUI
import RealFilmCore

struct NegativeViewerView: View {
    @EnvironmentObject private var lab: LabStore
    var targetFrame: FrameRecord? = nil
    @State private var showPositiveProof = false

    var body: some View {
        ZStack {
            RFTheme.wellBg.ignoresSafeArea()

            if let neg = lab.activeNegative {
                let stock = lab.catalog.stock(id: neg.manifest.stockId)
                let isBW = neg.manifest.isMonochrome

                VStack(spacing: 0) {
                    // Light-table negative strip with sprocket perforations & rebate markings
                    VStack(spacing: 8) {
                        VStack(spacing: 6) {
                            sprocketRow
                            HStack {
                                Text("REALFILM · \(neg.manifest.processId.uppercased())")
                                Spacer()
                                Text("\(neg.manifest.frameNumber)A")
                            }
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .tracking(1.0)
                            .foregroundStyle(isBW ? Color(white: 0.72) : Color(red: 0.82, green: 0.62, blue: 0.43))

                            Group {
                                if showPositiveProof, let pos = lab.positiveScanImage {
                                    Image(uiImage: pos)
                                        .resizable()
                                        .scaledToFill()
                                } else if let rawNeg = lab.negativePreviewImage {
                                    Image(uiImage: rawNeg)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    Color.black
                                }
                            }
                            .aspectRatio(3.0 / 2.0, contentMode: .fit)
                            .clipped()

                            HStack {
                                Text((stock?.name ?? neg.manifest.stockId).uppercased())
                                Spacer()
                                Text("EI \(stock?.nominalISO ?? 200)")
                            }
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .tracking(1.0)
                            .foregroundStyle(isBW ? Color(white: 0.72) : Color(red: 0.82, green: 0.62, blue: 0.43))
                            sprocketRow
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(isBW ? Color(white: 0.12) : Color(red: 0.13, green: 0.086, blue: 0.059),
                                    in: RoundedRectangle(cornerRadius: RFTheme.rSharp))
                        .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp)
                            .strokeBorder(isBW ? Color(white: 0.24) : Color(red: 0.24, green: 0.17, blue: 0.12), lineWidth: 1))

                        HStack {
                            Text(showPositiveProof ? "Quick proof (non-destructive)" : "Raw .rfneg strip view")
                                .font(.caption2)
                                .foregroundStyle(RFTheme.wellInk2)
                            Spacer()
                            if neg.manifest.originalDNGSHA256 != nil {
                                ProvenanceBadge(confirmed: "Original DNG preserved")
                            } else {
                                ProvenanceBadge(.artisticallyTuned, overrideText: "Synthetic reference plate")
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)

                    // Immutable metadata ledger
                    ScrollView {
                        VStack(spacing: 0) {
                            kvRow("Archive file", value: "\(neg.manifest.frameId).rfneg", mono: true)
                            kvRow("Grain seed", value: String(neg.manifest.grainSeedHex.prefix(12)), mono: true)
                            kvRow("Capture", value: "\(neg.manifest.captureMetadata.lensEquivalentMM) · \(neg.manifest.captureMetadata.shutterSpeedLabel) · ISO \(neg.manifest.captureMetadata.sensorISO)", mono: true)
                            kvRow("Development", value: "\(neg.manifest.processId.uppercased()) · Push \(neg.manifest.pushPullStops == 0 ? "Normal" : String(format: "%+.0f", neg.manifest.pushPullStops))")
                            kvRow("Checksum", value: "sha256: \(neg.manifest.rasterSHA256.prefix(8))…\(neg.manifest.rasterSHA256.suffix(4))", mono: true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                    }

                    // Bottom action bar
                    HStack(spacing: 10) {
                        NavigationLink {
                            DarkroomView()
                        } label: {
                            Text("Darkroom")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(RFTheme.wellInk)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(RFTheme.wellSurface, in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous).strokeBorder(RFTheme.wellBorder, lineWidth: 1))
                        }

                        NavigationLink {
                            ScannerView()
                        } label: {
                            Text("Scan frame")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        .tint(RFTheme.accent)
                        .rfGlassButtonStyle(prominent: true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            } else {
                ContentUnavailableView("No negative selected", systemImage: "film", description: Text("Expose a frame in Camera or select a roll to inspect its persistent .rfneg negative."))
                    .foregroundStyle(RFTheme.wellInk)
            }
        }
        .navigationTitle(lab.selectedFrame.map { "Frame \($0.frameLabel)" } ?? "Negative")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task(id: targetFrame?.id) {
            if let f = targetFrame { lab.loadFrame(f) }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(showPositiveProof ? "Negative" : "Proof") {
                    showPositiveProof.toggle()
                }
                .foregroundStyle(RFTheme.accent)
                .frame(minHeight: 44)
            }
        }
    }

    private var sprocketRow: some View {
        HStack(spacing: 10) {
            ForEach(0..<8, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(red: 0.04, green: 0.035, blue: 0.03))
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color(red: 0.23, green: 0.18, blue: 0.14), lineWidth: 1))
                    .frame(height: 9)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityHidden(true)
    }

    private func kvRow(_ key: String, value: String, mono: Bool = false) -> some View {
        HStack {
            Text(key)
                .font(.caption)
                .foregroundStyle(RFTheme.wellInk2)
            Spacer()
            Text(value)
                .font(mono ? .caption.monospaced().weight(.medium) : .caption.weight(.medium))
                .foregroundStyle(RFTheme.wellInk)
                .textSelection(.enabled)
        }
        .frame(minHeight: 44)
        .overlay(Rectangle().fill(RFTheme.wellBorder).frame(height: 1), alignment: .bottom)
    }
}
