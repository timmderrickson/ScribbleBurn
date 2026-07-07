//
//  ContentView.swift
//  ScribbleBurn
//
//  Main screen: warm paper canvas + press-and-hold burn button.
//  No writings are saved between launches. Only minimal app preferences
//  (burn mode, haptics, onboarding flag) live in UserDefaults.
//

import SwiftUI
import PencilKit

struct ContentView: View {
    // The current PencilKit drawing — held in memory only.
    @State private var drawing = PKDrawing()

    // One guided release prompt per session. The user can refresh it or simply
    // ignore it and write anything. Never saved.
    @State private var prompt: String = Prompts.random()

    // After-burn release card — either an affirmation or an anonymous-style
    // reflection. `last` avoids showing the same message twice in a row.
    @State private var releaseMessage: ReleaseMessage? = nil
    @State private var lastReleaseMessage: ReleaseMessage? = nil

    // Selected burn animation style — persisted as a calm "default" so the
    // user's last choice is remembered between launches. No writings are stored.
    @AppStorage("scribbleburn.defaultBurnMode") private var burnMode: BurnMode = .ember

    // Honour the user's haptics preference for small UI ticks (e.g. new prompt).
    @AppStorage("scribbleburn.haptics") private var hapticsOn: Bool = true

    // When on, handwriting is read back as typed text (on-device Vision).
    @AppStorage("scribbleburn.convertToText") private var convertToText: Bool = false

    // Latest recognized text + a debounce token so we only run Vision after the
    // pen pauses, not on every stroke sample.
    @State private var recognizedText: String = ""
    @State private var recognizeWorkItem: DispatchWorkItem?

    // Per-mode visual exit effects, applied to the canvas during a burn.
    @State private var canvasOpacity: Double = 1
    @State private var canvasBlur: CGFloat = 0
    @State private var canvasScale: CGFloat = 1
    @State private var canvasOffset: CGSize = .zero

    // Bumped (new UUID) on each completed burn — drives BurnEffectOverlay.
    @State private var burnID: UUID? = nil

    // Settings sheet presentation.
    @State private var showSettings: Bool = false

    // Write vs. scroll. In scroll mode, finger drags pan the (taller-than-screen)
    // page instead of drawing, so longer entries can be scrolled through.
    @State private var isWriting: Bool = true

