//
//  BurnModeSelector.swift
//  ScribbleBurn
//
//  A calm horizontal selector for the three burn modes — three soft pills
//  inside a single capsule. Shared between the main screen and Settings.
//

import SwiftUI

struct BurnModeSelector: View {
    @Binding var selection: BurnMode

    // Honour the user's haptics preference.
    @AppStorage("scribbleburn.haptics") private var hapticsOn: Bool = true

    var body: some View {
        HStack(spacing: 4) {
            ForEach(BurnMode.allCases) { mode in
                Button {
                    if hapticsOn {
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
                    withAnimation(.easeInOut(duration: 0.3)) {
                        selection = mode
                    }
                } label: {
                    Text(mode.label)
                        .font(.system(.subheadline, design: .rounded).weight(.medium))
                        .foregroundStyle(selection == mode ? Theme.ink : Theme.muted)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            Capsule()
                                .fill(selection == mode
                                      ? Theme.emberSoft.opacity(0.28)
                                      : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(mode.label) burn style")
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Theme.surface)
                .shadow(color: Theme.ink.opacity(0.06), radius: 6, x: 0, y: 2)
        )
    }
}
