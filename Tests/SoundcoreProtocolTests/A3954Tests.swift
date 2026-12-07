// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import SoundcoreProtocol

final class A3954Tests: XCTestCase {
    /// A real Liberty 4 Pro state update body, taken from OpenSCQ30's a3954 tests.
    private let realStateBody: [UInt8] = [
        0, 1, 99, 100, 0, 0, 48, 51, 46, 50, 57, 48, 51, 46, 50, 57, 51, 57, 53,
        52, 68, 69, 55, 55, 53, 49, 56, 65, 57, 68, 70, 52, 48, 50, 46, 53, 56, 9,
        0xF4, 0x9D, 0x8A, 0x53, 0x2B, 0xBA, 254, 254, 120, 120, 120, 120, 120, 120,
        120, 120, 120, 120, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 0, 1,
        145, 147, 139, 141, 122, 111, 105, 100, 60, 60, 145, 147, 139, 141, 122,
        111, 105, 100, 60, 60, 0, 0, 0, 0, 1, 145, 147, 139, 130, 122, 133, 133,
        114, 60, 60, 145, 147, 139, 130, 122, 133, 133, 114, 60, 60, 0, 0, 10,
        0x66, 0x66, 0x32, 0x33, 0xFF, 0xFF, 0x44, 0x44, 0x33, 2, 6, 0, 0, 255, 1,
        255, 0, 0, 0, 0, 94, 1, 110, 1, 0, 0, 0, 1, 0, 1, 95, 0, 0, 1, 0, 0, 0, 0,
        110, 1, 0, 1, 0, 0, 255, 0, 0, 17, 17,
    ]

    func testParsesRealStateUpdate() throws {
        XCTAssertEqual(realStateBody.count, A3954.Layout.fullStateLength)
        let state = try XCTUnwrap(A3954.parseStateUpdate(body: realStateBody))
        XCTAssertEqual(state.left, Battery(percent: 99))
        XCTAssertEqual(state.right, Battery(percent: 100))
        XCTAssertEqual(state.caseBattery, Battery(percent: 100))
        XCTAssertTrue(state.twsConnected)
        XCTAssertEqual(state.soundModes.ambient, .normal)
        guard case .a3954(let modes) = state.soundModes else { return XCTFail("expected A3954 sound modes") }
        XCTAssertEqual(modes.slider, 6)
        XCTAssertFalse(modes.windNoiseSuppression)
    }

    func testD1202LayoutRejectsLiberty4ProState() {
        // This is what made Budbar fail with a Liberty 4 Pro before: byte 119 is a button setting, not a mode.
        XCTAssertNil(D1202.parseStateUpdate(body: realStateBody))
    }

    func testStateUpdateRoundTrip() {
        let state = StateUpdate(
            hostIsLeft: false,
            twsConnected: true,
            left: Battery(percent: 57, isCharging: true),
            right: Battery(percent: 63),
            caseBattery: Battery(percent: 40),
            soundModes: .a3954(A3954SoundModes(ambientByte: 1, slider: 9, windNoiseSuppression: true))
        )
        XCTAssertEqual(A3954.parseStateUpdate(body: A3954.buildStateBody(state)), state)
    }

    func testAbsentEarbudIsReportedAsNil() {
        var body = realStateBody
        body[A3954.Layout.rightLevel] = 255
        body[A3954.Layout.caseLevel] = 255
        let state = A3954.parseStateUpdate(body: body)
        XCTAssertNotNil(state?.left)
        XCTAssertNil(state?.right)
        XCTAssertNil(state?.caseBattery)
    }

    func testTooShortStateBodyIsRejected() {
        XCTAssertNil(A3954.parseStateUpdate(body: Array(realStateBody.prefix(120))))
    }

    func testSoundModesRoundTrip() {
        let modes = A3954SoundModes(ambientByte: 0, slider: 2, airplaneModeByte: 1, windNoiseSuppression: true)
        XCTAssertEqual(modes.bytes, [0, 2, 1, 1])
        XCTAssertEqual(A3954SoundModes(bytes: modes.bytes), modes)
    }

