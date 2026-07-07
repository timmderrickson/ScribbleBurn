//
//  TypedTextLayer.swift
//  ScribbleBurn
//
//  An optional typed-note layer that floats over the PencilKit canvas, like a
//  movable text block in Apple Notes. It has two states:
//
//    • Editing  — a focused, transparent TextEditor near the top of the page
//                 with a "Write what's looping…" placeholder. A full-area tap
//                 catcher dismisses the keyboard on an outside tap.
//    • Resting  — the typed text rendered as a static block the user can drag
//                 anywhere on the page; tapping it re-enters editing.
//
//  Everything is held in @State by the parent (plain String + CGSize) — nothing
//  is saved, fetched, or logged. The layer only participates in hit-testing
//  while visible/editing, so it never steals touches from drawing otherwise.
//

import SwiftUI

struct TypedTextLayer: View {
    @Binding var text: String
    @Binding var offset: CGSize
    @Binding var isEditing: Bool
    @Binding var isVisible: Bool

    @FocusState private var focused: Bool
    /// Captured at the start of a drag so movement accumulates from the block's
    /// committed position rather than snapping to the touch point.
    @State private var dragOrigin: CGSize? = nil

    private let placeholder = "Write what's looping…"
    private let editorHeight: CGFloat = 170

    var body: some View {
        GeometryReader { geo in
            let blockWidth = max(180, geo.size.width * 0.86)

            ZStack(alignment: .topLeading) {
                // Outside-tap catcher — only while editing. Being hittable, it
                // also keeps stray drags from drawing on the canvas beneath.
                if isEditing {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { endEditing() }
                }

                if isVisible {
                    block(width: blockWidth)
                        .offset(offset)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        // Ignore touches entirely when there's nothing to interact with, so the
        // canvas receives drawing input normally.
        .allowsHitTesting(isVisible || isEditing)
        .onChange(of: isEditing) { _, editing in
            if editing {
                // Defer so the TextEditor is in the hierarchy before focusing.
                DispatchQueue.main.async { focused = true }
            } else {
                focused = false
            }
        }
        .onChange(of: focused) { _, nowFocused in
            // Keyboard dismissed by the system (or our catcher) — leave editing.
            if !nowFocused && isEditing { endEditing() }
        }
    }

    // MARK: - Block

    @ViewBuilder private func block(width: CGFloat) -> some View {
        if isEditing {
            editor
                .frame(width: width, height: editorHeight, alignment: .topLeading)
        } else {
            staticText
                .frame(width: width, alignment: .topLeading)
        }
    }

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            // Faint active-field wash so the editing region reads on the paper.
            RoundedRectangle(cornerRadius: Theme.cornerSmall, style: .continuous)
                .fill(Theme.ink.opacity(0.03))

            if text.isEmpty {
                Text(placeholder)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
                    .padding(.leading, 6)
                    .allowsHitTesting(false)
            }

            TextEditor(text: $text)
                .focused($focused)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.ink)
                .tint(Theme.ember)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
        }
    }

    private var staticText: some View {
        Text(text.isEmpty ? placeholder : text)
            .font(Theme.bodyFont)
            .foregroundStyle(text.isEmpty ? Theme.muted : Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
            .onTapGesture { isEditing = true }
            .gesture(dragGesture)
            .accessibilityLabel("Typed note")
            .accessibilityHint("Double tap to edit, or drag to move")
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                let base = dragOrigin ?? offset
                if dragOrigin == nil { dragOrigin = offset }
                offset = CGSize(width: base.width + value.translation.width,
                                height: base.height + value.translation.height)
            }
            .onEnded { _ in dragOrigin = nil }
    }

    // MARK: - Transitions

    private func endEditing() {
        isEditing = false
        // An empty note leaves no stray placeholder block behind.
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            text = ""
            isVisible = false
            offset = .zero
        }
    }
}
