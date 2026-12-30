import Foundation
import SwiftUI
import RealFilmCore

struct StockDetailView: View {
    @EnvironmentObject private var lab: LabStore
    let stock: FilmStockProfile
    @State private var renderedPreview: UIImage?
    @State private var selectedEI: Int

    init(stock: FilmStockProfile) {
        self.stock = stock
        _selectedEI = State(initialValue: stock.nominalISO)
    }

    private var eiOptions: [Int] {
        let base = Double(stock.nominalISO)
        return [-1.0, 0.0, 1.0, 2.0].map { max(25, Int((base * pow(2.0, $0)).rounded())) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Live preview rendered through this specific stock JSON
                VStack(alignment: .leading, spacing: 6) {
                    Group {
                        if let img = renderedPreview {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                        } else {
                            ZStack {
                                RFTheme.surface2
                                ProgressView()
                            }
                        }
                    }
                    .aspectRatio(3.0 / 2.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                    .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))

                    HStack {
                        Text("Live \(stock.shortName) preview · EI \(selectedEI)")
                            .font(.caption2)
                            .foregroundStyle(RFTheme.ink3)
                        Spacer()
                        Text("Checked \(stock.lastCheckedDate)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(RFTheme.ink3)
                    }
                }

                // Title & provenance
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(stock.name)
                            .font(RFTheme.displayFont(.title, weight: .medium))
                            .foregroundStyle(RFTheme.ink)
                        Spacer()
                        Text("ISO \(stock.nominalISO)")
                            .font(.subheadline.monospaced())
                            .foregroundStyle(RFTheme.ink2)
                    }

                    HStack(spacing: 8) {
                        if stock.availability == .legacyDiscontinued {
                            ProvenanceBadge(legacy: stock.availability.displayLabel)
                        }
                        ProvenanceBadge(stock.provenance)
                        if let proc = lab.catalog.process(id: stock.processId) {
                            Text(proc.name)
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .overlay(Capsule().strokeBorder(RFTheme.border, lineWidth: 1))
                        }
                    }

                    Text(stock.notes)
                        .font(.subheadline)
                        .foregroundStyle(RFTheme.ink2)
                    Text(stock.provenanceNote)
                        .font(.caption)
                        .foregroundStyle(RFTheme.ink3)
                }

                // Hairline 3-column spec strip (no boxed KPI cards)
                HStack(spacing: 0) {
                    specCell(label: "PROCESS", value: lab.catalog.process(id: stock.processId)?.name ?? stock.processId.uppercased())
                    Divider().frame(height: 36)
                    specCell(label: "LATITUDE", value: String(format: "%+.1f / %+.1f", stock.latitudeStops.under, stock.latitudeStops.over), mono: true)
                    Divider().frame(height: 36)
                    specCell(label: "GRAIN", value: "Seeded v\(stock.grain.modelVersion)")
                }
                .padding(.vertical, 10)
                .overlay(Rectangle().fill(RFTheme.border).frame(height: 1), alignment: .top)
                .overlay(Rectangle().fill(RFTheme.border).frame(height: 1), alignment: .bottom)

                HDCurveView(stock: stock)

                VStack(alignment: .leading, spacing: 6) {
                    Text("EXPOSURE INDEX (EI) RATING")
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(RFTheme.ink3)
                    Picker("Exposure Index", selection: $selectedEI) {
                        ForEach(eiOptions, id: \.self) { ei in
                            Text(ei == stock.nominalISO ? "EI \(ei) (Box)" : "EI \(ei)").tag(ei)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                SeededGrainView(stock: stock, seed: UInt64(stock.nominalISO * 31 + 17))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(RFTheme.bg)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(stock.id)_\(selectedEI)") {
            renderedPreview = await lab.renderStockPreview(for: stock, exposureIndexISO: selectedEI)
        }
        .safeAreaInset(edge: .bottom) {
            VStack {
                Button {
                    lab.loadStock(stock, exposureIndexISO: selectedEI)
                    lab.selectedTab = .camera
                } label: {
                    Text(lab.activeStockID == stock.id && lab.exposureIndexISO == selectedEI ? "Loaded in Camera" : "Load \(stock.shortName) at EI \(selectedEI)")
                        .font(.body.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .tint(RFTheme.accent)
                .rfGlassButtonStyle(prominent: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private func specCell(label: String, value: String, mono: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(RFTheme.ink3)
            Text(value)
                .font(mono ? .caption.monospaced().weight(.medium) : .subheadline.weight(.medium))
                .foregroundStyle(RFTheme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }
}
