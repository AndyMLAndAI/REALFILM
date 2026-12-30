import SwiftUI
import RealFilmCore

struct ProvenanceBadge: View {
    let text: String
    let style: Style

    enum Style {
        case measured
        case estimated
        case tuned
        case legacy
    }

    init(_ basis: ProvenanceBasis, overrideText: String? = nil) {
        self.text = overrideText ?? basis.shortLabel
        switch basis {
        case .experimentallyMeasured: self.style = .measured
        case .manufacturerPublished: self.style = .estimated
        case .estimatedFromPublishedGraphs: self.style = .estimated
        case .artisticallyTuned: self.style = .tuned
        }
    }

    init(legacy text: String) {
        self.text = text
        self.style = .legacy
    }

    init(confirmed text: String) {
        self.text = text
        self.style = .measured
    }

    var body: some View {
        HStack(spacing: 5) {
            if style == .measured {
                Circle()
                    .fill(RFTheme.ok)
                    .frame(width: 5, height: 5)
            }
            Text(text)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(foreground)
        .background(background, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(borderColor, style: StrokeStyle(lineWidth: 1, dash: style == .tuned ? [3, 2] : []))
        )
        .accessibilityLabel(text)
    }

    private var foreground: Color {
        switch style {
        case .measured: return RFTheme.ok
        case .legacy: return RFTheme.warn
        case .estimated, .tuned: return RFTheme.ink2
        }
    }

    private var background: Color {
        switch style {
        case .measured: return RFTheme.okBg
        case .legacy: return RFTheme.warnBg
        case .estimated, .tuned: return .clear
        }
    }

    private var borderColor: Color {
        switch style {
        case .measured, .legacy: return .clear
        case .estimated, .tuned: return RFTheme.border
        }
    }
}
