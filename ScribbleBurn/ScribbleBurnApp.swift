//
//  ScribbleBurnApp.swift
//  ScribbleBurn
//
//  App entry point. Local-only — no persistence of writings, no networking.
//  A single UserDefaults flag remembers whether onboarding has been shown.
//

import SwiftUI

@main
struct ScribbleBurnApp: App {
    @AppStorage("scribbleburn.hasOnboarded") private var hasOnboarded: Bool = false
    @AppStorage("scribbleburn.appearance")   private var appearance: AppAppearance = .system

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasOnboarded {
                    ContentView()
                        .transition(.opacity)
                } else {
                    OnboardingView()
                        .transition(.opacity)
                }
            }
            // System / Light / Night — Night is the warm low-light palette.
            .preferredColorScheme(appearance.colorScheme)
            .animation(.easeInOut(duration: 0.9), value: hasOnboarded)
        }
    }
}
