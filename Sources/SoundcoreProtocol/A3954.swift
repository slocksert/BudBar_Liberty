// SPDX-License-Identifier: GPL-3.0-or-later
//
// Message layout for the Soundcore Liberty 4 Pro (A3954).
// Field offsets and the slider mapping follow OpenSCQ30 (https://github.com/Oppzippy/OpenSCQ30),
// see lib/src/devices/soundcore/a3954. See NOTICE.md.

import Foundation

/// The four "sound modes" bytes: ambient mode, slider, airplane mode setting, wind noise.
/// The same bytes are used when reading state and when setting it.
public struct A3954SoundModes: Equatable, Sendable {
    /// 0 noise cancelling, 1 transparency, 2 normal, 3 airplane mode.
    public var ambientByte: UInt8
    /// One slider covers every mode: 1...5 is noise cancelling (1 strongest), 6 is normal,
    /// 7...11 is transparency (11 strongest).
    public var slider: UInt8
    /// Airplane mode's update setting (manual or automatic). Kept as is and sent back unchanged.
    public var airplaneModeByte: UInt8
    public var windNoiseSuppression: Bool
    public var windNoiseDetected: Bool

    public static let byteCount = 4
    static let airplaneAmbientByte: UInt8 = 3
    public static let normalSlider: UInt8 = 6

    public init(
        ambientByte: UInt8 = AmbientSoundMode.normal.rawValue,
        slider: UInt8 = normalSlider,
        airplaneModeByte: UInt8 = 0,
        windNoiseSuppression: Bool = false,
        windNoiseDetected: Bool = false
    ) {
        self.ambientByte = ambientByte
        self.slider = slider
        self.airplaneModeByte = airplaneModeByte
        self.windNoiseSuppression = windNoiseSuppression
        self.windNoiseDetected = windNoiseDetected
    }

    /// Returns nil if the bytes are too short or the ambient mode byte is out of range,
    /// which usually means the packet layout is not the one we expect.
    public init?(bytes: [UInt8]) {
        guard bytes.count >= Self.byteCount, bytes[0] <= Self.airplaneAmbientByte else { return nil }
        self.init(
            ambientByte: bytes[0],
            slider: bytes[1],
            airplaneModeByte: bytes[2],
            windNoiseSuppression: bytes[3] & 1 != 0,
            windNoiseDetected: bytes[3] & 2 != 0
        )
    }

    public var bytes: [UInt8] {
        [
            ambientByte,
            slider,
            airplaneModeByte,
            (windNoiseSuppression ? 1 : 0) | (windNoiseDetected ? 2 : 0),
        ]
    }

    public var ambient: AmbientSoundMode? {
        AmbientSoundMode(rawValue: ambientByte)
    }

    public var isAirplaneMode: Bool {
        ambientByte == Self.airplaneAmbientByte
    }

    /// Moves the slider to the start of the new mode's range, as OpenSCQ30 does.
    public mutating func setAmbient(_ mode: AmbientSoundMode) {
        guard mode.rawValue != ambientByte else { return }
        ambientByte = mode.rawValue
        switch mode {
        case .noiseCanceling: slider = 5
        case .normal: slider = Self.normalSlider
        case .transparency: slider = 7
        }
    }

    /// 1 (weak) to 5 (strong), or nil when the slider isn't in the noise cancelling range.
    public var noiseCancelingStrength: Int? {
        (1...5).contains(slider) ? Int(Self.normalSlider - slider) : nil
    }

    /// 1 (weak) to 5 (strong), or nil when the slider isn't in the transparency range.
    public var transparencyStrength: Int? {
        (7...11).contains(slider) ? Int(slider - Self.normalSlider) : nil
    }

    /// Ignored unless noise cancelling is the active mode.
    public mutating func setNoiseCancelingStrength(_ level: Int) {
        guard ambient == .noiseCanceling else { return }
        slider = Self.normalSlider - UInt8(min(max(level, 1), 5))
    }

    /// Ignored unless transparency is the active mode.
    public mutating func setTransparencyStrength(_ level: Int) {
        guard ambient == .transparency else { return }
        slider = Self.normalSlider + UInt8(min(max(level, 1), 5))
    }
}

public enum A3954 {
    /// Offsets into the body of a state update packet (command 0x01 0x01).
    /// Derived by adding up the field sizes of OpenSCQ30's A3954StateUpdatePacket:
    /// tws 2, battery 4, firmware 10, serial 16, case firmware 5, case battery 1, case serial 6,
    /// equalizer 22, unknown 1, hear id 48, unknown 1, buttons 8, ambient sound mode cycle 1,
    /// then the sound modes.
    public enum Layout {
        public static let hostDevice = 0
        public static let twsConnected = 1
        public static let leftLevel = 2
        public static let rightLevel = 3
        public static let leftCharging = 4
        public static let rightCharging = 5
        public static let caseLevel = 37
        public static let soundModes = 125
        public static let minimumStateLength = soundModes + A3954SoundModes.byteCount
        /// Length of the state update body a real Liberty 4 Pro sends.
        public static let fullStateLength = 165
    }

    /// Earbud levels are already a percentage, 0...100.
    static func earbudBattery(level: UInt8, charging: UInt8) -> Battery? {
        guard level <= 100 else { return nil }
        return Battery(percent: Int(level), isCharging: charging == 1)
    }

    /// The case reports 0...9, shown as 10...100 percent.
    static func caseBattery(level: UInt8) -> Battery? {
        guard level <= 9 else { return nil }
        return Battery(percent: (Int(level) + 1) * 10)
    }

    public static func parseStateUpdate(body: [UInt8]) -> StateUpdate? {
        guard body.count >= Layout.minimumStateLength,
              let modes = A3954SoundModes(
                  bytes: Array(body[Layout.soundModes..<(Layout.soundModes + A3954SoundModes.byteCount)])
              )
        else { return nil }

        return StateUpdate(
            hostIsLeft: body[Layout.hostDevice] == 0,
            twsConnected: body[Layout.twsConnected] != 0,
            left: earbudBattery(level: body[Layout.leftLevel], charging: body[Layout.leftCharging]),
            right: earbudBattery(level: body[Layout.rightLevel], charging: body[Layout.rightCharging]),
            caseBattery: caseBattery(level: body[Layout.caseLevel]),
            soundModes: .a3954(modes)
        )
    }

    /// Builds a state update body. Used by demo mode and by the tests; the fields Budbar doesn't read
    /// are left zeroed.
    public static func buildStateBody(_ state: StateUpdate) -> [UInt8] {
        var body = [UInt8](repeating: 0, count: Layout.fullStateLength)
        body[Layout.hostDevice] = state.hostIsLeft ? 0 : 1
        body[Layout.twsConnected] = state.twsConnected ? 1 : 0
        body[Layout.leftLevel] = state.left.map { UInt8(max(0, min(100, $0.percent))) } ?? 255
        body[Layout.rightLevel] = state.right.map { UInt8(max(0, min(100, $0.percent))) } ?? 255
        body[Layout.leftCharging] = (state.left?.isCharging ?? false) ? 1 : 0
        body[Layout.rightCharging] = (state.right?.isCharging ?? false) ? 1 : 0
        body[Layout.caseLevel] = state.caseBattery.map { UInt8(max(0, min(9, $0.percent / 10 - 1))) } ?? 255
        for (offset, byte) in state.soundModes.bytes.enumerated() {
            body[Layout.soundModes + offset] = byte
        }
        return body
    }
}
