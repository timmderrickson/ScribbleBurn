//
//  BurnButton.swift
//  ScribbleBurn
//
//  A press-and-hold button that fills with a warm ember gradient as it progresses.
//  Releasing early cancels and resets. Completing the hold invokes `onComplete`.
//

import SwiftUI

struct BurnButton: View {
    /// Called once the user has held the button for the full duration.
    let onComplete: () -> Void

    /// Total seconds the user must hold to trigger the burn.
    var duration: Double = Theme.burnHoldDuration

    @State private var progress: Double = 0   // 0...1
    @State private var isPressing: Bool = false
    @State private var timer: Timer?

    // Honour the user's haptics preferences. `richHaptics` upgrades the
    // completion feedback to the CoreHaptics swell when supported.
    @AppStorage("scribbleburn.haptics")     private var hapticsOn: Bool = true
    @AppStorage("scribbleburn.richHaptics") private var richHapticsOn: Bool = true

    var body: some View {
        ZStack(alignment: .leading) {
            // Base capsule — calm, warm-dark "rest" state in both light & night.
            Capsule()
                .fill(Theme.burnRest)

            // Progress fill — warm ember sweeping left to right.
            GeometryReader { geo in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Theme.ember, Theme.emberSoft],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: geo.size.width * progress)
                    .animation(.linear(duration: 0.05), value: progress)
            }
            .clipShape(Capsule())

            // Label
            HStack {
                Spacer()
                Label("Press and hold to burn", systemImage: "flame.fill")
                    .font(Theme.buttonFont)
                    .foregroundStyle(Theme.onBurn)
                    .padding(.vertical, Theme.spacingM)
                Spacer()
            }
        }
        .frame(height: 64)
        .scaleEffect(isPressing ? 0.98 : 1.0)
        .animation(.easeOut(duration: 0.15), value: isPressing)
        .contentShape(Capsule())
        // A 0-distance drag gesture gives us reliable press-down / release callbacks,
        // which LongPressGesture alone doesn't expose cleanly.
        .gestureSimultaneously(start: startHold, cancel: cancelHold)
        .accessibilityLabel("Press and hold to burn the page")
        .accessibilityHint("Hold for about two seconds to release your rumination.")
    }

    // MARK: - Hold logic

    private func startHold() {
        guard !isPressing else { return }
        isPressing = true

        // Soft tick of haptic feedback at start — only when haptics are enabled.
        if hapticsOn {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            // Warm the CoreHaptics engine now so completion lands without latency.
            BurnHaptics.shared.prepare()
        }

        // Drive progress on a timer so we get a smooth, predictable fill.
        let tickInterval = 1.0 / 60.0
        let step = tickInterval / duration
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { t in
            progress = min(1.0, progress + step)
            if progress >= 1.0 {
                t.invalidate()
                complete()
            }
        }
    }

    private func cancelHold() {
        guard isPressing else { return }
        isPressing = false
        timer?.invalidate()
        timer = nil

        // Gently retreat the fill if released early.
        withAnimation(.easeOut(duration: 0.35)) {
            progress = 0
        }
    }

    private func complete() {
        isPressing = false
        timer = nil

        // Confirmation haptic — only fires on a completed hold, and only when
        // the user has haptics enabled. Upgrades to the soft CoreHaptics swell
        // when "soothing pattern" is on and the device supports it.
        if hapticsOn {
            BurnHaptics.shared.playCompletion(rich: richHapticsOn)
        }

        onComplete()

        // Reset visually after the burn animation finishes.
        DispatchQueue.main.asyncAfter(deadline: .now() + Theme.burnAnimDuration) {
            withAnimation(.easeOut(duration: 0.4)) {
                progress = 0
            }
        }
    }
}

// MARK: - Gesture helper

private extension View {
    /// Attaches a press-down + release/cancel gesture using a zero-distance DragGesture.
    func gestureSimultaneously(start: @escaping () -> Void,
                               cancel: @escaping () -> Void) -> some View {
        self.simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in start() }
                .onEnded   { _ in cancel() }
        )
    }
}
