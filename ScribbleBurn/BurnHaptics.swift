//
//  BurnHaptics.swift
//  ScribbleBurn
//
//  Completed-burn haptic feedback. When the hardware supports CoreHaptics and
//  the "soothing pattern" preference is on, it plays a soft swell-and-release
//  pattern — a breath out. Otherwise it falls back cleanly to the standard
//  UIKit success haptic. All haptics remain gated by the app's master Haptics
//  setting (the caller checks that before invoking).
//
//  Local-only, no networking. Structured so future custom haptic patterns can
//  be added as new pattern builders without touching call sites.
//

import CoreHaptics
import UIKit

final class BurnHaptics {
    static let shared = BurnHaptics()
    private init() {}

    private var engine: CHHapticEngine?

    /// Whether this device can play CoreHaptics patterns at all.
    var supportsHaptics: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    /// Lazily create + start the engine. Cheap to call repeatedly; safe to call
    /// on press-down to warm the engine so completion lands without latency.
    func prepare() {
        guard supportsHaptics else { return }
        if engine == nil {
            engine = try? CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            // Restart transparently if the system resets or stops the engine.
            engine?.resetHandler = { [weak self] in try? self?.engine?.start() }
            engine?.stoppedHandler = { _ in }
        }
        try? engine?.start()
    }

    /// Plays the completed-burn feedback.
    /// - Parameter rich: when true (and CoreHaptics is available), plays the
    ///   soft swell pattern; otherwise the standard success notification haptic.
    func playCompletion(rich: Bool) {
        guard rich, supportsHaptics else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return
        }
        prepare()
        guard let engine else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            return
        }
        do {
            let player = try engine.makePlayer(with: try Self.swellPattern())
            try player.start(atTime: 0)
        } catch {
            // Any CoreHaptics hiccup degrades gracefully to the simple haptic.
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    // MARK: - Patterns

    /// A continuous soft rumble that swells then eases off, with a gentle
    /// transient at the apex — the moment of release.
    private static func swellPattern() throws -> CHHapticPattern {
        let swell = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
            ],
            relativeTime: 0,
            duration: 1.1
        )

        let envelope = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                CHHapticParameterCurve.ControlPoint(relativeTime: 0.0, value: 0.0),
                CHHapticParameterCurve.ControlPoint(relativeTime: 0.5, value: 1.0),
                CHHapticParameterCurve.ControlPoint(relativeTime: 1.1, value: 0.0)
            ],
            relativeTime: 0
        )

        let release = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.55),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2)
            ],
            relativeTime: 0.5
        )

        return try CHHapticPattern(events: [swell, release], parameterCurves: [envelope])
    }
}
