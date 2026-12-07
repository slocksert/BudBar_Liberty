// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import SoundcoreProtocol

/// Pretends to be a pair of earbuds so the UI can be tried (and screenshotted) without hardware.
@MainActor
final class DemoConnector: BudsConnector {
    func pairedDevices() -> [BudsDevice] {
        [
            BudsDevice(id: "DE-MO-00-00-00-01", name: "Soundcore R60i NC (Demo)", isConnected: true),
            BudsDevice(id: "DE-MO-00-00-00-02", name: "Soundcore Liberty 4 Pro (Demo)", isConnected: true),
        ]
    }

    func connect(to device: BudsDevice, cycleBasebandOnTimeout: Bool) async throws -> BudsTransport {
        try await Task.sleep(for: .milliseconds(700))
        return DemoTransport(model: EarbudsModel(deviceName: device.name) ?? .d1202)
    }
}

@MainActor
final class DemoTransport: BudsTransport {
    var onData: (([UInt8]) -> Void)?
    var onClose: (() -> Void)?
    let model: EarbudsModel

    private var parser = PacketStreamParser(direction: .outbound)
    private var state: StateUpdate

    init(model: EarbudsModel) {
        self.model = model
        let modes: DeviceSoundModes
        switch model {
        case .d1202:
            modes = .d1202(SoundModes(ambient: .noiseCanceling, noiseCanceling: .adaptive))
        case .a3954:
            modes = .a3954(A3954SoundModes(ambientByte: AmbientSoundMode.noiseCanceling.rawValue, slider: 2))
        }
        state = StateUpdate(
            hostIsLeft: true,
            twsConnected: true,
            left: Battery(percent: 80),
            right: Battery(percent: 70),
            caseBattery: Battery(percent: 90),
            soundModes: modes
        )
    }

    func send(_ bytes: [UInt8]) throws {
        for packet in parser.append(bytes) {
            respond(to: packet)
        }
    }

    func close() {}

    private func respond(to packet: Packet) {
        switch packet.command {
        case SoundcorePackets.requestStateCommand:
            deliver(Packet(command: SoundcorePackets.stateUpdateCommand, body: model.buildStateBody(state)))
        case SoundcorePackets.setSoundModesCommand:
            if let modes = model.parseSoundModes(body: packet.body) {
                state.soundModes = modes
                deliver(Packet(command: SoundcorePackets.soundModesUpdateCommand, body: modes.bytes))
            }
        default:
            break
        }
    }

    private func deliver(_ packet: Packet) {
        let bytes = packet.encoded(direction: .inbound)
        Task {
            try? await Task.sleep(for: .milliseconds(120))
            self.onData?(bytes)
        }
    }
}
