//
//  BatteryView.swift
//  AirBattery
//
//  Created by apple on 2024/2/23.
//

import SwiftUI

/// 팝업·메뉴바 크기를 한 곳에서 조정하기 위한 상수 (오너 개인용 컴팩트 레이아웃)
enum Compact {
    // MARK: 팝업 (기기 목록)
    static let popoverWidth: CGFloat = 260   // 원본 352
    static let rowHeight: CGFloat = 18       // 행 내용 높이, 원본 24
    static let rowVPadding: CGFloat = 3      // 원본 6
    static let rowHPadding: CGFloat = 8      // 원본 10
    static let nameGap: CGFloat = 4          // 아이콘↔이름 간격, 원본 7
    static let deviceIcon: CGFloat = 16      // 원본 22
    static let actionIcon: CGFloat = 15      // hover 시 버튼, 원본 18
    static let nameFont: CGFloat = 12
    static let detailFont: CGFloat = 11
    static let badgeFont: CGFloat = 9        // 원본 10
    static let toolbarIcon: CGFloat = 11     // 원본 14
    static let toolbarGap: CGFloat = 3
    static let edgeSpacer: CGFloat = 4       // 팝업 상·하단 여백, 원본 8.5
    static let groupGap: CGFloat = 6         // Nearcast 그룹 간격, 원본 8
    /// 행 하나가 차지하는 높이 (내용 + 상하 패딩 + Divider 1px)
    static let rowPitch: CGFloat = rowHeight + rowVPadding * 2 + 1
    /// 목록 외 크롬(상하 여백 + 툴바) 높이
    static let chromeHeight: CGFloat = edgeSpacer * 2 + toolbarIcon + toolbarGap + 2

    // MARK: 메뉴바 아이템
    static let statusBarHeight: CGFloat = 21.5
    static let statusBarSpacing: CGFloat = 2   // % 텍스트↔배터리 아이콘, 원본 4
    static let statusBarPadding: CGFloat = 3   // 좌우 여백 (한쪽)
    static let statusBarFont: CGFloat = 11
    static let batteryIconWidth: CGFloat = 25.5 // batt_outline (51px @2x)
    static let iosBatteryIconWidth: CGFloat = 27
    static let noBatteryIcon: CGFloat = 16

    /// 메뉴바 아이템 폭을 내용에 맞춰 계산한다 (원본은 76/42/36 고정)
    static func statusBarWidth(for item: iBattery) -> CGFloat {
        let intBattOnStatusBar = ud.object(forKey: "intBattOnStatusBar") as? Bool ?? true
        guard item.hasBattery && intBattOnStatusBar else {
            return ceil(noBatteryIcon + statusBarPadding * 2)
        }
        let iosStyle = ud.bool(forKey: "iosBatteryStyle")
        let percentMode = ud.string(forKey: "batteryPercent") ?? "outside"
        let hideLevel = ud.object(forKey: "hideLevel") as? Int ?? 90
        var width = (iosStyle ? iosBatteryIconWidth : batteryIconWidth) + statusBarPadding * 2
        if percentMode == "outside" && !(item.batteryLevel > hideLevel) {
            let text = "\(item.batteryLevel)%" as NSString
            let textWidth = text.size(withAttributes: [.font: NSFont.systemFont(ofSize: statusBarFont)]).width
            width += ceil(textWidth) + statusBarSpacing
        }
        return ceil(width)
    }
}

