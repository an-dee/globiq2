
import Foundation
import CoreLocation

struct WireLocation: Codable {
    let name: String
    let latitude: Double
    let longitude: Double
    let zoomHint: Double
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

// MARK: — Payloads

struct MatchStartPayload: Codable {
    let rounds: [WireLocation]   // exactly 5 items for this PoC
}

struct RoundStartPayload: Codable {
    let index: Int               // 0-based round index
    let durationSec: Int         // e.g., 120
    let startAtMillis: Int64     // host wall-clock epoch millis when round started
}

struct GuessSubmittedPayload: Codable {
    let playerID: String
    let displayName: String
    let latitude: Double
    let longitude: Double
    let distanceKm: Double
    let score: Int
}

struct AdvanceRoundPayload: Codable {
    let nextIndex: Int           // next round index; if == rounds.count -> match complete next
}

struct PlayerTotalScore: Codable {
    let playerID: String
    let displayName: String
    let totalScore: Int
}

struct MatchCompletePayload: Codable {
    let totals: [PlayerTotalScore]
}

// MARK: — Envelope

enum MultiplayerMessage: Codable {
    case matchStart(MatchStartPayload)
    case roundStart(RoundStartPayload)
    case guessSubmitted(GuessSubmittedPayload)
    case advanceRound(AdvanceRoundPayload)
    case matchComplete(MatchCompletePayload)
    case ping(String)
    
    private enum CodingKeys: String, CodingKey { case kind, payload }
    private enum Kind: String, Codable {
        case matchStart, roundStart, guessSubmitted, advanceRound, matchComplete, ping
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(Kind.self, forKey: .kind) {
        case .matchStart:   self = .matchStart(try c.decode(MatchStartPayload.self, forKey: .payload))
        case .roundStart:   self = .roundStart(try c.decode(RoundStartPayload.self, forKey: .payload))
        case .guessSubmitted:self = .guessSubmitted(try c.decode(GuessSubmittedPayload.self, forKey: .payload))
        case .advanceRound: self = .advanceRound(try c.decode(AdvanceRoundPayload.self, forKey: .payload))
        case .matchComplete:self = .matchComplete(try c.decode(MatchCompletePayload.self, forKey: .payload))
        case .ping:         self = .ping(try c.decode(String.self, forKey: .payload))
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .matchStart(let p):    try c.encode(Kind.matchStart, forKey: .kind);    try c.encode(p, forKey: .payload)
        case .roundStart(let p):    try c.encode(Kind.roundStart, forKey: .kind);    try c.encode(p, forKey: .payload)
        case .guessSubmitted(let p):try c.encode(Kind.guessSubmitted, forKey: .kind);try c.encode(p, forKey: .payload)
        case .advanceRound(let p):  try c.encode(Kind.advanceRound, forKey: .kind);  try c.encode(p, forKey: .payload)
        case .matchComplete(let p): try c.encode(Kind.matchComplete, forKey: .kind); try c.encode(p, forKey: .payload)
        case .ping(let s):          try c.encode(Kind.ping, forKey: .kind);          try c.encode(s, forKey: .payload)
        }
    }
}


// MARK: — Helpers

enum MPWire {
    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }()
    static let decoder = JSONDecoder()
    
    static func encode(_ msg: MultiplayerMessage) -> Data? { try? encoder.encode(msg) }
    static func decode(_ data: Data) -> MultiplayerMessage? { try? decoder.decode(MultiplayerMessage.self, from: data) }
}
