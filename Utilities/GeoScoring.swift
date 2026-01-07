
//
//  GeoScoring.swift
//  globiq
//
//  Created by Andreas Lidzba on 05.01.26.
//

import Foundation
import CoreLocation

enum GeoScoring {
    /// Haversine distance in kilometers.
    static func haversineDistanceKm(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let R = 6371.0
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + sin(dLon / 2) * sin(dLon / 2) * cos(lat1) * cos(lat2)
        let c = 2 * atan2(sqrt(h), sqrt(1 - h))
        return R * c
    }

    /// Scoring rule:
    /// - 3000 base points
    /// - Deduct 1 point per full kilometer (floor(distanceKm))
    /// - No time bonus
    /// - Clamped to a minimum of 0
    static func scoreForDistance(distanceKm: Double, durationLeft: Int, maxDuration: Int) -> Int {
        // Parameters kept for signature compatibility; time doesn't affect scoring.
        _ = durationLeft
        _ = maxDuration

        let basePoints = 3000
        
        let raw = Int((Double(basePoints) - distanceKm).rounded(.down))

        return max(0, raw)
    }
}
