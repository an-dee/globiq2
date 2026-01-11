//
//  ScoringRules.swift
//  globiq
//
//  Created by Andreas Lidzba on 05.01.26.
//



// globiq/Services/ScoringService.swift
import Foundation
import CoreLocation

/// Modifiable scoring parameters (so you can tune the feel later).
public struct ScoringRules: Sendable {
    /// Maximum points achievable per round.
    public var maxPoints: Int = 1000
    /// Points deducted per kilometer from the target.
    public var deductionPerKm: Double = 1.0
    /// Mean Earth radius in kilometers for Haversine.
    public var earthRadiusKm: Double = 6371.0
    public init(maxPoints: Int = 1000, deductionPerKm: Double = 1.0, earthRadiusKm: Double = 6371.0) {
        self.maxPoints = maxPoints
        self.deductionPerKm = deductionPerKm
        self.earthRadiusKm = earthRadiusKm
    }
}

/// Helpful container for UI/analytics.
public struct ScoreBreakdown: Sendable, Equatable {
    public let distanceKm: Double
    public let base: Int
    public let deduction: Int
    public let final: Int
}

/// Protocol to enable dependency injection and testing.
public protocol Scoring {
    func score(from guess: CLLocationCoordinate2D, to target: CLLocationCoordinate2D) -> ScoreBreakdown
}

/// Production scoring service using Haversine distance.
/// The Haversine formula computes great-circle distance on a sphere given lat/lon pairs. [1](https://en.wikipedia.org/wiki/Haversine_formula)
public final class ScoringService: @unchecked Sendable, Scoring {
    private let rules: ScoringRules
    public init(rules: ScoringRules = .init()) { self.rules = rules }

    /// Great-circle distance (km) using Haversine.
    /// Accurate for long distances and numerically stable. [1](https://en.wikipedia.org/wiki/Haversine_formula)[2](https://www.educative.io/answers/how-to-calculate-distance-using-the-haversine-formula)
    public func distanceKm(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude.radians
        let lon1 = from.longitude.radians
        let lat2 = to.latitude.radians
        let lon2 = to.longitude.radians
        let dLat = lat2 - lat1
        let dLon = lon2 - lon1

        let a = sin(dLat / 2) * sin(dLat / 2)
              + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(1 - a))
        return rules.earthRadiusKm * c
    }

    /// Final score based on distance and current rules.
    public func score(from guess: CLLocationCoordinate2D, to target: CLLocationCoordinate2D) -> ScoreBreakdown {
        let d = distanceKm(from: guess, to: target)
        let base = rules.maxPoints
        let deduction = Int((d * rules.deductionPerKm).rounded()) // 1 point per km, rounded
        let final = max(0, base - deduction)
        return ScoreBreakdown(distanceKm: d, base: base, deduction: deduction, final: final)
    }
}

private extension Double {
    var radians: Double { self * .pi / 180 }
}
