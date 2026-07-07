//
//  Reflections.swift
//  ScribbleBurn
//
//  Curated, anonymous-style reflections shown after a burn — a local stand-in
//  for the future community feature, with NO networking. The feeling target is
//  "you are not alone," never "keep scrolling": exactly one is shown per burn,
//  no browsing, no likes, no feed.
//
//  Tone: human, tender, honest, short, emotionally resonant. Not dark, not
//  melodramatic, not trauma-porn, not engagement bait. A few are quietly
//  hopeful so the set never tips into heaviness.
//
//  Stored as raw lines (no "Someone else released:" prefix) — the UI supplies
//  that framing so typography stays in our control. Nothing here is fetched,
//  stored, or logged.
//

import Foundation

/// One after-burn message — either a contemplative affirmation or an
/// anonymous-style reflection from "someone else."
enum ReleaseMessage: Equatable {
    case affirmation(String)
    case secret(String)

    var affirmationText: String? {
        if case .affirmation(let t) = self { return t }
        return nil
    }

    var secretText: String? {
        if case .secret(let t) = self { return t }
        return nil
    }
}

enum Reflections {
    /// Raw anonymous-style reflections. The "Someone else released…" framing is
    /// applied by the view, not stored here.
    static let all: [String] = [
        "I got the promotion and still feel like a fraud.",
        "I still rehearse conversations from years ago.",
        "I'm tired of being the strong one.",
        "I miss a version of myself I never became.",
        "I pretend I'm fine more often than I'd like to admit.",
        "I love them, and I still needed space I couldn't ask for.",
        "Some days I'm just performing okayness.",
        "I haven't told anyone how heavy this year felt.",
        "I forgave them in my head but never out loud.",
        "I'm scared I peaked before I really started.",
        "I'm learning to like the quiet I used to fear.",
        "I'm doing better than I was, and that still counts.",
        "I keep waiting to feel like a grown-up.",
        "I'm proud of something no one knows about."
    ]

    /// Returns a random reflection, avoiding repetition of the previous one.
    static func random(excluding previous: String? = nil) -> String {
        let pool = all.filter { $0 != previous }
        return pool.randomElement() ?? all[0]
    }
}

/// Chooses what to show after a burn: a reflection a little more often than an
/// affirmation, so the "you are not alone" payoff leads — but never repeats the
/// immediately previous message.
enum ReleaseMessages {
    static func next(excluding previous: ReleaseMessage?) -> ReleaseMessage {
        let preferSecret = Double.random(in: 0..<1) < 0.6
        if preferSecret {
            return .secret(Reflections.random(excluding: previous?.secretText))
        } else {
            return .affirmation(Affirmations.random(excluding: previous?.affirmationText))
        }
    }
}
