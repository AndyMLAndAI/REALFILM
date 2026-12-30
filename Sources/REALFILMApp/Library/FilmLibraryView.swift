import SwiftUI
import RealFilmCore

struct FilmLibraryView: View {
    @EnvironmentObject private var lab: LabStore
    @State private var selectedProcessFilter: String? = nil
    @State private var searchQuery: String = ""

    private var filteredStocks: [FilmStockProfile] {
        let byProc = lab.catalog.stocks(forProcessID: selectedProcessFilter)
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return byProc }
        return byProc.filter {
            $0.name.lowercased().contains(q)
                || $0.manufacturer.lowercased().contains(q)
                || $0.processId.lowercased().contains(q)
                || "\($0.nominalISO)".contains(q)
        }
    }

    private let filters: [(String, String?)] = [
        ("All", nil),
        ("C-41", "c41"),
        ("E-6", "e6"),
        ("ECN-2", "ecn2"),
        ("B&W", "bw")
    ]

    var body: some View {
        List {
            // Process filter strip rendered with Liquid Glass capsules
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    RFGlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(filters, id: \.0) { label, pid in
                                Button {
                                    selectedProcessFilter = pid
                                } label: {
                                    Text(label)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(selectedProcessFilter == pid ? RFTheme.accentInk : RFTheme.ink2)
                                        .padding(.horizontal, 16)
                                        .frame(minHeight: 44)
                                }
                                .rfTintedGlassCapsule(tint: selectedProcessFilter == pid ? RFTheme.accent : .clear, interactive: true)
                                .accessibilityLabel("Filter process \(label)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            // Core 17-stock catalog + optional extras
            Section {
                let shown = filteredStocks
                ForEach(shown) { stock in
                    NavigationLink {
                        StockDetailView(stock: stock)
                    } label: {
                        stockRow(stock)
                    }
                    .listRowBackground(RFTheme.bg)
                }
            } header: {
                HStack {
                    Text(selectedProcessFilter == nil ? "FILM STOCKS · 17 CORE + 1 EXTRA" : "FILTERED FILM STOCKS")
                    Spacer()
                    Text("\(filteredStocks.count) shown")
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(RFTheme.ink3)
            }

            // Strictly separated artistic presets (NOT film stocks!)
            Section {
                Text("Not photographic film stocks or datasheet profiles. Labelled separately as digital camera recipes.")
                    .font(.caption)
                    .foregroundStyle(RFTheme.ink2)
                    .listRowBackground(RFTheme.surface2)

                ForEach(lab.catalog.artisticPresets) { preset in
                    HStack(spacing: 12) {
                        VStack {
                            Text("REC")
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .foregroundStyle(RFTheme.ink2)
                        }
                        .frame(width: 40, height: 38)
                        .background(RFTheme.surface2, in: RoundedRectangle(cornerRadius: RFTheme.rSharp))
                        .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, style: StrokeStyle(lineWidth: 1, dash: [3, 2])))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(preset.name)
                                .font(RFTheme.displayFont(.body, weight: .medium))
                                .foregroundStyle(RFTheme.ink)
                            ProvenanceBadge(.artisticallyTuned)
                        }
                        Spacer()
                        Text("Preset")
                            .font(.caption2)
                            .foregroundStyle(RFTheme.ink3)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(RFTheme.bg)
                }
            } header: {
                Text("ARTISTIC PRESETS · DIGITAL RECIPES")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(RFTheme.ink3)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(RFTheme.bg)
        .navigationTitle("Stocks")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $searchQuery, prompt: "Search stock, ISO, or process")
    }

    private func stockRow(_ stock: FilmStockProfile) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading) {
                Text(lab.catalog.process(id: stock.processId)?.name ?? stock.processId.uppercased())
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                Spacer()
                Text("\(stock.nominalISO)")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            }
            .padding(4)
            .foregroundStyle(RFTheme.colorFromHex(stock.swatchInkHex))
            .frame(width: 42, height: 54, alignment: .leading)
            .background(RFTheme.colorFromHex(stock.swatchHex), in: RoundedRectangle(cornerRadius: RFTheme.rSharp))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(stock.name)
                        .font(RFTheme.displayFont(.body, weight: .medium))
                        .foregroundStyle(RFTheme.ink)
                    if stock.id == lab.activeStockID {
                        Text("Loaded")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(RFTheme.accent)
                    }
                }
                HStack(spacing: 6) {
                    Text(stock.category.displayLabel)
                        .font(.caption)
                        .foregroundStyle(RFTheme.ink3)
                    if stock.availability == .legacyDiscontinued {
                        ProvenanceBadge(legacy: stock.availability.displayLabel)
                    } else {
                        ProvenanceBadge(stock.provenance)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("ISO")
                    .font(.caption2)
                    .foregroundStyle(RFTheme.ink3)
                Text("\(stock.nominalISO)")
                    .font(.caption.monospaced().weight(.medium))
                    .foregroundStyle(RFTheme.ink2)
            }
        }
        .padding(.vertical, 4)
        .frame(minHeight: 64)
        .accessibilityElement(children: .combine)
    }
}
