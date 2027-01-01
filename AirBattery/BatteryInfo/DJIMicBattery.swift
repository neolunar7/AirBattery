//
//  DJIMicBattery.swift
//  AirBattery
//
//  Reads DJI Mic Mini transmitter batteries from the USB receiver. Strictly read-only: it only
//  reads the status stream of the vendor interface and never sends a command or touches audio.
//

import SwiftUI
import Foundation
import IOKit
import IOUSBHost

class DJIMicBattery {
    static var shared: DJIMicBattery = DJIMicBattery()

    var scanTimer: Timer?
    @AppStorage("updateInterval") var updateInterval = 1
    private let queue = DispatchQueue(label: "DJIMicBattery", qos: .utility)

    func startScan() {
        scanTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(60 * updateInterval), repeats: true) { [weak self] _ in self?.scanDevices() }
        print("ℹ️ Start scanning DJI Mic receivers...")
        scanDevices()
    }

    func scanDevices() {
        queue.async {
            guard let service = Self.findInterface() else { return }
            defer { IOObjectRelease(service) }
            let (transmitters, names) = Self.read(service)
            let now = Date().timeIntervalSince1970
            DispatchQueue.main.async {
                for tx in transmitters {
                    let name = "\(names[tx.slot] ?? "DJI Mic Mini") TX\(tx.slot)"
                    AirBatteryModel.updateDevice(Device(deviceID: "DJIMic_TX\(tx.slot)", deviceType: "Microphone", deviceName: name, batteryLevel: tx.approximatePercent, isCharging: tx.isCharging ? 1 : 0, lastUpdate: now))
                }
            }
        }
    }

    /// Opens the interface for about two seconds. Returns nothing if it is busy or goes away.
    private static func read(_ service: io_service_t) -> ([DJIMicTransmitter], [Int: String]) {
        guard let interface = try? IOUSBHostInterface(__ioService: service, options: [], queue: nil, interestHandler: nil) else { return ([], [:]) }
        defer { interface.destroy() }
        guard let pipe = try? interface.copyPipe(withAddress: 0x86), let data = NSMutableData(length: 1024) else { return ([], [:]) }

        var parser = DJIMicParser()
        var fresh: [DJIMicTransmitter]?
        var names: [Int: String] = [:]
        // The receiver first replays frames it buffered since the last read, so an early status may
        // be old. Live status and name frames follow about every 1.2 seconds.
        let opened = ProcessInfo.processInfo.systemUptime
        var elapsed = 0.0
        while elapsed < 4 {
            var count = 0
            do { try pipe.__sendIORequest(with: data, bytesTransferred: &count, completionTimeout: 1) } catch { break }
            elapsed = ProcessInfo.processInfo.systemUptime - opened
            for message in parser.feed([UInt8](Data(referencing: data).prefix(count))) {
                switch message {
                case .status(let transmitters): if elapsed > 0.3 { fresh = transmitters }
                case .names(let found): names.merge(found) { $1 }
                }
            }
            if let fresh = fresh, fresh.allSatisfy({ names[$0.slot] != nil }) { break }
        }
        return (fresh ?? [], names)
    }

    /// Vendor interface 6 of a DJI Mic Mini / Mini 2 receiver (2ca3:4011).
    private static func findInterface() -> io_service_t? {
        guard let match = IOServiceMatching("IOUSBHostInterface") as NSMutableDictionary? else { return nil }
        match["idVendor"] = 0x2ca3
        match["idProduct"] = 0x4011
        match["bInterfaceNumber"] = 6
        match["bConfigurationValue"] = 1
        let service = IOServiceGetMatchingService(kIOMasterPortDefault, match)
        return service == 0 ? nil : service
    }
}
