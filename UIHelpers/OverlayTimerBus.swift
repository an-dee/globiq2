//
//  OverlayTimerBus.swift
//  globiq
//
//  Created by Andreas Lidzba on 04.01.26.
//



import Foundation

final class OverlayTimerBus {
    static let shared = OverlayTimerBus()
    static let notification = Notification.Name("GlobiqOverlayTimerUpdate")
    
    private init() {}
    
    func post(seconds: Int, duration: Int) {
        NotificationCenter.default.post(
            name: Self.notification, object: nil,
            userInfo: ["remainingSec": seconds, "durationSec": duration]
        )
    }
}

