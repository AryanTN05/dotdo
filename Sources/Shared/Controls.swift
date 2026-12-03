import DotdoCore
import SwiftUI

/// The Reminders-style tick: an empty circle when open, a filled accent check when done.
/// The hit area is larger than the drawing.
struct CheckCircle: View {
    let done: Bool
    var size: CGFloat = 16
    var hitSize: CGFloat = 28

    var body: some View {
        Image(systemName: done ? "checkmark.circle.fill" : "circle")
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(done ? Ink.accent : Ink.dim)
            .frame(width: hitSize, height: hitSize)
            .contentShape(Rectangle())
    }
}

/// Small secondary text, for counts, dates and hints.
struct Caption: View {
    let text: String
    var size: CGFloat = 11
    var color: Color = Ink.muted

    var body: some View {
        Text(text).font(.system(size: size)).foregroundStyle(color)
    }
}

/// A section title, as in Control Center and System Settings.
struct SectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.muted)
            Spacer()
            if let trailing { Caption(text: trailing, size: 11, color: Ink.dim) }
        }
    }
}

/// A thin rounded progress bar in the accent colour.
struct ProgressBar: View {
    let done: Int
    let total: Int
    var color: Color = Ink.accent
    var height: CGFloat = 4

    var body: some View {
        let fraction = total == 0 ? 0 : CGFloat(done) / CGFloat(total)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.faint)
                Capsule().fill(color.gradient).frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: height)
    }
}

/// A small circular progress ring with the done/total count beside it; the brand gradient by default.
struct ProgressRing: View {
    let done: Int
    let total: Int
    var size: CGFloat = 26
    var style = AnyShapeStyle(Brand.gradient)

    var body: some View {
        let fraction = total == 0 ? 0 : CGFloat(done) / CGFloat(total)
        HStack(spacing: 8) {
            Text("\(done)/\(total)")
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(Ink.ink)
            ZStack {
                Circle().stroke(Ink.faint, lineWidth: 4)
                Circle().trim(from: 0, to: fraction)
                    .stroke(style, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: size, height: size)
        }
    }
}

/// A rounded text field with a plus icon and an Add button. Return adds and keeps the cursor for the
/// next one. `onSubmit` returns whether it saved; on failure the typed text stays so nothing is lost.
struct AddField: View {
    let prompt: String
    var autofocus = false
    let onSubmit: (String) -> Bool
    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.docMode) private var docMode

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        HStack(spacing: 7) {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 14))
                .foregroundStyle(focused ? Ink.accent : Ink.dim)
            ZStack(alignment: .leading) {
                if text.isEmpty { Caption(text: prompt, size: 13, color: Ink.dim).allowsHitTesting(false) }
                if !docMode {  // the docs renderer can't draw a live text field
                    TextField("", text: $text)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(Ink.ink)
                        .focused($focused)
                        .onSubmit(submit)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // A visible button, so adding doesn't depend on knowing to press Return.
            Button(action: submit) {
                Text("Add").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(empty ? Ink.dim : Color.white)
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(empty ? Ink.faint : Ink.accent))
            }
            .buttonStyle(.plain)
            .disabled(empty)
        }
        .padding(.leading, 8).padding(.trailing, 4)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Ink.fill)
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(focused ? Ink.accent.opacity(0.6) : Ink.hairline, lineWidth: focused ? 1.5 : 0.5))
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