struct BatteryView: View {
    var item: Device
    var body: some View {
        let width = round(max(1, min(19, Double(item.batteryLevel)/100*19)))
        ZStack{
            ZStack(alignment: .leading) {
                Image("batt_outline_bold")
                Group{
                    Rectangle()
                        .fill(Color(getPowerColor(item)))
                        .frame(width: width, height: 8, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 1.5, style: .continuous))
                }.offset(x:2)
            }
            //.frame(width: 25.5, height: 12, alignment: .leading)
            if item.deviceID == "@MacInternalBattery" {
                if item.acPowered {
                    Image("batt_" + ((item.isCharging != 0 || item.isCharged) ? "bolt" : "plug") + "_mask")
                        .blendMode(.destinationOut)
                        .offset(x:-1.5)
                    Image("batt_" + ((item.isCharging != 0 || item.isCharged) ? "bolt" : "plug"))
                        .offset(x:-1.5)
                        .foregroundColor(.blackWhite)
                }
            }else{
                if item.isCharging != 0 {
                    Image("batt_" + ((item.isCharging == 5) ? "plug" : "bolt") + "_mask")
                        .blendMode(.destinationOut)
                        .offset(x:-1.5)
                    Image("batt_" + ((item.isCharging == 5) ? "plug" : "bolt"))
                        .offset(x:-1.5)
                        .foregroundColor(.blackWhite)
                }
            }
        }.compositingGroup()
    }
}

struct mainBatteryView: View {
    @State var item: iBattery = InternalBattery.status
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("intBattOnStatusBar") var intBattOnStatusBar = true
    @AppStorage("colorfulBattery") var colorfulBattery = false
    @AppStorage("iosBatteryStyle") var iosBatteryStyle = false
    @AppStorage("batteryPercent") var batteryPercent = "outside"
    @AppStorage("internalLevel") var internalLevel = false
    @AppStorage("hideLevel") var hideLevel = 90
    
    @AppStorage("test_debug") var test_debug = false
    @AppStorage("test_hasib") var test_hasib = false
    @AppStorage("test_acpower") var test_ac = false
    @AppStorage("test_full") var test_full = false
    @AppStorage("test_iblevel") var test_iblevel = 100
    
    @State var factor = 0.0
    
    var body: some View {
        HStack(alignment: .center, spacing: Compact.statusBarSpacing){
            if item.hasBattery && intBattOnStatusBar {
                if batteryPercent == "outside" && !(item.batteryLevel > hideLevel) {
                    Text("\(item.batteryLevel)%").font(.system(size: Compact.statusBarFont))
                }
                if !iosBatteryStyle {
                    let width = round(max(2, min(19, Double(item.batteryLevel)/100*19)))
                    ZStack(alignment: .leading){
                        if colorfulBattery || batteryPercent == "inside" {
                            Image("batt_outline_bold")
                        } else {
                            Image("batt_outline")
                        }
                        if batteryPercent == "inside" && !(item.batteryLevel > hideLevel) {
                            BatteryLevelView(item: item)
                                .scaleEffect(0.9)
                                .foregroundColor(colorfulBattery ? Color(getPowerColor(ib2ab(item))) : .primary)
                                .offset(x: item.batteryLevel < 100 ? -1 : -0.5)
                        } else {
                            Rectangle()
                                .fill(colorfulBattery ? Color(getPowerColor(ib2ab(item))) : (item.batteryLevel <= 10 ? .red : .primary))
                                .frame(width: width, height: 8, alignment: .leading)
                                .clipShape(RoundedRectangle(cornerRadius: 1.5, style: .continuous))
                                .offset(x:2)
                            if item.acPowered {
                                Image("batt_" + ((item.isCharging || item.isCharged) ? "bolt" : "plug") + "_mask")
                                    .blendMode(.destinationOut)
                                    .offset(x:6)
                                Image("batt_" + ((item.isCharging || item.isCharged) ? "bolt" : "plug"))
                                    .offset(x:6)
                                    .foregroundColor(.blackWhite)
                            }
                        }
                        
                    }.compositingGroup()
                } else {
                    ZStack(alignment: .leading) {
                        Image("battery.100percent")
                            .resizable().scaledToFit()
                            .frame(width: 27)
                            .opacity(0.4)
                            .mask (
                                HStack {
                                    Spacer().frame(minWidth: 0)
                                    Rectangle().frame(width: min(25, CGFloat(100 - item.batteryLevel) / 100 * 27))
                                }
                            )
                        Image("battery.100percent")
                            .resizable().scaledToFit()
                            .foregroundColor(colorfulBattery ? Color(getPowerColor(ib2ab(item)) + "2") : (item.batteryLevel <= 10 ? .red : .primary))
                            .frame(width: 27)
                            .mask (
                                HStack {
                                    Rectangle().frame(width: max(2, CGFloat(item.batteryLevel) / 100 * 27))
                                    Spacer().frame(minWidth: 0)
                                }
                            )
                        if batteryPercent == "inside" && !(item.batteryLevel > hideLevel) {
                            if colorfulBattery {
                                BatteryLevelView(item: item)
                                    .foregroundColor(.white)
                            } else {
                                BatteryLevelView(item: item)
                                    .foregroundColor(.white)
                                    .blendMode(.destinationOut)
                            }
                        } else {
                            if item.acPowered {
                                Image("batt_" + ((item.isCharging || item.isCharged) ? "bolt" : "plug") + "_mask")
                                    .blendMode(.destinationOut)
                                    .offset(x:6.5)
                                Image("batt_" + ((item.isCharging || item.isCharged) ? "bolt" : "plug"))
                                    .offset(x:6.5)
                                    .foregroundColor(.blackWhite)
                            }
                        }
                    }.compositingGroup()
                }
            } else {
                Image("bolt.square.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: Compact.noBatteryIcon, height: Compact.noBatteryIcon)
            }
        }
        .onReceive(dockTimer) { t in refeshPinnedBar() }
        .onReceive(mainTimer) { t in
            if item.hasBattery {
                InternalBattery.status = getPowerState()
                if intBattOnStatusBar {
                    if test_debug {
                        InternalBattery.status = iBattery(hasBattery: test_hasib, isCharging: !test_full, isCharged: false, acPowered: test_ac, timeLeft: "", batteryLevel: test_iblevel)
                    } else {
                        InternalBattery.status = getPowerState()
                    }
                    item = InternalBattery.status
                }
                setStatusBarIfNeeded(for: item)
            } else {
                if test_debug {
                    InternalBattery.status = iBattery(hasBattery: test_hasib, isCharging: !test_full, isCharged: false, acPowered: test_ac, timeLeft: "", batteryLevel: test_iblevel)
                    item = InternalBattery.status
                    setStatusBarIfNeeded(for: item)
                }
            }
        }
    }
}

struct BatteryLevelView: View {
    var item: iBattery
    
