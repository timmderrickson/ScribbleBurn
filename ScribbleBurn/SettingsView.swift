//
//  SettingsView.swift
//  ScribbleBurn
//
//  Calm, minimal settings sheet. Preferences are stored locally in
//  UserDefaults via @AppStorage. No writings are stored anywhere.
//  Placeholders (ambient sound, save-locally) are intentionally inert.
//

import SwiftUI
import CoreHaptics

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("scribbleburn.haptics")          private var hapticsOn: Bool = true
    @AppStorage("scribbleburn.richHaptics")      private var richHapticsOn: Bool = true
    @AppStorage("scribbleburn.softBurnSound")    private var softBurnSoundOn: Bool = false
    @AppStorage("scribbleburn.ambientSound")     private var ambientSoundOn: Bool = false
    @AppStorage("scribbleburn.saveLocally")      private var saveLocallyOn: Bool = false
    @AppStorage("scribbleburn.convertToText")    private var convertToTextOn: Bool = false
    @AppStorage("scribbleburn.appearance")       private var appearance: AppAppearance = .system
    @AppStorage("scribbleburn.defaultBurnMode")  private var defaultBurnMode: BurnMode = .ember

    // Whether the device can play CoreHaptics patterns (gates the rich pattern).
    private var supportsHaptics: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacingL) {
                    titleBar

                    section("Feel") {
                        VStack(alignment: .leading, spacing: Theme.spacingM) {
                            SettingRow(title: "Haptics",
                                       subtitle: "Gentle vibration during the ritual",
                                       isOn: $hapticsOn)
                            Divider().background(Theme.muted.opacity(0.15))
                            SettingRow(title: "Soothing haptic pattern",
                                       subtitle: supportsHaptics
                                           ? "A soft swell when a burn completes"
                                           : "Not available on this device",
                                       isOn: $richHapticsOn,
                                       isEnabled: hapticsOn && supportsHaptics)
                        }
                    }

                    section("Sound") {
                        VStack(alignment: .leading, spacing: Theme.spacingM) {
                            SettingRow(title: "Soft burn sound",
                                       subtitle: "Coming soon",
                                       isOn: $softBurnSoundOn,
                                       isEnabled: false)
                            Divider().background(Theme.muted.opacity(0.15))
                            SettingRow(title: "Ambient sound",
                                       subtitle: "Coming soon",
                                       isOn: $ambientSoundOn,
                                       isEnabled: false)
                        }
                    }

                    section("Appearance") {
                        VStack(alignment: .leading, spacing: Theme.spacingS) {
                            AppearanceSelector(selection: $appearance)
                            Text("Night uses a warm, low-light palette for late evenings.")
                                .font(Theme.subtitleFont)
                                .foregroundStyle(Theme.muted)
                        }
                    }

                    section("Default burn") {
                        BurnModeSelector(selection: $defaultBurnMode)
                    }

                    section("Writing") {
                        VStack(alignment: .leading, spacing: Theme.spacingM) {
                            SettingRow(title: "Convert to text",
                                       subtitle: "Read your handwriting back as letters — on device, never uploaded",
                                       isOn: $convertToTextOn)
                            Divider().background(Theme.muted.opacity(0.15))
                            SettingRow(title: "Save writings locally",
                                       subtitle: "Off — writings are temporary",
                                       isOn: $saveLocallyOn,
                                       isEnabled: false)
                        }
                    }

                    section("Privacy") {
                        VStack(alignment: .leading, spacing: Theme.spacingS) {
                            privacyLine("Nothing is uploaded.")
                            privacyLine("No accounts.")
                            privacyLine("No analytics.")
                            privacyLine("No tracking.")
                            privacyLine("Writings are temporary unless saving is manually enabled later.")
                        }
                    }

                    Spacer(minLength: Theme.spacingXL)
                }
                .padding(.horizontal, Theme.spacingL)
                .padding(.bottom, Theme.spacingL)
            }
        }
    }

    // MARK: - Pieces

    private var titleBar: some View {
        HStack {
            Text("Settings")
                .font(.system(.title2, design: .serif).weight(.regular))
                .foregroundStyle(Theme.ink)
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.muted)
                    .padding(8)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close settings")
        }
        .padding(.top, Theme.spacingM)
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.spacingS) {
            Text(title.uppercased())
                .font(.system(.caption, design: .serif).weight(.regular))
                .tracking(2)
                .foregroundStyle(Theme.muted)
                .padding(.leading, Theme.spacingS)

            content()
                .padding(Theme.spacingM)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cornerMedium,
                                     style: .continuous)
                        .fill(Theme.surface)
                        .shadow(color: Theme.ink.opacity(0.04),
                                radius: 6, x: 0, y: 2)
                )
        }
    }

    private func privacyLine(_ text: String) -> some View {
        HStack(alignment: .top, spacing: Theme.spacingS) {
            Circle()
                .fill(Theme.emberSoft.opacity(0.45))
                .frame(width: 4, height: 4)
                .padding(.top, 8)
            Text(text)
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.ink.opacity(0.85))
                .lineSpacing(3)
        }
    }
}

// MARK: - Setting row

private struct SettingRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var isEnabled: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: $isOn) {
                Text(title)
                    .font(Theme.bodyFont)
                    .foregroundStyle(isEnabled ? Theme.ink : Theme.muted)
            }
            .tint(Theme.ember)
            .disabled(!isEnabled)

            if let subtitle {
                Text(subtitle)
                    .font(Theme.subtitleFont)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 2)
            }
        }
    }
}

// MARK: - Appearance selector

/// A calm pill selector for System / Light / Night — mirrors BurnModeSelector
/// so it stays on-brand and avoids the system segmented control's blue tint.
private struct AppearanceSelector: View {
    @Binding var selection: AppAppearance

    @AppStorage("scribbleburn.haptics") private var hapticsOn: Bool = true

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppAppearance.allCases) { mode in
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
                .accessibilityLabel("\(mode.label) appearance")
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Theme.background)
                .overlay(Capsule().stroke(Theme.muted.opacity(0.12), lineWidth: 0.5))
        )
    }
}
