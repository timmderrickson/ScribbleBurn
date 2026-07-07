//
//  Affirmations.swift
//  ScribbleBurn
//
//  A local list of contemplative lines shown after a burn. Nothing here is
//  stored, fetched, or logged. Tone is grounded, poetic, and quiet —
//  no inspiration quotes, no toxic positivity, no therapy clichés.
//

import Foundation

enum Affirmations {

    // Grouped by theme for readability; flattened into `all` at use-time.
    private static let release: [String] = [
        "You are allowed to let this go.",
        "What you released is no longer yours to carry.",
        "Nothing here needs to come with you.",
        "You are allowed to take your hands off it.",
        "Release is a kind of courage."
    ]

    private static let impermanence: [String] = [
        "This thought passed through you. It is not you.",
        "Every moment thinks it will last. None do.",
        "What stayed for a while did not stay forever.",
        "Even this will soften with time.",
        "Few things keep the shape they begin with."
    ]

    private static let selfCompassion: [String] = [
        "You were doing your best with what you knew.",
        "Be kind to the version of you that struggled.",
        "Tenderness toward yourself is not weakness.",
        "You are softer than what you held.",
        "You are not the harshness of your own voice."
    ]

    private static let intrusiveDistance: [String] = [
        "A thought is a visitor, not a verdict.",
        "You can notice a thought without believing it.",
        "The mind speaks. You do not have to answer.",
        "You are the room. The thought was the weather.",
        "Whatever surfaced was just passing through."
    ]

    private static let rest: [String] = [
        "Resting is also doing.",
        "There is nothing to solve right now.",
        "You are allowed a quieter moment.",
        "The day will keep without you for a while.",
        "Breathe slowly. You have time."
    ]

    private static let quietResilience: [String] = [
        "You have arrived here, again.",
        "Soft is not the same as small.",
        "Slow is a kind of strength.",
        "You did the brave thing by noticing.",
        "You can begin again, gently.",
        "What weighed on you is lighter now.",
        "This moment is enough."
    ]

    static let all: [String] =
        release + impermanence + selfCompassion + intrusiveDistance + rest + quietResilience

    /// Returns a random affirmation, avoiding repetition of the previous one if provided.
    static func random(excluding previous: String? = nil) -> String {
        let pool = all.filter { $0 != previous }
        return pool.randomElement() ?? all[0]
    }
}
