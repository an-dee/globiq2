//
//  ScoringServiceTests.swift
//  globiq
//
//  Created by Andreas Lidzba on 05.01.26.
//

import XCTest
import CoreLocation
@testable import globiq


// globiqTests/ScoringServiceTests.swift

final class ScoringServiceTests: XCTestCase {
    func testZeroDistanceMaxScore() throws {
        let service = ScoringService()
        let coord = CLLocationCoordinate2D(latitude: 51.0, longitude: 0.0)
        let result = service.score(from: coord, to: coord)
        XCTAssertEqual(result.final, 1000)                 // ← was 4000
        XCTAssertEqual(result.deduction, 0)
        XCTAssertEqual(result.distanceKm, 0, "Distance should be zero for identical coordinates")
    }

    func testApprox100KmDeduction() throws {
        let service = ScoringService()
        let a = CLLocationCoordinate2D(latitude: 51.0, longitude: 0.0)
        let b = CLLocationCoordinate2D(latitude: 51.9, longitude: 0.0) // ~100 km north
        let result = service.score(from: a, to: b)
        // With 1 point/km, final should be roughly 500 - ~100 (rounded)
        let expected = max(0, 1000 - Int(result.distanceKm.rounded()))
        XCTAssertEqual(result.final, expected)
    }

    func testLongHaulDistanceZeroScore() throws {
        let service = ScoringService()
        let london = CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278)
        let sydney = CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        let result = service.score(from: london, to: sydney)
        XCTAssertTrue(result.distanceKm > 1000)
        XCTAssertEqual(result.final, 0)
    }
}
