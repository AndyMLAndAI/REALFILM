import SwiftUI
import RealFilmCore

/// Plots actual H&D characteristic curve coordinates directly from a StockProfile JSON file.
/// Always carries an explicit honest label stating whether the data is estimated or measured.
struct HDCurveView: View {
    let stock: FilmStockProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Characteristic curve")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(RFTheme.ink)
                Spacer()
                Text(stock.provenance.isCalibratedOrMeasured ? "Measured" : "Illustrative — \(stock.provenance.shortLabel.lowercased())")
                    .font(.caption2)
                    .italic()
                    .foregroundStyle(RFTheme.ink3)
            }

            Canvas { ctx, size in
                let padL: CGFloat = 18
                let padR: CGFloat = 10
                let padT: CGFloat = 10
                let padB: CGFloat = 18
                let plotW = size.width - padL - padR
                let plotH = size.height - padT - padB

                let gridColor = Color.secondary.opacity(0.28)
                var axes = Path()
                axes.move(to: CGPoint(x: padL, y: padT))
                axes.addLine(to: CGPoint(x: padL, y: padT + plotH))
                axes.addLine(to: CGPoint(x: padL + plotW, y: padT + plotH))
                ctx.stroke(axes, with: .color(gridColor), lineWidth: 1)

                var mid = Path()
                mid.move(to: CGPoint(x: padL, y: padT + plotH / 2))
                mid.addLine(to: CGPoint(x: padL + plotW, y: padT + plotH / 2))
                mid.move(to: CGPoint(x: padL + plotW / 2, y: padT))
                mid.addLine(to: CGPoint(x: padL + plotW / 2, y: padT + plotH))
                ctx.stroke(mid, with: .color(gridColor.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

                let dMin = stock.characteristicCurve.dMin
                let dMax = max(dMin + 0.5, stock.characteristicCurve.dMax)

                func strokeCurve(_ pts: [[Double]], color: Color, width: CGFloat) {
                    guard pts.count >= 2 else { return }
                    var path = Path()
                    for (idx, p) in pts.enumerated() where p.count == 2 {
                        let nx = CGFloat((p[0] + 2.5) / 5.0)
                        let ny = CGFloat((p[1] - dMin) / (dMax - dMin))
                        let pt = CGPoint(x: padL + nx * plotW, y: padT + (1.0 - ny) * plotH)
                        if idx == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                    ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                }

                if stock.category == .bwNegative {
                    strokeCurve(stock.characteristicCurve.g, color: RFTheme.accent, width: 2.2)
                } else {
                    strokeCurve(stock.characteristicCurve.r, color: RFTheme.accent.opacity(0.95), width: 2.0)
                    strokeCurve(stock.characteristicCurve.g, color: RFTheme.ok.opacity(0.75), width: 1.4)
                    strokeCurve(stock.characteristicCurve.b, color: Color.blue.opacity(0.55), width: 1.2)
                }
            }
            .frame(height: 120)
            .padding(8)
            .background(RFTheme.surface, in: RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: RFTheme.rControl, style: .continuous).strokeBorder(RFTheme.border, lineWidth: 1))
            .accessibilityLabel("Characteristic H and D density curve for \(stock.name). Basis: \(stock.provenance.shortLabel).")
        }
    }
}
