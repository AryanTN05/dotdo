import SwiftUI

/// Ring when open, ring with a dot inside when done. The hit area is larger than the drawing.
struct CheckDot: View {
    let done: Bool
    var size: CGFloat = 16
    var hitSize: CGFloat = 28

    var body: some View {
        ZStack {
            Circle().strokeBorder(done ? Ink.ink : Ink.muted, lineWidth: 1.5)
            if done { Circle().fill(Ink.ink).padding(size / 4) }
        }
        .frame(width: size, height: size)
        .frame(width: hitSize, height: hitSize)
        .contentShape(Rectangle())
    }
}

/// Uppercase mono label with Nothing-style letter spacing.
struct MonoLabel: View {
    let text: String
    var size: CGFloat = 11
    var color: Color = Ink.muted

    var body: some View {
        Text(text.uppercased()).font(Typeface.mono(size)).tracking(1.1).foregroundStyle(color)
    }
}

/// "+ ADD TASK" style input. Return adds and keeps the cursor for the next one.
/// `onSubmit` returns whether it saved; on failure the typed text stays so nothing is lost.
struct AddField: View {
    let prompt: String
    var autofocus = false
    let onSubmit: (String) -> Bool
    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.docMode) private var docMode

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        HStack(spacing: 8) {
            Text("+").font(Typeface.mono(14)).foregroundStyle(focused ? Ink.ink : Ink.muted)
            ZStack(alignment: .leading) {
                if text.isEmpty { MonoLabel(text: prompt, color: Ink.dim).allowsHitTesting(false) }
                if !docMode {  // the docs renderer can't draw a live text field
                    TextField("", text: $text)
                        .textFieldStyle(.plain)
                        .font(Typeface.sans(13))
                        .foregroundStyle(Ink.ink)
                        .focused($focused)
                        .onSubmit(submit)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // A visible button, so adding doesn't depend on knowing to press Return.
            Button(action: submit) {
                Text("ADD").font(Typeface.mono(10, weight: 600)).tracking(1)
                    .foregroundStyle(empty ? Ink.dim : Ink.bg)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(empty ? Ink.faint : Ink.ink))
            }
            .buttonStyle(.plain)
            .disabled(empty)
        }
        .padding(.leading, 12).padding(.trailing, 5)
        .frame(height: 34)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(focused ? Ink.muted : Ink.hairline, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .frame(height: Metrics.add)
        .onAppear {
            if autofocus { DispatchQueue.main.async { focused = true } }
        }
    }

    private func submit() {
        if onSubmit(text) { text = "" }
        focused = true
    }
}

/// Inline rename. Return saves; Esc (handled by the panel) cancels.
struct RenameField: View {
    let initial: String
    let font: Font
    let onCommit: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .font(font)
            .foregroundStyle(Ink.ink)
            .focused($focused)
            .onSubmit { onCommit(text) }
            .onAppear {
                text = initial
                DispatchQueue.main.async { focused = true }
            }
    }
}
/// A full-width bar made of dots, filled in proportion to done/total.
struct DotBar: View {
    let done: Int
    let total: Int
    var dots = 44

    var body: some View {
        let filled = total == 0 ? 0 : Int((Double(done) / Double(total) * Double(dots)).rounded())
        HStack(spacing: 3.5) {
            ForEach(0..<dots, id: \.self) { i in
                Circle().fill(i < filled ? Ink.ink : Ink.faint).frame(width: 4, height: 4)
            }
        }
    }
}

/// One column of dots per value, filled from the bottom in proportion to the largest. Columns share the
/// width equally. `highlight` is drawn in full ink (today, the best day); the rest are muted.
/// `labels` puts a small caption under each column.
struct DotColumns: View {
    let counts: [Int]
    var rows = 8
    var dot: CGFloat = 4
    var gap: CGFloat = 2
    var highlight: Int? = nil
    var labels: [String]? = nil

    var body: some View {
        let peak = max(counts.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(counts.enumerated()), id: \.offset) { index, count in
                let lit = count == 0 ? 0 : max(1, Int((Double(count) / Double(peak) * Double(rows)).rounded()))
                VStack(spacing: gap) {
                    ForEach(0..<rows, id: \.self) { row in
                        Circle()
                            .fill(rows - row <= lit ? (index == highlight ? Ink.ink : Ink.muted) : Ink.faint)
                            .frame(width: dot, height: dot)
                    }
                    if let labels {
                        MonoLabel(text: labels[index], size: 8, color: index == highlight ? Ink.ink : Ink.dim)
                            .fixedSize().frame(height: 12).padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct Stat: View {
    let label: String
    let value: Int
    var unit = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            MonoLabel(text: label, size: 8, color: Ink.dim)
            Text("\(value)\(unit)").font(Typeface.doto(20))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Ink.hairline).frame(height: 1) }
}

/// A titled block: a small mono title (and an optional note on the right) above the content.
struct Block<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                MonoLabel(text: title, size: 9, color: Ink.dim)
                Spacer()
                if let trailing { MonoLabel(text: trailing, size: 9, color: Ink.dim) }
            }
            content
        }
    }
}

/// A grey card with a hairline edge, for a block of numbers or a chart.
struct Card<Content: View>: View {
    var padding: CGFloat = 12
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Ink.surface)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Ink.hairline, lineWidth: 1)))
    }
}

/// A 3×3 grid of dots with one line of mono text, for an empty list.
struct EmptyState: View {
    let text: String

    var body: some View {
        VStack(spacing: 10) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(0..<3, id: \.self) { row in
                    GridRow {
                        ForEach(0..<3, id: \.self) { column in
                            Circle().fill(row == 1 && column == 1 ? Ink.ink : Ink.faint).frame(width: 5, height: 5)
                        }
                    }
                }
            }
            MonoLabel(text: text, size: 10, color: Ink.dim)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}
