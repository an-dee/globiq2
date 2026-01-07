//
//  GeoUtils.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import Foundation
import CoreLocation

enum GeoUtils {
    /// Returns the geodesic distance in **kilometers** between two coordinates.
    static func distanceKm(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let a = CLLocation(latitude: from.latitude, longitude: from.longitude)
        let b = CLLocation(latitude: to.latitude, longitude: to.longitude)
        return a.distance(from: b) / 1000.0
    }
    
    /// Simple formatter for kilometers (no trailing zero noise).
    static func formatKm(_ km: Double) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.maximumFractionDigits = km < 10 ? 2 : 0
        return (nf.string(from: km as NSNumber) ?? String(format: "%.1f", km)) + " km"
    }
}

