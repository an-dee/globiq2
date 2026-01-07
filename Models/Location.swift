import Foundation
import CoreLocation

/// Decodes from locations.json that only contains:
/// name, latitude, longitude, zoomHint
/// (id is generated locally and is NOT read from JSON)
struct Location: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    let name: String
    let latitude: Double
    let longitude: Double
    let zoomHint: Double
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    
    private enum CodingKeys: String, CodingKey {
        case name, latitude, longitude, zoomHint
        // NOTE: id intentionally omitted so decoding doesn't require it
    }
}

