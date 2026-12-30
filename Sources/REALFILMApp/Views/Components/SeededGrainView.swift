import SwiftUI
import RealFilmCore

/// Renders a deterministic seeded clumped grain patch directly from `SeededGrainEngine`.
struct SeededGrainView: View {
    let stock: FilmStockProfile
    let seed: UInt64

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Grain specimen")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(RFTheme.ink)
                Spacer()
                Text("Illustrative — seeded preview")
                    .font(.caption2)
                    .italic()
                    .foregroundStyle(RFTheme.ink3)
            }

            if let image = renderGrainImage() {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .frame(height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: RFTheme.rSharp))
                    .overlay(RoundedRectangle(cornerRadius: RFTheme.rSharp).strokeBorder(RFTheme.border, lineWidth: 1))
                    .accessibilityLabel("Deterministic seeded grain preview patch for \(stock.name), seed \(String(format: "0x%llX", seed)).")
            }
        }
    }

    private func renderGrainImage() -> UIImage? {
        let w = 220
        let h = 44
        let floats = SeededGrainEngine.renderPreviewPatch(
            width: w, height: h,
            params: stock.grain, seed: seed, baseTone: 0.50
        )
        var rgba = [UInt8](repeating: 255, count: w * h * 4)
        for i in 0..<(w * h) {
            let v = UInt8(max(0, min(255, Int(floats[i] * 255))))
            rgba[i * 4] = min(255, v &+ 2)
            rgba[i * 4 + 1] = v
            rgba[i * 4 + 2] = v >= 3 ? v - 3 : 0
            rgba[i * 4 + 3] = 255
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let cg = CGImage(
                width: w, height: h,
                bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ) else { return nil }
        return UIImage(cgImage: cg)
    }
}
