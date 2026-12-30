import SwiftUI

extension Growth {
    init(workouts: [Workout]) {
        self.init(dates: workouts.compactMap {
            $0.durationMinutes > 0 || ($0.healthSeconds ?? 0) > 0 || $0.training?.sets.isEmpty == false ? $0.date : nil
        })
    }
}

struct GrowthCard: View {
    let growth: Growth
    var target: Int? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { expanded.toggle() }
            } label: {
                HStack {
                    Image(systemName: growth.total == 0 ? "leaf" : "leaf.fill").foregroundStyle(FitnessTheme.reward).font(.title2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(growth.stage).font(.headline)
                        Text(target.map { "Last 7 days · \(growth.weekly) of \($0) days" } ?? "Training days · \(growth.total)").font(.subheadline)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }.frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint(expanded ? "Hide milestones" : "Show milestones")
            if let target {
                HStack(spacing: 6) {
                    ForEach(0..<target, id: \.self) { index in
                        Capsule().fill(index < growth.weekly ? FitnessTheme.reward : Color.white.opacity(0.24)).frame(height: 8)
                    }
                }.accessibilityHidden(true)
            }
            Text(growth.weekly >= (target ?? 8) ? "Weekly goal met. Take time to recharge." : growth.next).font(.callout).foregroundStyle(FitnessTheme.reward)
            if expanded {
                Text("One leaf per training day, even for a short session. Rest days never reset your milestones.").font(.footnote)
                ForEach(Growth.stages, id: \.0) { count, name in
                    Label("\(name) · \(count) \(count == 1 ? "day" : "days")", systemImage: growth.total >= count ? "checkmark.circle.fill" : "circle")
                        .accessibilityValue(growth.total >= count ? "Earned" : "Not yet earned")
                }
            }
        }.padding().foregroundStyle(.white).background(FitnessTheme.ink, in: RoundedRectangle(cornerRadius: 22))
    }
}

enum FitnessTheme {
    static let name = "RepSprout"
    // Fixed pairs for the dark workout console and high-emphasis actions.
    static let ink = rgb(0x181B32)
    static let action = rgb(0xFF8066)
    static let recovery = rgb(0xB7BFFF)
    static let reward = rgb(0xFFCA92)
    static let message = rgb(0x404998)

    // Links and data marks need darker variants on white cards.
    static let primary = adaptive(0x3C4696, 0xB7BFFF)
    static let secondary = adaptive(0x674497, 0xD1B3F6)
    static let accent = adaptive(0xAA3825, 0xFF947F)
    static let energy = accent
    static let warning = adaptive(0x844706, 0xFFCA92)

    private static func rgb(_ value: Int) -> Color {
        Color(.sRGB, red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
    }

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        let day = UIColor(rgb(light)), night = UIColor(rgb(dark))
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? night : day })
    }

    #if os(iOS)
    static let surface = Color(.secondarySystemBackground)
    static let elevatedSurface = Color(.tertiarySystemBackground)
    static let background = Color(.systemBackground)
    #else
    static let surface = Color.gray.opacity(0.12)
    static let elevatedSurface = Color.gray.opacity(0.18)
    static let background = Color.white
    #endif

    static let darkBackground = rgb(0x10111B)
    static let darkSurface = rgb(0x1C1D29)

    static func colorScheme(for preference: String) -> ColorScheme? {
        switch preference.lowercased() {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    static func appBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? darkBackground : rgb(0xF6F6FA)
    }

    static func cardBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? darkSurface : .white
    }
}

struct ProductCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(FitnessTheme.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 1)
            }
            .shadow(color: FitnessTheme.ink.opacity(colorScheme == .dark ? 0 : 0.05), radius: 12, y: 5)
    }
}

extension View {
    func workoutAction() -> some View {
        buttonStyle(.borderedProminent).controlSize(.large).fontWeight(.semibold)
            .tint(FitnessTheme.action).foregroundStyle(FitnessTheme.ink)
    }

    func productCard() -> some View {
        modifier(ProductCardModifier())
    }
}
