//
//  ScoreUtils.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import Foundation

enum ScoreUtils {
    /// Max score per round: 1000 points.
    /// Every kilometer away subtracts 1 point.
    /// Clamped to [0, 1000].
    static func score(forDistanceKm km: Double) -> Int {
        let raw = 1000.0 - km
        let clamped = max(0.0, min(1000.0, raw))
        return Int(clamped.rounded(.down))
    }
}

