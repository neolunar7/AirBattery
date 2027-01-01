//
//  DJIMicProtocolTests.swift
//  AirBatteryTests
//
//  Frames were captured from a DJI Mic Mini 2 receiver. Serial numbers and hardware IDs in `names`
//  are replaced with "0" and its CRC recomputed. `twoTransmitters` is synthetic.
//

import XCTest

final class DJIMicProtocolTests: XCTestCase {
    let statusStep1 = bytes("555604675a020000005b03034600030000000020000100000000000000000000000000000000000000000000010000003e00000002010000001ab024000000000000000000000000000000000000000000000000c512")
    let statusStep2 = bytes("555604675a020000005b03034600030000000020000100000000000000000000000000000000000000000000010000003e00000002010000001ab028000000000000000000000000000000000000000000000000f120")
    let noTransmitter = bytes("5536043d5a020000005b03032600030000000020000100000000000000000000000000000000000000000000000000003e0000008360")
    let names = bytes("558004955a020000005b03037000010000000012030d0302303030303030303030303030303004000000000630303030303006000000000e444a49204d6963204d696e692032010100000012030d0302303030303030303030303030303004010000000630303030303006010000000e444a49204d6963204d696e69203265c1")
    let inputLevel = bytes("551704385a020000005b03030700050100000001192656")
    let twoTransmitters = bytes("557604a65a020000005b03036600030000000020000100000000000000000000000000000000000000000000010000003e00000002010000001ab02800000000000000000000000000000000000000000000000002020000001ab03a0000000000000000000000000000000000000000000000003bb7")

    func parse(_ data: [UInt8]) -> [DJIMicMessage] {
        var parser = DJIMicParser()
        return parser.feed(data)
    }

    func testStatus() {
        XCTAssertEqual(parse(statusStep1), [.status([.init(slot: 1, gauge: 1, isCharging: false)])])
        XCTAssertEqual(parse(statusStep2), [.status([.init(slot: 1, gauge: 2, isCharging: false)])])
        XCTAssertEqual(parse(noTransmitter), [.status([])])
    }

    func testTwoTransmittersReportIndependently() {
        XCTAssertEqual(parse(twoTransmitters), [.status([
            .init(slot: 1, gauge: 2, isCharging: false),
            .init(slot: 2, gauge: 6, isCharging: true)
        ])])
    }

    func testNamesSkipTheReceiver() {
        XCTAssertEqual(parse(names), [.names([1: "DJI Mic Mini 2"])])
    }

    func testFramesSplitAcrossReadsAndMixedWithNoise() {
        // ff 55 02 00 ee 10 is filler the receiver really sends between frames.
        let stream = bytes("ff550200ee10") + inputLevel + names + bytes("ff550200ee10") + statusStep2
        var parser = DJIMicParser()
        let messages = stream.flatMap { parser.feed([$0]) }
        XCTAssertEqual(messages, [
            .names([1: "DJI Mic Mini 2"]),
            .status([.init(slot: 1, gauge: 2, isCharging: false)])
        ])
    }

    func testCorruptFrameIsDroppedAndNextOneSurvives() {
        var corrupt = statusStep1
        corrupt[59] ^= 0x04
        XCTAssertEqual(parse(corrupt + statusStep2), [.status([.init(slot: 1, gauge: 2, isCharging: false)])])
    }

    func testApproximatePercent() {
        let percents = (1...7).map { DJIMicTransmitter(slot: 1, gauge: $0, isCharging: false).approximatePercent }
        XCTAssertEqual(percents, [100, 83, 67, 50, 33, 17, 5])
    }
}

private func bytes(_ hex: String) -> [UInt8] {
    let digits = Array(hex)
    return stride(from: 0, to: digits.count, by: 2).map { UInt8(String(digits[$0...$0 + 1]), radix: 16)! }
}
