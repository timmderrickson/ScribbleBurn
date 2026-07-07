//
//  Prompts.swift
//  ScribbleBurn
//
//  A local list of gentle "guided release" prompts shown above the writing
//  surface. One is offered per session; the user can request a new one or
//  ignore it entirely and write anything. Nothing here is stored, fetched,
//  or logged. Tone is calm and human — an invitation, never an instruction.
//

import Foundation

enum Prompts {
    static let all: [String] = [
        "Write the thing you can't say out loud.",
        "What are you rehearsing over and over?",
        "What are you carrying today?",
        "What would you release if no one would judge you?",
        "What thought keeps asking for your attention?",
        "What would feel lighter if it left with the ash?",
        "What are you holding more tightly than you need to?",
        "What have you not let yourself feel yet?",
        "What keeps returning when the room goes quiet?",
        "What would you set down, just for tonight?",
        "What truth have you been softening for everyone else?",
        "What are you tired of carrying alone?"
    ]

    /// Returns a random prompt, avoiding repetition of the previous one if provided.
    static func random(excluding previous: String? = nil) -> String {
        let pool = all.filter { $0 != previous }
        return pool.randomElement() ?? all[0]
    }
}
