//
//  GameRound.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//


import Foundation
import CoreLocation

struct GameRound: Identifiable {
    let id = UUID()
    let target: Location
    
    var guess: CLLocationCoordinate2D?
    var distanceKm: Double?
    var score: Int?
}
