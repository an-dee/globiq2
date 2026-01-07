//
//  TimeUtils.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import Foundation

enum TimeUtils {
    /// Formats seconds to mm:ss (zero-padded).
    static func formatMMSS(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let m = s / 60
        let r = s % 60
        return String(format: "%02d:%02d", m, r)
    }
}