    func testSoundModesRejectsOutOfRangeAmbientByte() {
        XCTAssertNil(A3954SoundModes(bytes: [4, 6, 0, 0]))
        XCTAssertNil(A3954SoundModes(bytes: [0, 6]))
    }

    func testAirplaneModeHasNoTile() {
        let modes = A3954SoundModes(bytes: [3, 6, 0, 0])
        XCTAssertNil(modes?.ambient)
        XCTAssertEqual(modes?.isAirplaneMode, true)
    }

    func testSliderMapsToStrength() {
        // 1...5 is noise cancelling with 1 the strongest, 7...11 is transparency with 11 the strongest.
        XCTAssertEqual(A3954SoundModes(ambientByte: 0, slider: 1).noiseCancelingStrength, 5)
        XCTAssertEqual(A3954SoundModes(ambientByte: 0, slider: 5).noiseCancelingStrength, 1)
        XCTAssertNil(A3954SoundModes(ambientByte: 0, slider: 6).noiseCancelingStrength)
        XCTAssertEqual(A3954SoundModes(ambientByte: 1, slider: 7).transparencyStrength, 1)
        XCTAssertEqual(A3954SoundModes(ambientByte: 1, slider: 11).transparencyStrength, 5)
    }

    func testSettingStrength() {
        var modes = A3954SoundModes(ambientByte: 0, slider: 5)
        modes.setNoiseCancelingStrength(5)
        XCTAssertEqual(modes.slider, 1)
        modes.setTransparencyStrength(3)
        XCTAssertEqual(modes.slider, 1, "transparency strength is ignored while noise cancelling is on")

        var transparent = A3954SoundModes(ambientByte: 1, slider: 7)
        transparent.setTransparencyStrength(9)
        XCTAssertEqual(transparent.slider, 11)
    }

    func testChangingAmbientMovesSlider() {
        var modes = A3954SoundModes()
        modes.setAmbient(.noiseCanceling)
        XCTAssertEqual(modes.bytes, [0, 5, 0, 0])
        modes.setAmbient(.transparency)
        XCTAssertEqual(modes.bytes, [1, 7, 0, 0])
        modes.setAmbient(.normal)
        XCTAssertEqual(modes.bytes, [2, 6, 0, 0])
    }

    func testSetSoundModesPacketBytes() {
        // 5 marker + 2 command + 2 length + 4 body + 1 checksum = 14 (0x0E)
        let modes = A3954SoundModes(ambientByte: 0, slider: 1, windNoiseSuppression: true)
        XCTAssertEqual(
            SoundcorePackets.setSoundModes(.a3954(modes)).encoded(),
            [0x08, 0xEE, 0x00, 0x00, 0x00, 0x06, 0x81, 0x0E, 0x00, 0, 1, 0, 1, 0x8D]
        )
    }

    func testModelFromServiceUUID() {
        let base: [UInt8] = [0x0C, 0xF1, 0x2D, 0x31, 0xFA, 0xC3, 0x45, 0x53, 0xBD, 0x80, 0xD6, 0x83, 0x2E]
        XCTAssertEqual(EarbudsModel(serviceUUID: base + [0x7B, 0x39, 0x54]), .a3954)
        XCTAssertEqual(EarbudsModel(serviceUUID: base + [0x7D, 0x12, 0x02]), .d1202)
        XCTAssertEqual(EarbudsModel(serviceUUID: base + [0x71, 0x20, 0x2C]), .d1202)
        XCTAssertNil(EarbudsModel(serviceUUID: base + [0x7B, 0x39, 0x53]))
    }

    func testModelFromDeviceName() {
        XCTAssertEqual(EarbudsModel(deviceName: "soundcore Liberty 4 Pro"), .a3954)
        XCTAssertEqual(EarbudsModel(deviceName: "soundcore R60i NC"), .d1202)
        XCTAssertNil(EarbudsModel(deviceName: "soundcore Liberty 4"))
    }

    func testModelDispatchesParsing() {
        XCTAssertNotNil(EarbudsModel.a3954.parseStateUpdate(body: realStateBody))
        XCTAssertEqual(EarbudsModel.a3954.parseSoundModes(body: [1, 8, 0, 0])?.ambient, .transparency)
    }
}
