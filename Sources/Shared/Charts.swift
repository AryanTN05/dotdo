import SwiftUI

/// One bar per day, scaled to the busiest day. Today is the solid accent bar on the right.
struct BarChart: View {
    let counts: [Int]
    static let height: CGFloat = 40

    var body: some View {
        let peak = max(counts.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(counts.enumerated()), id: \.offset) { index, count in
                let height = count == 0 ? 2 : max(4, CGFloat(count) / CGFloat(peak) * Self.height)
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(
                        count == 0
                            ? AnyShapeStyle(Ink.faint)
                            : (index == counts.count - 1 ? AnyShapeStyle(Brand.dot) : AnyShapeStyle(Brand.barGradient)))
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
            }
        }
        .frame(height: Self.height, alignment: .bottom)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.fill))
    }
}

struct Stat: View {
    let symbol: String
    let color: Color
    let label: String
    let value: Int
    var unit = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                Text("\(value)\(unit)").font(.system(size: 17, weight: .semibold, design: .rounded).monospacedDigit())
                Spacer(minLength: 0)
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
            }
            Caption(text: label, size: 11)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Ink.fill))
    }
}
