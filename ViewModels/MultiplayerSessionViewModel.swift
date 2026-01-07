
//
//  MultiplayerSessionViewModel.swift
//

import Foundation
import Combine
import MapKit
import CoreLocation
import GameKit

@MainActor
final class MultiplayerSessionViewModel: ObservableObject {
    // MARK: Published state
    @Published var rounds: [Round] = []
    @Published var currentIndex: Int = 0
    @Published var currentTarget: Location?

    @Published var remainingSec: Int = 0
    var roundDurationSec: Int = 120

    @Published var scoreboard: [String: Int] = [:]

    // MARK: GKMatch
    private(set) var match: GKMatch?

    // MARK: Timer
    private var timerTask: Task<Void, Never>?

    // MARK: Attach
    func attach(match: GKMatch) {
        self.match = match

        // TODO: build rounds via synchronized source
        rounds = demoRounds()
        currentIndex = 0
        currentTarget = rounds.first?.target

        // init local score entry
        let me = GKLocalPlayer.local.gamePlayerID
        scoreboard[me] = 0

        remainingSec = roundDurationSec
        startRoundTimer()

        // TODO: register GKMatch delegate for sync here
        // match.delegate = ...
    }

    
    func pauseTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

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

    /// Confirm local player's guess, pause timer, update scoreboard.
    @discardableResult
    func confirmGuess(_ guess: CLLocationCoordinate2D) -> (distanceKm: Double, score: Int)? {
        guard let target = currentTarget?.coordinate else { return nil }
        pauseTimer()

        let distanceKm = GeoScoring.haversineDistanceKm(from: guess, to: target)
        let score = GeoScoring.scoreForDistance(distanceKm: distanceKm,
                                                durationLeft: remainingSec,
                                                maxDuration: roundDurationSec)

        let me = GKLocalPlayer.local.gamePlayerID
        scoreboard[me] = max(0, (scoreboard[me] ?? 0) + score)

        // TODO: send guess+score to peers via GKMatch data
        return (distanceKm, score)
    }

    /// Advance multiplayer flow (host/local next).
    func advanceOrReveal() {
        let next = currentIndex + 1
        if next >= rounds.count {
            // end of match
            currentTarget = nil
            pauseTimer()
        } else {
            currentIndex = next
            currentTarget = rounds[next].target
            remainingSec = roundDurationSec
            startRoundTimer()
        }
    }

    private func demoRounds() -> [Round] {
        let samples: [Location] = [
            .init(name: "Oslo, NO", latitude: 59.9139, longitude: 10.7522, zoomHint: 13),
            .init(name: "Toronto, CA", latitude: 43.6532, longitude: -79.3832, zoomHint: 13),
            .init(name: "Lisbon, PT", latitude: 38.7223, longitude: -9.1393, zoomHint: 13),
            .init(name: "Cape Town, ZA", latitude: -33.9249, longitude: 18.4241, zoomHint: 13),
            .init(name: "Seoul, KR", latitude: 37.5665, longitude: 126.9780, zoomHint: 13)
        ]
        return samples.shuffled().prefix(5).map { Round(target: $0) }
    }
}
