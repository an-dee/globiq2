
import Foundation

enum LocationServiceError: Error {
    case fileNotFound
    case dataLoadFailed
    case decodingFailed(underlying: Error)
    case emptyLocations
}

final class LocationService {
    static let shared = LocationService()
    private init() {}
    
    func loadLocations() throws -> [Location] {
        guard let url = Bundle.main.url(forResource: "locations", withExtension: "json") else {
            throw LocationServiceError.fileNotFound
        }
        do {
            let data = try Data(contentsOf: url)
            let locations = try JSONDecoder().decode([Location].self, from: data)
            guard !locations.isEmpty else { throw LocationServiceError.emptyLocations }
            return locations
        } catch let decodeError {
            #if DEBUG
            print("locations.json decode error:", decodeError)
            #endif
            throw LocationServiceError.decodingFailed(underlying: decodeError)
        }
    }
}

