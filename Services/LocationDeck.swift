//
//  LocationDeck.swift
//  globiq
//
//  Created by Andreas Lidzba on 06.01.26.
//



// globiq/Services/LocationDeck.swift
import Foundation

/// A deterministic, unique-iteration location deck for a match.
struct LocationDeck {
    private let ordered: [Location]
    private var cursor: Int = 0

    /// Expose the seed, useful to debug or share with peers in multiplayer.
    let seed: UInt64

    init(locations: [Location], seed: UInt64) {
        self.seed = seed
        var rng = SeededRandomNumberGenerator(seed: seed)
        self.ordered = locations.shuffled(using: &rng)
    }

    var remainingCount: Int { max(ordered.count - cursor, 0) }
    var isExhausted: Bool { cursor >= ordered.count }

    /// Returns the next unused location, or `nil` if exhausted.
    mutating func next() -> Location? {
        guard !isExhausted else { return nil }
        defer { cursor += 1 }
        return ordered[cursor]
    }
}

/// Simple deterministic RNG for repeatable shuffles across devices.
struct SeededRandomNumberGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { self.state = seed &+ 0x9E3779B97F4A7C15 }

    mutating func next() -> UInt64 {
        // xorshift64* / splitmix64 style – fast and good enough for shuffles
        var z = state
        z &+= 0x9E3779B97F4A7C15
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z = z ^ (z >> 31)
        state = z
        return z
    }
}
