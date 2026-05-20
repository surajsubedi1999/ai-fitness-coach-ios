import SwiftUI

enum FitnessTheme {
    static let primary = Color(red: 0.0, green: 0.86, blue: 0.72)
    static let secondary = Color(red: 0.30, green: 0.42, blue: 1.0)
    static let accent = Color(red: 1.0, green: 0.38, blue: 0.17)
    static let energy = Color(red: 0.73, green: 1.0, blue: 0.20)
    static let warning = Color(red: 1.0, green: 0.76, blue: 0.16)

    #if os(iOS)
    static let surface = Color(.secondarySystemBackground)
    static let elevatedSurface = Color(.tertiarySystemBackground)
    static let background = Color(.systemBackground)
    #else
    static let surface = Color.gray.opacity(0.12)
    static let elevatedSurface = Color.gray.opacity(0.18)
    static let background = Color.white
    #endif

    static let darkBackground = Color(red: 0.02, green: 0.03, blue: 0.07)
    static let darkSurface = Color(red: 0.07, green: 0.09, blue: 0.15)

    static func colorScheme(for preference: String) -> ColorScheme? {
        switch preference.lowercased() {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    static func appBackground(for colorScheme: ColorScheme) -> LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                colors: [darkBackground, Color(red: 0.03, green: 0.10, blue: 0.12), Color(red: 0.06, green: 0.04, blue: 0.12)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [Color(red: 0.95, green: 1.0, blue: 0.98), Color(red: 0.93, green: 0.96, blue: 1.0), Color.white],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func cardBackground(for colorScheme: ColorScheme) -> some ShapeStyle {
        colorScheme == .dark ? darkSurface.opacity(0.92) : Color.white.opacity(0.92)
    }
}

struct ProductCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(FitnessTheme.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [FitnessTheme.primary.opacity(0.55), FitnessTheme.secondary.opacity(0.25), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: FitnessTheme.primary.opacity(colorScheme == .dark ? 0.16 : 0.08), radius: 18, x: 0, y: 10)
    }
}

extension View {
    func productCard() -> some View {
        modifier(ProductCardModifier())
    }
}