    // Optional typed-text note layered over the canvas. All in-memory only —
    // never saved, and cleared on a completed burn.
    @State private var typedText: String = ""
    @State private var textOffset: CGSize = .zero
    @State private var isEditingText: Bool = false
    @State private var isTextVisible: Bool = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.bottom, Theme.spacingS)

                promptBand
                    .padding(.bottom, Theme.spacingM)

                canvasCard
                    .padding(.bottom, Theme.spacingM)

                if convertToText {
                    recognizedReadout
                        .padding(.bottom, Theme.spacingM)
                }

                BurnModeSelector(selection: $burnMode)
                    .padding(.bottom, Theme.spacingL)

                burnSection
            }
            .padding(.horizontal, Theme.spacingM)
            .padding(.top, Theme.spacingM)
            .padding(.bottom, Theme.spacingL)

            // Per-mode particle + glow effects. Idle (paused) when burnID == nil
            // and between burns.
            BurnEffectOverlay(mode: burnMode, burnID: burnID)
                .allowsHitTesting(false)

            // Release card — appears briefly after a successful burn. Shows
            // either an affirmation or one anonymous-style reflection.
            if let message = releaseMessage {
                ReleaseOverlay(message: message) {
                    withAnimation(.easeInOut(duration: 0.9)) { releaseMessage = nil }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .animation(.easeInOut(duration: 0.9), value: releaseMessage)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Sections

    private var header: some View {
        ZStack {
            VStack(spacing: Theme.spacingXS) {
                Text("ScribbleBurn")
                    .font(.system(.headline, design: .serif).weight(.regular))
                    .foregroundStyle(Theme.muted)
                    .tracking(2)

                Text("Nothing is saved unless you choose.")
                    .font(Theme.subtitleFont)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }

            // Subtle settings affordance — top-right of the header band.
            HStack {
                Spacer()
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17, weight: .light))
                        .foregroundStyle(Theme.muted.opacity(0.75))
                        .padding(Theme.spacingXS)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Theme.spacingS)
    }

    // A gentle, optional invitation to begin — one prompt per session, with a
    // subtle control to draw a new one. The user can always ignore it entirely.
    private var promptBand: some View {
        VStack(alignment: .leading, spacing: Theme.spacingXS) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.spacingS) {
                Text(prompt)
                    .font(.system(.title3, design: .serif).italic())
                    .foregroundStyle(Theme.ink.opacity(0.80))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(.easeInOut(duration: 0.4), value: prompt)

                Button {
                    refreshPrompt()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Theme.muted)
                        .padding(Theme.spacingXS)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("New prompt")
            }

            Text("A place to begin — or write anything at all.")
                .font(Theme.subtitleFont)
                .foregroundStyle(Theme.muted.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var canvasCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.cornerLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.ink.opacity(0.08), radius: 18, x: 0, y: 6)

            // Subtle deterministic paper grain — sits between the surface fill
            // and the strokes, clipped to the card shape so it never bleeds out.
            PaperGrain()
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerLarge,
                                            style: .continuous))

            // The writing surface — strokes AND the typed note — share the same
            // burn effects, so both release together while the paper card stays
            // put.
            ZStack {
                PencilCanvasView(drawing: $drawing, isWriting: isWriting)

                TypedTextLayer(text: $typedText,
                               offset: $textOffset,
                               isEditing: $isEditingText,
                               isVisible: $isTextVisible)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerLarge,
                                        style: .continuous))
            .padding(Theme.spacingS)
            .opacity(canvasOpacity)
            .blur(radius: canvasBlur)
            .scaleEffect(canvasScale)
            .offset(canvasOffset)

            // "Aa" — add a typed note. Floats bottom-left; stays tappable even
            // while editing (it sits above the layer's tap catcher).
            textButton
                .padding(Theme.spacingM)
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: .bottomLeading)

            // Write / scroll toggle — floats in the corner so longer entries
            // can be scrolled through without every drag becoming ink.
            modeToggle
                .padding(Theme.spacingM)
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: .bottomTrailing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: drawing) { _, _ in
            scheduleRecognition()
        }
    }

    // "Aa" button — reveals/focuses the typed-note editor near the top of the
    // page. Tapping again while a note exists re-enters editing.
    private var textButton: some View {
        Button {
            beginTyping()
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "textformat")
                    .font(.system(size: 13, weight: .medium))
                Text("Aa")
                    .font(.system(.footnote, design: .serif).weight(.semibold))
            }
            .foregroundStyle(isTextVisible ? Theme.ember : Theme.muted)
            .padding(.horizontal, Theme.spacingS)
            .padding(.vertical, Theme.spacingXS)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.ink.opacity(0.12), radius: 6, x: 0, y: 2)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Theme.muted.opacity(0.15), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add typed text")
        .accessibilityHint("Type a note you can drag around the page")
    }

    // A small two-state pill. Tapping flips between writing and scrolling.
    private var modeToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { isWriting.toggle() }
        } label: {
            HStack(spacing: Theme.spacingXS) {
                Image(systemName: isWriting ? "pencil.tip" : "hand.draw")
                    .font(.system(size: 13, weight: .medium))
                Text(isWriting ? "Write" : "Scroll")
                    .font(.system(.footnote, design: .rounded).weight(.medium))
            }
            .foregroundStyle(isWriting ? Theme.ember : Theme.muted)
            .padding(.horizontal, Theme.spacingS)
            .padding(.vertical, Theme.spacingXS)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.ink.opacity(0.12), radius: 6, x: 0, y: 2)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Theme.muted.opacity(0.15), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isWriting ? "Switch to scroll mode" : "Switch to write mode")
        .accessibilityHint("In scroll mode, drag to move through a longer page")
    }

    // Subtle read-back of the handwriting, shown only when "Convert to text"
    // is enabled and Vision has found something legible.
    private var recognizedReadout: some View {
        HStack(alignment: .top, spacing: Theme.spacingS) {
            Image(systemName: "text.viewfinder")
                .font(.system(size: 13, weight: .light))
                .foregroundStyle(Theme.muted.opacity(0.7))
                .padding(.top, 2)

            Text(recognizedText.isEmpty ? "Reading your handwriting…" : recognizedText)
                .font(Theme.bodyFont)
                .foregroundStyle(recognizedText.isEmpty
                                 ? Theme.muted.opacity(0.7)
                                 : Theme.ink.opacity(0.85))
                .italic(recognizedText.isEmpty)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeInOut(duration: 0.3), value: recognizedText)
        }
        .padding(Theme.spacingM)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerMedium, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.ink.opacity(0.04), radius: 6, x: 0, y: 2)
        )
        .accessibilityLabel("Recognized text")
        .accessibilityValue(recognizedText)
    }

    private var burnSection: some View {
        BurnButton { performBurn() }
    }

    // MARK: - Handwriting recognition

    /// Debounce: wait for the pen to pause before asking Vision to read the
    /// strokes, so we aren't re-running recognition on every sampled point.
    private func scheduleRecognition() {
        guard convertToText else { return }

        recognizeWorkItem?.cancel()

        // Clear immediately once the page is blank so stale text doesn't linger.
        if drawing.bounds.width <= 2 || drawing.bounds.height <= 2 {
            recognizedText = ""
            return
        }

        let snapshot = drawing
        let work = DispatchWorkItem {
            HandwritingRecognizer.recognize(snapshot) { text in
                recognizedText = text
            }
        }
        recognizeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    // MARK: - Burn

    /// Reveal and focus the typed-note editor. Re-focuses an existing note.
    private func beginTyping() {
        if hapticsOn {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        isTextVisible = true
        isEditingText = true
    }

    private func performBurn() {
        let dur = Theme.burnAnimDuration

        // Dismiss the keyboard up front so the note burns as a static block.
        isEditingText = false

        // 1) Kick off the mode-specific particle/glow overlay.
        burnID = UUID()

        // 2) Animate the strokes out using the chosen mode.
        switch burnMode {
        case .ember:
            withAnimation(.easeInOut(duration: dur)) {
                canvasScale = 1.06
                canvasOpacity = 0
            }

        case .dissolve:
            withAnimation(.easeInOut(duration: dur)) {
                canvasBlur = 22
                canvasOpacity = 0
            }

        case .wind:
            withAnimation(.easeInOut(duration: dur)) {
                canvasOffset = CGSize(width: 60, height: -90)
                canvasOpacity = 0
            }
        }

        // 3) Once the visual burn lands, clear the in-memory drawing and reset
        //    the modifiers. The strokes are already invisible, so the snap-back
        //    isn't seen — only the empty paper card remains.
        // The released words shouldn't linger as text either.
        recognizeWorkItem?.cancel()
        recognizedText = ""

        DispatchQueue.main.asyncAfter(deadline: .now() + dur) {
            drawing = PKDrawing()
            isWriting = true
            // Clear the typed note too — both forms of writing are released.
            typedText = ""
            isTextVisible = false
            textOffset = .zero
            canvasOpacity = 1
            canvasBlur = 0
            canvasScale = 1
            canvasOffset = .zero
        }

        // 4) Release card fades in as the burn finishes — an affirmation or a
        //    single anonymous-style reflection ("you are not alone").
        DispatchQueue.main.asyncAfter(deadline: .now() + dur * 0.8) {
            let next = ReleaseMessages.next(excluding: lastReleaseMessage)
            lastReleaseMessage = next
            withAnimation(.easeInOut(duration: 0.9)) {
                releaseMessage = next
            }
        }
    }

    // MARK: - Prompt

    /// Draw a fresh prompt — optional, never required. A soft selection tick if
    /// haptics are enabled.
    private func refreshPrompt() {
        if hapticsOn {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        withAnimation(.easeInOut(duration: 0.4)) {
            prompt = Prompts.random(excluding: prompt)
        }
    }
}

// MARK: - Release overlay

/// Shown once after a completed burn. Presents EITHER a contemplative
/// affirmation or a single anonymous-style reflection. There is no browsing,
/// no feed, no likes — just one quiet message, then "Begin again."
private struct ReleaseOverlay: View {
    let message: ReleaseMessage
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            // Warm wash — softer than an opaque cover. Adapts to night mode.
            Theme.background.opacity(0.96).ignoresSafeArea()

            VStack(spacing: Theme.spacingL) {
                Spacer()

                // A small ember mark — the trace of what just released.
                Circle()
                    .fill(Theme.emberSoft.opacity(0.35))
                    .frame(width: 8, height: 8)
                    .overlay(
                        Circle().stroke(Theme.ember.opacity(0.45), lineWidth: 0.5)
                    )

                content

                Spacer()

                Button(action: onDismiss) {
                    Text("Begin again")
                        .font(.system(.footnote, design: .serif))
                        .tracking(1.5)
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, Theme.spacingL)
                        .padding(.vertical, Theme.spacingS)
                }
                .padding(.bottom, Theme.spacingXL)
                .accessibilityLabel("Dismiss and return to a blank page")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onDismiss)
    }

    @ViewBuilder private var content: some View {
        switch message {
        case .affirmation(let text):
            Text(text)
                .font(Theme.affirmationFont)
                .foregroundStyle(Theme.ink.opacity(0.88))
                .multilineTextAlignment(.center)
                .lineSpacing(8)
                .padding(.horizontal, Theme.spacingXL)

        case .secret(let text):
            VStack(spacing: Theme.spacingM) {
                Text("SOMEONE ELSE RELEASED")
                    .font(.system(.caption, design: .serif))
                    .tracking(2)
                    .foregroundStyle(Theme.muted)

                Text("“\(text)”")
                    .font(Theme.affirmationFont)
                    .foregroundStyle(Theme.ink.opacity(0.90))
                    .multilineTextAlignment(.center)
                    .lineSpacing(8)
                    .padding(.horizontal, Theme.spacingXL)

                Text("You are not alone.")
                    .font(Theme.subtitleFont)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, Theme.spacingXS)
            }
        }
    }
}

#Preview {
    ContentView()
}
