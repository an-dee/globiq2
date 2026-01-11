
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

    struct RoundStat: Hashable, Codable {
        let score: Int
        let distanceKm: Double
    }

    // Store the data needed to show the post-round result sheet
    struct RoundResult {
        let distanceKm: Double
        let score: Int
        let target: Location
        let guess: CLLocationCoordinate2D
    }

    // Published state to drive the result sheet
    @Published var lastResult: RoundResult? = nil
    @Published var showResultSheet: Bool = false

    // MARK: Published game state
    @Published var rounds: [Round] = []
    @Published var currentIndex: Int = 0
    @Published var totalScore: Int = 0
    @Published var roundStats: [Int: RoundStat] = [:]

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
    private let scoring = ScoringService()   // defaults to your 1000 max, 1 point/km

    // MARK: Timer
    private var timerTask: Task<Void, Never>?

    // MARK: Seed for deterministic shuffle (handy for testing / MP parity later)
    private(set) var seed: UInt64 = 0

    // MARK: Derived
    var currentRound: Round? {
        guard currentIndex >= 0, currentIndex < rounds.count else { return nil }
        return rounds[currentIndex]
    }

    @MainActor
    func continueAfterResult() {
        showResultSheet = false
        nextRoundOrFinish()
    }

    struct SummaryMetrics {
        let totalScore: Int
        let averageScore: Int
        let bestScore: Int
        let worstScore: Int
        let averageDistanceKm: Double
        let closestDistanceKm: Double
        let farthestDistanceKm: Double
        let roundsPlayed: Int
    }

    var summaryMetrics: SummaryMetrics {
        let n = rounds.count
        let scores = roundStats.values.map { $0.score }
        let dists  = roundStats.values.map { $0.distanceKm }

        let best  = scores.max() ?? 0
        let worst = scores.min() ?? 0
        let avgScore = n > 0 ? Int((Double(totalScore) / Double(n)).rounded()) : 0

        let avgDist = dists.isEmpty ? 0 : (dists.reduce(0, +) / Double(dists.count))
        let minDist = dists.min() ?? 0
        let maxDist = dists.max() ?? 0

        return SummaryMetrics(
            totalScore: totalScore,
            averageScore: avgScore,
            bestScore: best,
            worstScore: worst,
            averageDistanceKm: avgDist,
            closestDistanceKm: minDist,
            farthestDistanceKm: maxDist,
            roundsPlayed: n
        )
    }

    // MARK: - Lifecycle
    @MainActor deinit {
        pauseTimer()
    }

    /// Starts a new singleplayer match:
    /// - Loads locations from bundle (via LocationService)
    /// - Builds unique rounds (no repeats)
    /// - Resets state, sets currentLocation, and starts the timer
    @MainActor
    func startMatch() {
        // reset state
        matchFinished = false
        totalScore = 0
        currentIndex = 0
        loadErrorMessage = nil
        guessedCoordinate = nil
        roundStats = [:]

        seed = UInt64(Date().timeIntervalSince1970)

        // ✅ Reuse LocationService — remove your local loadLocations()
        let allLocations: [Location]
        do {
            allLocations = try LocationService.shared.loadLocations()
        } catch {
            rounds = []
            currentLocation = nil
            loadErrorMessage = "Failed to load locations: \(error.localizedDescription)"
            return
        }

        guard !allLocations.isEmpty else {
            rounds = []
            currentLocation = nil
            loadErrorMessage = "No locations available."
            return
        }

        // ✅ Reuse your global SeededRandomNumberGenerator (from LocationDeck.swift)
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

    // 🔸 Central notifier for fullscreen overlays (Look Around, etc.)
    private func postOverlayUpdate() {
        NotificationCenter.default.post(
            name: .globiqOverlayTimerUpdate,
            object: nil,
            userInfo: ["remainingSec": remainingSec, "durationSec": roundDurationSec]
        )
    }

    @MainActor
    private func startRoundTimer() {
        timerTask?.cancel()
        timerTask = Task { [weak self] in
            guard let self else { return }

            // Seed the overlay immediately to avoid "00:00" flash
            await MainActor.run { self.postOverlayUpdate() }

            while !Task.isCancelled, self.remainingSec > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await MainActor.run {
                    self.remainingSec -= 1
                    // 🔸 Emit every tick from the model (keeps fullscreen in sync)
                    self.postOverlayUpdate()
                }
            }
        }
    }

    /// Confirm user's guess, pause timer, compute distance & score.
    /// Marked @MainActor explicitly to allow calling `pauseTimer()` safely.
    @MainActor
    @discardableResult
    func confirmGuess(_ guess: CLLocationCoordinate2D) -> (distanceKm: Double, score: Int)? {
        guard let targetLoc = currentRound?.target,
              let targetCoord = currentRound?.target.coordinate
        else { return nil }

        // Persist guess for overlays and stop timer
        guessedCoordinate = guess
        pauseTimer()

        // Unified scoring service
        let breakdown = scoring.score(from: guess, to: targetCoord)
        let finalScore = max(0, breakdown.final)

        // Update totals
        totalScore += finalScore

        // Per-round stats (for end summary)
        roundStats[currentIndex] = RoundStat(score: finalScore, distanceKm: breakdown.distanceKm)

        // Show the result sheet (do NOT advance yet)
        lastResult = RoundResult(distanceKm: breakdown.distanceKm,
                                 score: finalScore,
                                 target: targetLoc,
                                 guess: guess)
        showResultSheet = true

        return (breakdown.distanceKm, finalScore)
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
            postOverlayUpdate()   // seed overlay before starting
            startRoundTimer()
        }
    }
}
