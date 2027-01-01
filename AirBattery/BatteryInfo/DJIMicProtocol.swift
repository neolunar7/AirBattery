//
//  DJIMicProtocol.swift
//  AirBattery
//
//  Decodes the status frames a DJI Mic Mini receiver streams over USB.
//  CRC parameters and field offsets come from dji-mic-bar (MIT) and dji-mic-mo (BSD-2-Clause);
//  see THIRD_PARTY_LICENSES.md.
//

import Foundation

struct DJIMicTransmitter: Equatable {
    let slot: Int           // 1...4
    let gauge: Int          // 1 = full ... 7 = about to shut off
    let isCharging: Bool

    /// The transmitter only reports 7 steps, so this is an even spread and not a measurement.
    /// Step 7 still runs for a moment, hence 5% rather than 0%.
    var approximatePercent: Int { [100, 83, 67, 50, 33, 17, 5][gauge - 1] }
}

enum DJIMicMessage: Equatable {
    case status([DJIMicTransmitter])    // linked transmitters, possibly none
    case names([Int: String])           // transmitter slot -> product name
}

/// Frame:  0x55, length (10 bits LE) + version, CRC-8, 5 routing bytes, 0x00 0x5b 0x03 0x03,
///         payload length (LE), records, CRC-16 (LE).
/// Record: tag, unit, 3 reserved bytes, data length, data.
struct DJIMicParser {
    private var buffer: [UInt8] = []

    mutating func feed(_ bytes: [UInt8]) -> [DJIMicMessage] {
        buffer += bytes
        var messages: [DJIMicMessage] = []
        var i = 0
        while i < buffer.count {
            guard buffer[i] == 0x55 else { i += 1; continue }
            guard buffer.count - i >= 4 else { break }
            let length = Int(buffer[i + 1]) | Int(buffer[i + 2] & 0x03) << 8
            guard length >= 13, Self.crc8(buffer[i..<i + 3]) == buffer[i + 3] else { i += 1; continue }
            guard buffer.count - i >= length else { break }
            let frame = Array(buffer[i..<i + length])
            let crc = UInt16(frame[length - 2]) | UInt16(frame[length - 1]) << 8
            guard Self.crc16(frame[0..<length - 2]) == crc else { i += 1; continue }
            if let message = Self.decode(frame) { messages.append(message) }
            i += length
        }
        buffer.removeFirst(i)
        return messages
    }

    private static func decode(_ frame: [UInt8]) -> DJIMicMessage? {
        let end = frame.count - 2
        guard end >= 20, Array(frame[9...11]) == [0x5b, 0x03, 0x03] else { return nil }
        var hasStatus = false
        var transmitters: [DJIMicTransmitter] = []
        var names: [Int: String] = [:]
        var i = 14
        while i + 6 <= end {
            let dataStart = i + 6, dataEnd = dataStart + Int(frame[i + 5])
            guard dataEnd <= end else { return nil }
            let data = Array(frame[dataStart..<dataEnd])
            let slot = [1: 1, 2: 2, 4: 3, 8: 4][frame[i + 1]]   // unit 0 is the receiver
            switch frame[i] {
            case 0x03:
                hasStatus = true
            case 0x02:
                if let slot = slot, data.count >= 2 {
                    let gauge = Int(data[1] >> 2) & 0x07
                    if gauge != 0 {
                        transmitters.append(DJIMicTransmitter(slot: slot, gauge: gauge, isCharging: data[1] & 0x02 != 0))
                    }
                }
            case 0x06:
                if let slot = slot, let name = String(bytes: data, encoding: .utf8), !name.isEmpty { names[slot] = name }
            default:
                break
            }
            i = dataEnd
        }
        if hasStatus { return .status(transmitters) }
        return names.isEmpty ? nil : .names(names)
    }

    private static func crc8(_ bytes: ArraySlice<UInt8>) -> UInt8 {
        bytes.reduce(0x77) { crc, byte in
            (0..<8).reduce(crc ^ byte) { c, _ in (c >> 1) ^ (c & 1 != 0 ? 0x8c : 0) }
        }
    }

    private static func crc16(_ bytes: ArraySlice<UInt8>) -> UInt16 {
        bytes.reduce(0x3692) { crc, byte in
            (0..<8).reduce(crc ^ UInt16(byte)) { c, _ in (c >> 1) ^ (c & 1 != 0 ? 0x8408 : 0) }
        }
    }
}
