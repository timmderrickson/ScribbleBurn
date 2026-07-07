//
//  Theme.swift
//  ScribbleBurn
//
//  Centralized colors, spacing, and typography. Warm, minimal, Apple-like.
//

import SwiftUI
import UIKit

enum Theme {
    // MARK: - Colors
    // Warm paper by day; warm amber/brown by night. Every color adapts to the
    // active interface style so the whole app shifts to a soothing, low-light
    // palette in Night mode — no harsh whites, no blue accents. Tweak freely.
    static let background = adaptive(light: (0.98, 0.96, 0.92),  // warm off-white
                                     dark:  (0.09, 0.08, 0.07))  // deep warm brown-black
    static let surface    = adaptive(light: (1.00, 0.99, 0.96),  // light paper card
                                     dark:  (0.16, 0.13, 0.11))  // dark warm paper
    static let ink        = adaptive(light: (0.16, 0.13, 0.12),  // soft near-black
                                     dark:  (0.91, 0.85, 0.75))  // warm parchment (never white)
    static let muted      = adaptive(light: (0.45, 0.40, 0.36),  // muted ink for hints
                                     dark:  (0.62, 0.56, 0.49))  // dim warm gray
    static let ember      = adaptive(light: (0.88, 0.36, 0.18),  // warm burn accent
                                     dark:  (0.93, 0.47, 0.25))  // slightly brighter at night
    static let emberSoft  = adaptive(light: (0.96, 0.66, 0.36),  // softer flame tone
                                     dark:  (0.88, 0.58, 0.32))

    /// Resting fill for the primary "burn" control. Stays a warm dark in BOTH
    /// modes (it can't follow `ink`, which inverts to parchment at night and
    /// would make a glaring bright capsule on the dark screen).
    static let burnRest = adaptive(light: (0.16, 0.13, 0.12),
                                   dark:  (0.24, 0.18, 0.15))

    /// Label color that reads on a dark capsule in either mode — a warm
    /// near-white, never adapting away.
    static let onBurn = Color(red: 0.97, green: 0.94, blue: 0.88)

    /// Builds a color that resolves per interface style (light vs. dark).
    private static func adaptive(
        light: (CGFloat, CGFloat, CGFloat),
        dark:  (CGFloat, CGFloat, CGFloat)
    ) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }

    // MARK: - Spacing
    static let spacingXS: CGFloat = 6
    static let spacingS:  CGFloat = 12
    static let spacingM:  CGFloat = 20
    static let spacingL:  CGFloat = 28
    static let spacingXL: CGFloat = 40

    // MARK: - Radii
    static let cornerSmall:  CGFloat = 12
    static let cornerMedium: CGFloat = 20
    static let cornerLarge:  CGFloat = 28

    // MARK: - Typography
    static let titleFont       = Font.system(.title2, design: .serif).weight(.regular)
    static let subtitleFont    = Font.system(.footnote, design: .serif).italic()
    static let bodyFont        = Font.system(.body,   design: .serif)
    static let buttonFont      = Font.system(.headline, design: .rounded).weight(.semibold)
    static let affirmationFont = Font.system(.title2, design: .serif).italic()

    // MARK: - Durations
    static let burnHoldDuration: Double = 2.2  // seconds the user must press-and-hold
    static let burnAnimDuration: Double = 1.1  // length of the burn/dissolve animation
}

// MARK: - Appearance

/// User-selectable color appearance. Persisted as a raw string via @AppStorage.
/// Night is a deliberate, warm low-light mode for late-night use.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, night

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .night:  return "Night"
        }
    }

    /// The SwiftUI color scheme to force, or nil to follow the system setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .night:  return .dark
        }
    }
}

// MARK: - Burn modes

/// Three different feels for releasing a rumination.
enum BurnMode: String, CaseIterable, Identifiable {
    case ember, dissolve, wind

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ember:    return "Ember"
        case .dissolve: return "Dissolve"
        case .wind:     return "Wind"
        }
    }
}
