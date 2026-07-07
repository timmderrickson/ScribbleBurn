//
//  BurnEffects.swift
//  ScribbleBurn
//
//  Lightweight, local-only SwiftUI Canvas visuals for the three burn modes:
//    Ember    — sparks + warm radial glow
//    Dissolve — soft fog puffs
//    Wind     — drifting paper/ash flecks
//
//  Also exposes PaperGrain, a static noise overlay that adds a subtle
//  tactile texture to the warm-paper card.
//
//  Everything runs through TimelineView(.animation(paused:)) so it costs
//  nothing while idle. No persistence, no networking, no external deps.
//

import SwiftUI

// MARK: - Paper grain

/// Subtle deterministic noise — gives the warm-paper surface a tactile feel.
/// Drawn once per layout (size change); seeded so the pattern doesn't shimmer.
struct PaperGrain: View {
    var dotCount: Int = 520
    var seed: UInt64 = 0xC0FFEE
    var maxOpacity: Double = 0.06

    var body: some View {
        Canvas { ctx, size in
            var rng = SeededRNG(seed: seed)
            for _ in 0..<dotCount {
                let x = Double.random(in: 0..<size.width,  using: &rng)
                let y = Double.random(in: 0..<size.height, using: &rng)
                let r = Double.random(in: 0.35...0.95,     using: &rng)
                let a = Double.random(in: 0.015...maxOpacity, using: &rng)
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(Theme.ink.opacity(a)))
            }
        }
        .allowsHitTesting(false)
        .blendMode(.multiply)
    }
}

// MARK: - Burn effect overlay

/// Renders the active burn mode's particles + ambient effects.
/// Set `burnID` to a fresh `UUID` from the parent whenever a burn completes —
/// the change triggers a self-contained animation that lasts ~2.5s, then idles.
struct BurnEffectOverlay: View {
    let mode: BurnMode
    let burnID: UUID?

    @State private var startTime: Date? = nil
    @State private var particles: [BurnParticle] = []
    @State private var emberGlow: Double = 0

    private let totalLifetime: Double = 2.6

    var body: some View {
        ZStack {
            // Soft warm radial wash for Ember — replaces the old hard linear flash.
            RadialGradient(
                colors: [Theme.emberSoft.opacity(0.55),
                         Theme.ember.opacity(0.18),
                         Color.clear],
                center: UnitPoint(x: 0.5, y: 0.55),
                startRadius: 30,
                endRadius: 460
            )
            .ignoresSafeArea()
            .opacity(mode == .ember ? emberGlow : 0)
            .blendMode(.plusLighter)
            .allowsHitTesting(false)

            // Particle layer — TimelineView is paused when no burn is in flight.
            TimelineView(.animation(minimumInterval: 1.0 / 60.0,
                                    paused: startTime == nil)) { context in
                Canvas { ctx, size in
                    guard let start = startTime else { return }
                    let elapsed = context.date.timeIntervalSince(start)

                    for p in particles {
                        let local = elapsed - p.delay
                        guard local >= 0, local <= p.duration else { continue }
                        let t = local / p.duration
                        let curlX = sin(t * .pi) * p.curl
                        let x = p.nx0 * size.width + p.dx * t + curlX
                        let y = p.ny0 * size.height + p.dy * t
                        let alpha = sin(.pi * t) * p.maxAlpha
                        let radius = p.size * (1 + p.growth * t)

                        switch mode {
                        case .ember:
                            // Soft glow halo
                            let halo = CGRect(x: x - radius * 2.6, y: y - radius * 2.6,
                                              width: radius * 5.2, height: radius * 5.2)
                            ctx.fill(Path(ellipseIn: halo),
                                     with: .color(Theme.emberSoft.opacity(alpha * 0.45)))
                            // Bright ember core
                            let core = CGRect(x: x - radius, y: y - radius,
                                              width: radius * 2, height: radius * 2)
                            ctx.fill(Path(ellipseIn: core),
                                     with: .color(Theme.ember.opacity(alpha)))

                        case .dissolve:
                            // Blurred paper-tone fog puff.
                            var puffCtx = ctx
                            puffCtx.addFilter(.blur(radius: 14))
                            let puff = CGRect(x: x - radius, y: y - radius,
                                              width: radius * 2, height: radius * 2)
                            puffCtx.fill(Path(ellipseIn: puff),
                                         with: .color(Theme.surface.opacity(alpha * 0.6)))

                        case .wind:
                            // Tiny rotated paper/ash fleck.
                            var fleckCtx = ctx
                            fleckCtx.translateBy(x: x, y: y)
                            fleckCtx.rotate(by: .degrees(p.rotation + p.rotationSpeed * t))
                            let rect = CGRect(x: -radius, y: -radius * 0.4,
                                              width: radius * 2, height: radius * 0.8)
                            fleckCtx.fill(Path(rect),
                                          with: .color(Theme.muted.opacity(alpha * 0.7)))
                        }
                    }
                }
            }
            .allowsHitTesting(false)
        }
        // Mutating state in .onChange is safe — it runs after the view update.
        .onChange(of: burnID) { _, newID in
            guard newID != nil else { return }
            trigger()
        }
    }