    var body: some View {
        Group {
            if item.acPowered {
                HStack(spacing: -1) {
                    Text("\(item.batteryLevel)")
                        .font(.system(size: item.batteryLevel > 99 ? 10 : 11, weight: .medium))
                        .tracking(item.batteryLevel > 99 ? -0.3 : 0)
                        .offset(y: item.batteryLevel > 99 ? 0.4 : 0.5)
                    Image((item.isCharging || item.isCharged) ? "bolt.fill" : "powerplug.portrait.fill")
                        .resizable().scaledToFit()
                        .frame(width: 5)
                        .padding(.leading, 1)
                        .offset(y:item.batteryLevel < 100 ? 0.5 : 0)
                }
                .offset(x: item.batteryLevel < 100 ? 0.5 : -0.5)
                .offset(y: (item.acPowered && item.batteryLevel < 100) ? -0.5 : 0)
            } else {
                Text("\(item.batteryLevel)")
                    .font(.system(size: 11, weight: .medium))
            }
        }
        .frame(maxHeight: 12, alignment: .center)
        .frame(maxWidth: 24, alignment: .center)
    }
}

func setStatusBarIfNeeded(for item: iBattery) {
    let width = Compact.statusBarWidth(for: item)
    if statusBarItem.button?.frame.size.width != width { setStatusBar(width: width) }
}

func setStatusBar(width: CGFloat) {
    let iconView = NSHostingView(rootView: mainBatteryView())
    iconView.frame = NSRect(x: 0, y: 0, width: width, height: Compact.statusBarHeight)
    statusBarItem.button?.subviews.removeAll()
    statusBarItem.button?.addSubview(iconView)
    statusBarItem.button?.frame = iconView.frame
}
