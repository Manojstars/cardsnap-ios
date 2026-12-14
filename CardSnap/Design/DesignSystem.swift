import SwiftUI

/// Paper-and-ink tokens (see DESIGN-BRIEF.md). OKLCH values converted to sRGB approximations;
/// both themes defined, body contrast ≥ 4.5:1.
enum DS {
    static let ink = Color(light: Color(red: 0.10, green: 0.14, blue: 0.22),
                           dark: Color(red: 0.92, green: 0.94, blue: 0.97))
    static let paper = Color(light: Color(red: 0.985, green: 0.975, blue: 0.95),
                             dark: Color(red: 0.07, green: 0.09, blue: 0.13))
    static let surface = Color(light: .white, dark: Color(red: 0.12, green: 0.15, blue: 0.21))
    static let muted = Color(light: Color(red: 0.38, green: 0.42, blue: 0.50),
                             dark: Color(red: 0.65, green: 0.70, blue: 0.78))
    /// Amber stamp accent. Button fill uses the darker step so white text passes 4.5:1.
    static let accent = Color(light: Color(red: 0.62, green: 0.38, blue: 0.05),
                              dark: Color(red: 0.95, green: 0.68, blue: 0.28))
    static let accentFill = Color(red: 0.62, green: 0.38, blue: 0.05)
    static let success = Color(light: Color(red: 0.05, green: 0.45, blue: 0.36),
                               dark: Color(red: 0.35, green: 0.85, blue: 0.70))
    static let warning = Color(light: Color(red: 0.62, green: 0.38, blue: 0.05),
                               dark: Color(red: 0.95, green: 0.68, blue: 0.28))
    static let error = Color(light: Color(red: 0.72, green: 0.16, blue: 0.12),
                             dark: Color(red: 0.98, green: 0.55, blue: 0.50))

    static let radius: CGFloat = 14
    static let spacing: CGFloat = 16
}

extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(DS.accentFill.opacity(configuration.isPressed ? 0.85 : 1))
            .clipShape(RoundedRectangle(cornerRadius: DS.radius))
    }
}

struct ConfidenceBadge: View {
    var confidence: FieldConfidence?
    var body: some View {
        switch confidence {
        case .low:
            Label("Check this", systemImage: "exclamationmark.circle")
                .font(.caption).foregroundStyle(DS.warning)
        case .medium:
            Text("Verify").font(.caption).foregroundStyle(DS.muted)
        default:
            EmptyView()
        }
    }
}
