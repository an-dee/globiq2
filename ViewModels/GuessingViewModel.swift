
import Foundation
import Combine                // <- add
import CoreLocation

@MainActor
final class GuessingViewModel: ObservableObject {
    let target: CLLocationCoordinate2D
    @Published var guess: CLLocationCoordinate2D?
    
    init(target: CLLocationCoordinate2D) {
        self.target = target
    }
    
    func setGuess(_ coord: CLLocationCoordinate2D) {
        guess = coord
    }
    
    func distanceKm() -> Double? {
        guard let guess else { return nil }
        return GeoUtils.distanceKm(from: guess, to: target)
    }
}

