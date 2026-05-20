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
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.14), in: Circle())

            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)

            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .tracking(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .productCard()
    }
}
