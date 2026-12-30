import SwiftUI
import RealFilmCore

struct ScannerView: View {
    @EnvironmentObject private var lab: LabStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 6) {
                    ZStack {
                        RFTheme.wellBg
                        if let img = lab.positiveScanImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFit()
                        }
                    }
                    .aspectRatio(3.0 / 2.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                    .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))

                    HStack {
                        Text("Hardware-inspired profile output")
                            .font(.caption2)
                            .foregroundStyle(RFTheme.ink3)
                        Spacer()
                        Text("Regenerable")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .foregroundStyle(RFTheme.ok)
                            .background(RFTheme.okBg, in: Capsule())
                    }
                }
                .padding(.horizontal, 16)

                Text("SCANNER PROFILES")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(RFTheme.ink3)
                    .padding(.horizontal, 16)

                VStack(spacing: 0) {
                    ForEach(lab.catalog.scanners) { sc in
                        Button {
                            lab.selectedScannerID = sc.id
                            lab.persistScannerSelection()
                            lab.refreshPreviews()
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sc.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(RFTheme.ink)
                                    Text(sc.description)
                                        .font(.caption2)
                                        .foregroundStyle(RFTheme.ink3)
                                }
                                Spacer()
                                ZStack {
                                    Circle()
                                        .strokeBorder(lab.selectedScannerID == sc.id ? RFTheme.accent : RFTheme.border, lineWidth: 1.5)
                                        .frame(width: 22, height: 22)
                                    if lab.selectedScannerID == sc.id {
                                        Circle()
                                            .fill(RFTheme.accent)
                                            .frame(width: 11, height: 11)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 58)
                            .background(lab.selectedScannerID == sc.id ? RFTheme.surface : Color.clear)
                        }
                        Divider().padding(.leading, 16)
                    }
                }
                .overlay(Rectangle().fill(RFTheme.border).frame(height: 1), alignment: .top)
                .overlay(Rectangle().fill(RFTheme.border).frame(height: 1), alignment: .bottom)

                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        HStack {
                            Text("Seeded grain strength")
                                .font(.subheadline)
                            Spacer()
                            Text("\(Int(lab.scanAdjustments.grainStrengthPercent))%")
                                .font(.caption.monospaced())
                                .foregroundStyle(RFTheme.ink2)
                        }
                        Slider(value: $lab.scanAdjustments.grainStrengthPercent, in: 0...100, step: 1) { editing in
                            if !editing { lab.refreshPreviews() }
                        }
                        .tint(RFTheme.accent)
                    }

                    Toggle("Include film rebate border", isOn: $lab.scanAdjustments.includeRebateBorder)
                        .tint(RFTheme.accent)
                        .onChange(of: lab.scanAdjustments.includeRebateBorder) { _, _ in
                            lab.refreshPreviews()
                        }
                }
                .padding(.horizontal, 16)
            }
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(RFTheme.bg)
        .navigationTitle("Scanner")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink("Export") {
                    ExportView()
                }
                .foregroundStyle(RFTheme.accent)
            }
        }
    }
}
