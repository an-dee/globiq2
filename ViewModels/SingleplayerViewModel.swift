
//
//  SingleplayerViewModel.swift
//

import Foundation
import Combine
import MapKit
import CoreLocation

/// Single round containing a target.
/// Uses your project's existing `Location` type.
struct Round: Hashable, Codable {
    let target: Location
}

@MainActor
final class SingleplayerViewModel: ObservableObject {
    // MARK: Published game state
    @Published var rounds: [Round] = []
    @Published var currentIndex: Int = 0
    @Published var totalScore: Int = 0

    @Published var remainingSec: Int = 0
    @Published var matchFinished: Bool = false

    @Published var loadErrorMessage: String? = nil

    /// The player's current guess coordinate for this round.
    /// Views should render guess pins/lines only if this is non-nil.
    @Published var guessedCoordinate: CLLocationCoordinate2D? = nil

    /// The current round's target location, published so views can
    /// reframe map/preview when the round changes.
    @Published var currentLocation: Location? = nil

    // MARK: Config
    var roundDurationSec: Int = 120
    private let totalRounds: Int = 5

    // MARK: Timer
    private var timerTask: Task<Void, Never>?

    // MARK: Seed for deterministic shuffle (handy for testing / MP parity later)
    private(set) var seed: UInt64 = 0

    // MARK: Derived
    var currentRound: Round? {
        guard currentIndex >= 0, currentIndex < rounds.count else { return nil }
        return rounds[currentIndex]
    }

    // MARK: - Lifecycle
    @MainActor deinit {
        pauseTimer()
    }

    /// Starts a new singleplayer match:
    /// - Loads locations from bundle
    /// - Builds unique rounds (no repeats)
    /// - Resets state, sets currentLocation, and starts the timer
    @MainActor
    func startMatch() {
        matchFinished = false
        totalScore = 0
        currentIndex = 0
        loadErrorMessage = nil
        guessedCoordinate = nil

        seed = UInt64(Date().timeIntervalSince1970)

        let allLocations = loadLocations()
        guard !allLocations.isEmpty else {
            rounds = []
            currentLocation = nil
            loadErrorMessage = "No locations available."
            return
        }

        // Deterministically shuffle and pick up to `totalRounds`.
        var rng = SeededRandomNumberGenerator(seed: seed)
        let shuffled = allLocations.shuffled(using: &rng)
        let count = min(totalRounds, shuffled.count)
        rounds = Array(shuffled.prefix(count)).map { Round(target: $0) }

        guard !rounds.isEmpty else {
            currentLocation = nil
            loadErrorMessage = "No rounds available."
            return
        }

        // Apply round 0 state and start timer
        applyCurrentRoundState(resetGuess: true, restartTimer: true)
    }

    @MainActor
    func pauseTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    @MainActor
    private func startRoundTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled, self.remainingSec > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await MainActor.run { self.remainingSec -= 1 }
            }
        }
    }

    /// Confirm user's guess, pause timer, compute distance & score.
    /// Marked @MainActor explicitly to allow calling `pauseTimer()` safely.
    @MainActor
    @discardableResult
    func confirmGuess(_ guess: CLLocationCoordinate2D) -> (distanceKm: Double, score: Int)? {
        guard let target = currentRound?.target.coordinate else { return nil }

        // Persist the guess so the view can draw a pin/line for the result step.
        guessedCoordinate = guess

        pauseTimer()

        let distanceKm = GeoScoring.haversineDistanceKm(from: guess, to: target)
        let score = GeoScoring.scoreForDistance(distanceKm: distanceKm,
                                                durationLeft: remainingSec,
                                                maxDuration: roundDurationSec)
        totalScore += max(0, score)
        return (distanceKm, score)
    }

    /// Advance to next round or finish the match.
    /// Explicitly @MainActor to safely reset round state.
    @MainActor
    func nextRoundOrFinish() {
        let next = currentIndex + 1
        if next >= rounds.count {
            matchFinished = true
        } else {
            currentIndex = next
            // Apply next round state:
            applyCurrentRoundState(resetGuess: true, restartTimer: true)
        }
    }

    /// “Play again” convenience.
    @MainActor
    func playAgain() {
        totalScore = 0
        currentIndex = 0
        matchFinished = false
        startMatch()
    }

    // MARK: - Round application
    /// Sets `currentLocation` and optionally resets guess and timer.
    @MainActor
    private func applyCurrentRoundState(resetGuess: Bool, restartTimer: Bool) {
        currentLocation = currentRound?.target

        if resetGuess {
            guessedCoordinate = nil
            // If you keep any per-round overlays/annotations, clear them here:
            // roundPolyline = nil
            // roundAnnotations.removeAll()
        }

        if restartTimer {
            remainingSec = roundDurationSec
            startRoundTimer()
        }
    }

    // MARK: - Loading locations (from bundle)
    @MainActor
    private func loadLocations() -> [Location] {
        let bundle = Bundle.main
        // Prefer Data/locations.json, then fallback to root
        let candidates: [URL?] = [
            bundle.url(forResource: "locations", withExtension: "json", subdirectory: "Data"),
            bundle.url(forResource: "locations", withExtension: "json")
        ]

        guard let url = candidates.compactMap({ $0 }).first else {
            loadErrorMessage = "Could not find locations.json in bundle."
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode([Location].self, from: data)
            return decoded
        } catch {
            loadErrorMessage = "Failed to load locations: \(error.localizedDescription)"
            return []
        }
    }

    // MARK: - Small deterministic RNG for shuffles
    struct SeededRandomNumberGenerator: RandomNumberGenerator {
        private var state: UInt64
        init(seed: UInt64) { self.state = seed &+ 0x9E3779B97F4A7C15 }
        mutating func next() -> UInt64 {
            var z = state
            z &+= 0x9E3779B97F4A7C15
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            z ^= (z >> 31)
            state = z
            return z
        }
    }
}
