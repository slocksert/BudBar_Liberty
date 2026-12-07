// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import SoundcoreProtocol

/// Options that belong to whichever mode is active.
struct ModeDetail: View {
    let modes: DeviceSoundModes

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch modes {
            case .d1202(let modes):
                D1202ModeDetail(modes: modes)
            case .a3954(let modes):
                A3954ModeDetail(modes: modes)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .animation(Metrics.spring, value: modes)
    }
}

private struct D1202ModeDetail: View {
    @EnvironmentObject private var model: AppModel
    let modes: SoundModes

    var body: some View {
        switch modes.ambient {
        case .noiseCanceling:
            SegmentedRow(
                title: "Noise cancelling",
                options: NoiseCancelingMode.allCases,
                selection: modes.noiseCanceling,
                label: { $0.title },
                onSelect: { value in model.updateD1202 { $0.noiseCanceling = value } }
            )

            switch modes.noiseCanceling {
            case .manual:
                StrengthControl(
                    value: Int(modes.manualStrength),
                    tint: AmbientSoundMode.noiseCanceling.tint,
                    onSelect: { level in model.updateD1202 { $0.manualStrength = UInt8(level) } }
                )
            case .multiScene:
                SegmentedRow(
                    title: "Scene",
                    options: MultiSceneMode.allCases,
                    selection: modes.multiScene,
                    label: { $0.title },
                    onSelect: { value in model.updateD1202 { $0.multiScene = value } }
                )
            case .adaptive:
                EmptyView()
            }

            WindNoiseToggle(isOn: modes.windNoiseSuppression) { value in
                model.updateD1202 { $0.windNoiseSuppression = value }
            }

        case .transparency:
            SegmentedRow(
                title: "Transparency",
                options: TransparencyMode.allCases,
                selection: modes.transparency,
                label: { $0.title },
                onSelect: { value in model.updateD1202 { $0.transparency = value } }
            )

        case .normal:
            NormalModeNote()
        }
    }
}

private struct A3954ModeDetail: View {
    @EnvironmentObject private var model: AppModel
    let modes: A3954SoundModes

    var body: some View {
        switch modes.ambient {
        case .noiseCanceling:
            StrengthControl(
                value: modes.noiseCancelingStrength ?? 0,
                tint: AmbientSoundMode.noiseCanceling.tint,
                onSelect: { level in model.updateA3954 { $0.setNoiseCancelingStrength(level) } }
            )
            WindNoiseToggle(isOn: modes.windNoiseSuppression) { value in
                model.updateA3954 { $0.windNoiseSuppression = value }
            }

        case .transparency:
            StrengthControl(
                value: modes.transparencyStrength ?? 0,
                tint: AmbientSoundMode.transparency.tint,
                onSelect: { level in model.updateA3954 { $0.setTransparencyStrength(level) } }
            )

        case .normal:
            NormalModeNote()

        case nil:
            Text(modes.isAirplaneMode
                 ? "Airplane mode is on. Pick a mode above to leave it."
                 : "The earbuds are in a mode BudBar Liberty doesn't know.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }
}

private struct WindNoiseToggle: View {
    let isOn: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: onChange)) {
            Text("Wind noise reduction")
                .font(.system(size: 12.5))
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }
}

private struct NormalModeNote: View {
    var body: some View {
        Text("Noise cancelling and transparency are off.")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
    }
}

struct SegmentedRow<Option: Hashable & Identifiable>: View {
    let title: String
    let options: [Option]
    let selection: Option
    let label: (Option) -> String
    let onSelect: (Option) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Picker(title, selection: Binding(get: { selection }, set: { onSelect($0) })) {
                ForEach(options) { option in
                    Text(label(option)).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

/// Five bars that grow like a signal meter. Tap one to set the strength.
struct StrengthControl: View {
    let value: Int
    let tint: Color
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Strength")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(1...5, id: \.self) { level in
                    Button {
                        onSelect(level)
                    } label: {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(level <= value ? tint : Color.primary.opacity(0.12))
                            .frame(height: CGFloat(8 + level * 4))
                            .frame(maxWidth: .infinity)
                            .frame(height: 30, alignment: .bottom)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Strength \(level)")
                }
            }
            .animation(Metrics.spring, value: value)
        }
    }
}