    // MARK: - Trigger

    private func trigger() {
        switch mode {
        case .ember:    particles = (0..<28).map { _ in BurnParticle.ember() }
        case .dissolve: particles = (0..<14).map { _ in BurnParticle.fog()   }
        case .wind:     particles = (0..<22).map { _ in BurnParticle.fleck() }
        }
        startTime = Date()

        if mode == .ember {
            emberGlow = 0
            withAnimation(.easeOut(duration: 0.4)) { emberGlow = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                withAnimation(.easeInOut(duration: 1.0)) { emberGlow = 0 }
            }
        }

        // Once the longest particle lifetime has passed, pause the TimelineView.
        DispatchQueue.main.asyncAfter(deadline: .now() + totalLifetime) {
            startTime = nil
        }
    }
}

// MARK: - Particle model

private struct BurnParticle {
    let nx0: Double           // normalized x [0,1] of overlay
    let ny0: Double           // normalized y [0,1] of overlay
    let dx: Double            // horizontal drift over lifetime (points)
    let dy: Double            // vertical drift over lifetime (points)
    let size: Double          // base radius (points)
    let maxAlpha: Double      // peak opacity
    let delay: Double         // seconds before this particle starts
    let duration: Double      // seconds of life
    let curl: Double          // sinusoidal sideways wiggle amplitude
    let growth: Double        // radius multiplier across lifetime
    let rotation: Double      // initial rotation (degrees)
    let rotationSpeed: Double // degrees over lifetime

    static func ember() -> BurnParticle {
        .init(
            nx0: .random(in: 0.30...0.70),
            ny0: .random(in: 0.55...0.72),
            dx:  .random(in: -30...30),
            dy:  .random(in: -280 ... -120),  // rise upward
            size: .random(in: 1.2...2.8),
            maxAlpha: .random(in: 0.7...1.0),
            delay:    .random(in: 0...0.55),
            duration: .random(in: 1.1...1.9),
            curl:     .random(in: -22...22),
            growth:   .random(in: -0.3...0.4),
            rotation: 0, rotationSpeed: 0
        )
    }

    static func fog() -> BurnParticle {
        .init(
            nx0: .random(in: 0.22...0.78),
            ny0: .random(in: 0.45...0.68),
            dx:  .random(in: -40...40),
            dy:  .random(in: -60...30),
            size: .random(in: 26...64),
            maxAlpha: .random(in: 0.35...0.65),
            delay:    .random(in: 0...0.7),
            duration: .random(in: 1.6...2.3),
            curl:     .random(in: -12...12),
            growth:   .random(in: 0.3...0.8),
            rotation: 0, rotationSpeed: 0
        )
    }

    static func fleck() -> BurnParticle {
        .init(
            nx0: .random(in: 0.28...0.65),
            ny0: .random(in: 0.45...0.68),
            dx:  .random(in: 90...230),     // drift right
            dy:  .random(in: -200 ... -50), // and upward
            size: .random(in: 2.6...5.4),
            maxAlpha: .random(in: 0.45...0.78),
            delay:    .random(in: 0...0.6),
            duration: .random(in: 1.2...1.9),
            curl:     .random(in: -28...28),
            growth: 0,
            rotation:      .random(in: 0...360),
            rotationSpeed: .random(in: -180...180)
        )
    }
}

// MARK: - Seeded RNG (deterministic paper grain pattern)

private struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
