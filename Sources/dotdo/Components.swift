import AppKit
import DotdoCore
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
