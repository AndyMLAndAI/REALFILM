import SwiftUI
import RealFilmCore

struct ExportView: View {
    @EnvironmentObject private var lab: LabStore

    var body: some View {
        List {
            if let neg = lab.activeNegative {
                let stock = lab.catalog.stock(id: neg.manifest.stockId)
                Section {
                    HStack(spacing: 12) {
                        Group {
                            if let img = lab.positiveScanImage {
                                Image(uiImage: img).resizable().scaledToFill()
                            } else {
                                RFTheme.surface2
                            }
                        }
                        .frame(width: 96, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                        .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(stock?.name ?? neg.manifest.stockId) · \(neg.manifest.frameNumber)A")
                                .font(RFTheme.displayFont(.headline, weight: .medium))
                            Text(lab.activeScanner?.name ?? "Scanner")
                                .font(.caption)
                                .foregroundStyle(RFTheme.ink2)
                            Text("\(neg.manifest.width) × \(neg.manifest.height) · seed \(neg.manifest.grainSeedHex.prefix(10))")
                                .font(.caption2.monospaced())
                                .foregroundStyle(RFTheme.ink3)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("Output format") {
                ForEach(ExportFormatOption.allCases) { fmt in
                    Button {
                        lab.exportFormat = fmt
                    } label: {
                        HStack {
                            Text(fmt.rawValue)
                                .foregroundStyle(RFTheme.ink)
                            Spacer()
                            if lab.exportFormat == fmt {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(RFTheme.accent)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                }
            }

            Section("Archival options") {
                HStack {
                    Text("Colour space")
                    Spacer()
                    Text(lab.exportFormat.colorSpaceLabel)
                        .font(.caption.monospaced())
                        .foregroundStyle(RFTheme.ink2)
                }
                Toggle("Attach provenance manifest", isOn: $lab.attachProvenanceManifest)
                    .tint(RFTheme.accent)
            }

            Section {
                Label("Original DNG and .rfneg remain unchanged", systemImage: "checkmark.shield")
                    .font(.caption)
                    .foregroundStyle(RFTheme.ok)

                if let msg = lab.statusMessage, lab.statusIsError {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(RFTheme.err)
                }

                if let exported = lab.lastExportURL {
                    ShareLink(item: exported) {
                        Label("Share \(exported.lastPathComponent)", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(RFTheme.accent)
                            .frame(minHeight: 44)
                    }
                    if ["jpg", "jpeg", "tiff", "tif"].contains(exported.pathExtension.lowercased()) {
                        Button {
                            Task { await lab.saveExportToPhotos(url: exported) }
                        } label: {
                            Label("Save to Photos library", systemImage: "photo.badge.plus")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(RFTheme.ink)
                                .frame(minHeight: 44)
                        }
                    }
                }
                if let msg = lab.statusMessage, !lab.statusIsError {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(RFTheme.ok)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(RFTheme.bg)
        .navigationTitle("Export")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if lab.isExporting {
                    ProgressView("Rendering archival export…")
                        .font(.caption)
                }
                Button {
                    Task { await lab.exportCurrentFrame() }
                } label: {
                    Text(lab.isExporting ? "Exporting…" : "Export frame")
                        .font(.body.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .tint(RFTheme.accent)
                .rfGlassButtonStyle(prominent: true)
                .disabled(lab.activeNegative == nil || lab.isExporting)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }
}
