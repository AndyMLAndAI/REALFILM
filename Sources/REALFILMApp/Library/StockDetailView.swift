import SwiftUI
import RealFilmCore

struct StockDetailView: View {
    @EnvironmentObject private var lab: LabStore
    let stock: FilmStockProfile

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Honest sample frame preview
                VStack(alignment: .leading, spacing: 6) {
                    Group {
                        if let img = lab.positiveScanImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                        } else {
                            RFTheme.surface2
                        }
                    }
                    .aspectRatio(3.0 / 2.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                    .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))

                    HStack {
                        Text("Active roll reference frame")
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

                SeededGrainView(stock: stock, seed: UInt64(stock.nominalISO * 31 + 17))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 100)
        }
        .background(RFTheme.bg)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack {
                Button {
                    lab.loadStock(stock)
                    lab.selectedTab = .camera
                } label: {
                    Text(lab.activeStockID == stock.id ? "Loaded in Camera" : "Load into Camera")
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
