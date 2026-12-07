// SPDX-License-Identifier: GPL-3.0-or-later
//
// What the supported models have in common, and how to tell them apart.
// Model numbers and service UUIDs follow OpenSCQ30 (https://github.com/Oppzippy/OpenSCQ30). See NOTICE.md.

import Foundation

/// The message layout family a pair of earbuds speaks. Framing and command codes are shared;
/// the state packet layout and the sound modes bytes differ.
public enum EarbudsModel: String, CaseIterable, Sendable {
    /// Soundcore P31i (D1202) and R60i NC (D1202C).
    case d1202
    /// Soundcore Liberty 4 Pro (A3954).
    case a3954

    /// The vendor RFCOMM service UUID ends in the model number, for example
    /// 0cf12d31-fac3-4553-bd80-d6832e7b3954 for the A3954.
    public init?(serviceUUID uuid: [UInt8]) {
        guard uuid.count == 16 else { return nil }
        switch (UInt16(uuid[14]) << 8) | UInt16(uuid[15]) {
        case 0x3954: self = .a3954
        case 0x1202, 0x202C: self = .d1202
        default: return nil
        }
    }

    /// Fallback for when the service lookup doesn't reveal the model.
    public init?(deviceName name: String) {
        if name.range(of: "liberty\\s*4\\s*pro", options: [.regularExpression, .caseInsensitive]) != nil {
            self = .a3954
        } else if name.range(of: "r60i|p31i", options: [.regularExpression, .caseInsensitive]) != nil {
            self = .d1202
        } else {
            return nil
        }
    }

    public func parseStateUpdate(body: [UInt8]) -> StateUpdate? {
        switch self {
        case .d1202: return D1202.parseStateUpdate(body: body)
        case .a3954: return A3954.parseStateUpdate(body: body)
        }
    }

    public func parseSoundModes(body: [UInt8]) -> DeviceSoundModes? {
        switch self {
        case .d1202: return SoundModes(bytes: body).map(DeviceSoundModes.d1202)
        case .a3954: return A3954SoundModes(bytes: body).map(DeviceSoundModes.a3954)
        }
    }

    public func buildStateBody(_ state: StateUpdate) -> [UInt8] {
        switch self {
        case .d1202: return D1202.buildStateBody(state)
        case .a3954: return A3954.buildStateBody(state)
        }
    }
}

public enum DeviceSoundModes: Equatable, Sendable {
    case d1202(SoundModes)
    case a3954(A3954SoundModes)

    /// nil when the earbuds are in a mode the three tiles don't cover (the Liberty 4 Pro's airplane mode).
    public var ambient: AmbientSoundMode? {
        switch self {
        case .d1202(let modes): return modes.ambient
        case .a3954(let modes): return modes.ambient
        }
    }

    public mutating func setAmbient(_ mode: AmbientSoundMode) {
        switch self {
        case .d1202(var modes):
            modes.ambient = mode
            self = .d1202(modes)
        case .a3954(var modes):
            modes.setAmbient(mode)
            self = .a3954(modes)
        }
    }

    public var bytes: [UInt8] {
        switch self {
        case .d1202(let modes): return modes.bytes
        case .a3954(let modes): return modes.bytes
        }
    }
}

public struct Battery: Equatable, Sendable {
    public var percent: Int
    public var isCharging: Bool

    public init(percent: Int, isCharging: Bool = false) {
        self.percent = percent
        self.isCharging = isCharging
    }
}

public struct StateUpdate: Equatable, Sendable {
    public var hostIsLeft: Bool
    public var twsConnected: Bool
    /// nil when that earbud is not present (reported as 255).
    public var left: Battery?
    public var right: Battery?
    public var caseBattery: Battery?
    public var soundModes: DeviceSoundModes

    public init(
        hostIsLeft: Bool = true,
        twsConnected: Bool = true,
        left: Battery? = nil,
        right: Battery? = nil,
        caseBattery: Battery? = nil,
        soundModes: DeviceSoundModes = .d1202(SoundModes())
    ) {
        self.hostIsLeft = hostIsLeft
        self.twsConnected = twsConnected
        self.left = left
        self.right = right
        self.caseBattery = caseBattery
        self.soundModes = soundModes
    }
}

/// Command codes shared by every supported model.
public enum SoundcorePackets {
    public static let requestStateCommand = Command(0x01, 0x01)
    public static let stateUpdateCommand = Command(0x01, 0x01)
    public static let setSoundModesCommand = Command(0x06, 0x81)
    public static let soundModesUpdateCommand = Command(0x06, 0x01)

    public static var requestState: Packet {
        Packet(command: requestStateCommand)
    }

    public static func setSoundModes(_ modes: DeviceSoundModes) -> Packet {
        Packet(command: setSoundModesCommand, body: modes.bytes)
    }
}
