//
//  OnboardingView.swift
//  ScribbleBurn
//
//  A two-screen first-run intro. The feeling target is "entering a quiet room"
//  — large serif type, generous whitespace, slow easing curves, no carousel.
//

import SwiftUI

struct OnboardingView: View {
    @AppStorage("scribbleburn.hasOnboarded") private var hasOnboarded: Bool = false
    @State private var page: Int = 0

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if page == 0 {
                screenOne.transition(.opacity)
            } else {
                screenTwo.transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.9), value: page)
    }

    // MARK: - Screens

    private var screenOne: some View {
        VStack(spacing: Theme.spacingL) {
            Spacer()

            Text("Some thoughts\ndo not need permanence.")
                .font(.system(.title, design: .serif).weight(.regular))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(8)
                .padding(.horizontal, Theme.spacingL)

            Text("ScribbleBurn is private by default.")
                .font(Theme.subtitleFont)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)

            Spacer()

            calmButton("Continue") {
                withAnimation(.easeInOut(duration: 0.9)) { page = 1 }
            }
            .padding(.bottom, Theme.spacingXL)
        }
    }

    private var screenTwo: some View {
        VStack(spacing: Theme.spacingL) {
            Spacer()

            ReleasePreview()
                .frame(width: 260, height: 170)

            VStack(spacing: Theme.spacingXS) {
                Text("Write freely.")
                    .font(.system(.title2, design: .serif).weight(.regular))
                    .foregroundStyle(Theme.ink)
                Text("Release intentionally.")
                    .font(.system(.title2, design: .serif).weight(.regular))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.top, Theme.spacingM)

            Spacer()

            calmButton("Begin") {
                withAnimation(.easeInOut(duration: 1.0)) { hasOnboarded = true }
            }
            .padding(.bottom, Theme.spacingXL)
        }
    }

    // MARK: - Pieces

    private func calmButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.buttonFont)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, Theme.spacingXL)
                .padding(.vertical, Theme.spacingS)
                .background(
                    Capsule().stroke(Theme.ink.opacity(0.25), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

// MARK: - Release preview animation

/// A small looping vignette: ink stroke is drawn, briefly warmed by an ember
/// glow, then fades away. Local-only, no haptics. Driven by SwiftUI animation
/// state — state mutations only happen in `.onAppear` and `asyncAfter`, never
/// during view update.
private struct ReleasePreview: View {
    @State private var drawProgress: Double = 0
    @State private var inkOpacity:   Double = 1
    @State private var emberOpacity: Double = 0
    @State private var isActive: Bool = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.cornerLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.ink.opacity(0.06), radius: 12, x: 0, y: 4)

            ScribbleShape()
                .trim(from: 0, to: drawProgress)
                .stroke(Theme.ink.opacity(0.82),
                        style: StrokeStyle(lineWidth: 2.4,
                                           lineCap: .round,
                                           lineJoin: .round))
                .padding(Theme.spacingL)
                .opacity(inkOpacity)

            RadialGradient(
                colors: [Theme.emberSoft.opacity(0.45),
                         Theme.ember.opacity(0.12),
                         Color.clear],
                center: .center,
                startRadius: 10,
                endRadius: 130
            )
            .opacity(emberOpacity)
            .blendMode(.plusLighter)
            .allowsHitTesting(false)
        }
        .onAppear {
            isActive = true
            runCycle()
        }
        .onDisappear {
            isActive = false
        }
    }

    private func runCycle() {
        guard isActive else { return }

        drawProgress = 0
        inkOpacity   = 1
        emberOpacity = 0

        // Draw the scribble slowly.
        withAnimation(.easeInOut(duration: 1.8)) { drawProgress = 1 }

        // Warm ember glow blooms.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            guard isActive else { return }
            withAnimation(.easeInOut(duration: 0.6)) { emberOpacity = 1 }
        }

        // Ink fades, glow fades.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            guard isActive else { return }
            withAnimation(.easeInOut(duration: 1.4)) {
                inkOpacity = 0
                emberOpacity = 0
            }
        }

        // Loop after the full beat.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            runCycle()
        }
    }
}

private struct ScribbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.10, y: h * 0.55))
        p.addCurve(
            to: CGPoint(x: w * 0.42, y: h * 0.32),
            control1: CGPoint(x: w * 0.20, y: h * 0.22),
            control2: CGPoint(x: w * 0.30, y: h * 0.28)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.62, y: h * 0.72),
            control1: CGPoint(x: w * 0.52, y: h * 0.38),
            control2: CGPoint(x: w * 0.58, y: h * 0.86)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.45),
            control1: CGPoint(x: w * 0.72, y: h * 0.62),
            control2: CGPoint(x: w * 0.82, y: h * 0.32)
        )
        return p
    }
}
