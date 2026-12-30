import SwiftUI
import RealFilmCore

struct RollArchiveView: View {
    @EnvironmentObject private var lab: LabStore

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                ForEach(lab.rolls) { roll in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(roll.title)
                                .font(RFTheme.displayFont(.title3, weight: .medium))
                                .foregroundStyle(RFTheme.ink)
                            Spacer()
                            Text("\(roll.status.displayLabel) · \(roll.frames.count)/\(roll.frameCapacity)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(statusColor(roll.status))
                        }

                        HStack {
                            let stockName = lab.catalog.stock(id: roll.stockId)?.name ?? roll.stockId
                            let procName = lab.catalog.process(id: roll.processId)?.name ?? roll.processId.uppercased()
                            Text("\(stockName) · \(procName)")
                                .font(.subheadline)
                                .foregroundStyle(RFTheme.ink2)
                            Spacer()
                            Text("EI \(roll.exposureIndex)")
                                .font(.caption.monospaced())
                                .foregroundStyle(RFTheme.ink3)
                        }

                        // Contact-sheet strip (sharp 2pt frames + dashed unexposed slots)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                            ForEach(roll.frames.suffix(4)) { frame in
                                NavigationLink {
                                    NegativeViewerView(targetFrame: frame)
                                } label: {
                                    VStack(spacing: 2) {
                                        Color.clear
                                            .aspectRatio(3.0 / 2.0, contentMode: .fit)
                                            .overlay {
                                                if let thumb = lab.thumbnailCache[frame.id] {
                                                    Image(uiImage: thumb)
                                                        .resizable()
                                                        .scaledToFill()
                                                } else {
                                                    ZStack {
                                                        RFTheme.wellSurface
                                                        Text(frame.frameLabel)
                                                            .font(.caption.monospaced())
                                                            .foregroundStyle(RFTheme.wellInk)
                                                    }
                                                }
                                            }
                                            .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                                            .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))
                                            .onAppear { lab.ensureThumbnail(for: frame) }
                                        Text(frame.grainSeedHex.prefix(8))
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundStyle(RFTheme.ink3)
                                    }
                                }
                                .accessibilityLabel("Open negative frame \(frame.frameLabel)")
                            }

                            if roll.frames.count < roll.frameCapacity {
                                let remainingSlots = max(0, 4 - min(4, roll.frames.count))
                                ForEach(0..<remainingSlots, id: \.self) { offset in
                                    RoundedRectangle(cornerRadius: RFTheme.rSharp)
                                        .strokeBorder(RFTheme.border, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                        .aspectRatio(3.0 / 2.0, contentMode: .fit)
                                        .overlay {
                                            Text("\(roll.frames.count + offset + 1)")
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(RFTheme.ink3)
                                        }
                                }
                            }
                        }

                        if let latest = roll.frames.last {
                            HStack {
                                Text(latest.exposureSummary)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(RFTheme.ink3)
                                Spacer()
                                NavigationLink("Inspect .rfneg") {
                                    NegativeViewerView(targetFrame: latest)
                                }
                                .font(.caption.weight(.medium))
                                .foregroundStyle(RFTheme.accent)
                                .frame(minHeight: 44)
                            }
                        }
                    }
                    .contextMenu {
                        if roll.status != .archived {
                            Button {
                                lab.archiveRoll(id: roll.id)
                            } label: {
                                Label("Archive roll", systemImage: "archivebox")
                            }
                        }
                    }
                    .padding(.top, 12)
                    .overlay(Rectangle().fill(RFTheme.border).frame(height: 1), alignment: .top)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(RFTheme.bg)
        .navigationTitle("Rolls")
        .navigationBarTitleDisplayMode(.large)
    }

    private func statusColor(_ status: RollStatus) -> Color {
        switch status {
        case .loaded: return RFTheme.accent
        case .undeveloped: return RFTheme.warn
        case .archived: return RFTheme.ok
        }
    }
}
