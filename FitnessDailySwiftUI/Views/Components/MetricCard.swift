import SwiftUI

struct MetricCard: View {
    let title: String
    let value: String
    let systemImage: String
    var tint: Color = FitnessTheme.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)

            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)

            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(FitnessTheme.surface, in: RoundedRectangle(cornerRadius: 8))
    }
}
