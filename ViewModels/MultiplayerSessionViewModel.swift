
//
//  MultiplayerSessionViewModel.swift
//

import Foundation
import Combine
import GameKit
import CoreLocation
import MapKit
import SwiftUI

@MainActor
final class MultiplayerSessionViewModel: NSObject, ObservableObject, GKMatchDelegate {

    // MARK: - Public state used by views

    @Published var remainingSec: Int = 120
    @Published var roundDurationSec: Int = 120
    @Published var currentIndex: Int = 0
    @Published var rounds: [Int] = Array(0..<5)

    struct Target {
        let name: String
        let latitude: Double
        let longitude: Double
        let zoomHint: Double?
    }
    @Published var currentTarget: Target? = nil

    // Visual alert when peer guessed (30s clamp)
    @Published var showShockwave: Bool = false

    // Reveal gating
    @Published var isRevealed: Bool = false
    @Published var revealReason: String? = nil
    @Published var nextEnabled: Bool = false

    // Scoreboard (cumulative)
    @Published var scoreboard: [String:Int] = [:]

    // ---- Result data for map + leaderboard (read-only to views) ----
    @Published private(set) var resultGuesses: [String: Guess] = [:]  // playerID -> guess
    @Published private(set) var resultOrder: [String] = []            // sorted by delta score desc
    @Published private(set) var resultRegion: MKCoordinateRegion? = nil

    // MARK: - Types

    struct Guess {
        let coord: CLLocationCoordinate2D
        let distanceKm: Double
        let scoreDelta: Int
    }

    // MARK: - Private state

    private(set) var match: GKMatch!
    private var participants: [String] = []              // all IDs (local + remotes)

    private var guessedPlayers: Set<String> = []
    private var expiredPlayers: Set<String> = []
    private var nextReadyPlayers: Set<String> = []

    private var roundTimerTask: Task<Void, Never>? = nil

    private var roundPlan: [Target] = []
    private var seed: UInt64 = 0

    // per-round guesses (before reveal)
    private var roundGuesses: [String: Guess] = [:]      // playerID -> guess
    private var localID: String { GKLocalPlayer.local.gamePlayerID }

    private var isHost: Bool {
        guard !participants.isEmpty else { return false }
        return localID == participants.sorted().first
    }

    // MARK: - Public API

    func attach(match: GKMatch) {
        self.match = match
        self.match.delegate = self

        let remoteIDs = match.players.map { $0.gamePlayerID }
        participants = ([localID] + remoteIDs).sorted()
        // seed scoreboard
        for id in participants { if scoreboard[id] == nil { scoreboard[id] = 0 } }

        resetPerRoundState()
        buildRoundPlan(forceRebuild: false)
        startNextRound()
    }

    func setDeterministicSeed(_ value: UInt64) {
        seed = value
        buildRoundPlan(forceRebuild: true)
        // If starting or at first round, apply immediately
        if currentTarget == nil || currentIndex == 0 {
            startNextRound()
        }
    }

    /// External tick hook (kept for compatibility). The internal timer will also call this.
    func timerTick(to newValue: Int) {
        remainingSec = newValue
        if newValue <= 0 {
            // mark self expired if not guessed
            if !guessedPlayers.contains(localID) {
                expiredPlayers.insert(localID)
            }
            if !isRevealed { coordinatorTryReveal(reason: "timeout") }
        }
    }

    /// User confirmed a guess (map picker returns coord)
    func confirmGuess(_ coord: CLLocationCoordinate2D) {
        guard let tgt = currentTarget else { return }
        // compute distance & score
        let distanceKm = distanceKmBetween(tgtCoord: CLLocationCoordinate2D(latitude: tgt.latitude, longitude: tgt.longitude),
                                           guess: coord)
        let delta = scoreFor(distanceKm: distanceKm)
        roundGuesses[localID] = Guess(coord: coord, distanceKm: distanceKm, scoreDelta: delta)

        guessedPlayers.insert(localID)

        // Broadcast precise guess to peers + "someone guessed"
        send(.guessData, payload: ["lat":"\(coord.latitude)", "lon":"\(coord.longitude)"])
        send(.guessSubmitted)

        // Host may reveal if everyone guessed
        coordinatorTryReveal(reason: "allGuessedCheck")
    }

    func signalReadyForNextRound() {
        guard isRevealed else { return }
        nextReadyPlayers.insert(localID)
        send(.readyNext)
        coordinatorTryProceedNext()
    }

    // MARK: - Round lifecycle

    private func startNextRound() {
        guard !roundPlan.isEmpty else {
            // Hard fallback (shouldn’t happen once locations.json loads)
            currentTarget = Target(name: "No locations.json", latitude: 48.137154, longitude: 11.576124, zoomHint: 0.5)
            roundDurationSec = 120
            remainingSec = roundDurationSec
            startRoundTimer()
            return
        }
        let idx = min(currentIndex, roundPlan.count - 1)
        currentTarget = roundPlan[idx]
        roundDurationSec = 120
        remainingSec = roundDurationSec
        startRoundTimer()
    }

    private func resetPerRoundState() {
        guessedPlayers.removeAll()
        expiredPlayers.removeAll()
        nextReadyPlayers.removeAll()
        roundGuesses.removeAll()

        isRevealed = false
        revealReason = nil
        nextEnabled = false
        showShockwave = false

        stopRoundTimer()
    }

    private func enableResultPhase(reason: String) {
        // stop inputs / countdown
        stopRoundTimer()
        // build result visualization once; also update scoreboard
        buildResultVisualization()
        nextEnabled = true
    }

    private func advanceToNextRound() {
        stopRoundTimer()
        currentIndex += 1
        if currentIndex >= roundPlan.count {
            // TODO: present a final summary screen if desired
            currentIndex = roundPlan.count - 1
            return
        }
        resetPerRoundState()
        startNextRound()
    }

    // MARK: - Timer




    private func startRoundTimer() {
        roundTimerTask?.cancel()
        roundTimerTask = Task { @MainActor in
            while !Task.isCancelled && !self.isRevealed && self.remainingSec > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self.timerTick(to: max(0, self.remainingSec - 1))
            }
        }
    }

    private func stopRoundTimer() {
        roundTimerTask?.cancel()
        roundTimerTask = nil
    }

    // MARK: - Host coordination

    private func coordinatorTryReveal(reason: String) {
        guard isHost, !isRevealed else { return }
        let everyoneGuessed = guessedPlayers.count == participants.count
        let anyTimedOut = !expiredPlayers.isEmpty
        if everyoneGuessed {
            broadcastReveal(reason: "allGuessed")
        } else if anyTimedOut {
            broadcastReveal(reason: "timeout")
        }
    }

    private func broadcastReveal(reason: String) {
        isRevealed = true
        revealReason = reason
        send(.reveal, payload: ["reason":reason])
        enableResultPhase(reason: reason)
    }

    private func coordinatorTryProceedNext() {
        guard isHost, isRevealed else { return }
        if nextReadyPlayers.count == participants.count {
            send(.proceedNext)
            advanceToNextRound()
        }
    }

    // MARK: - Networking

    private enum Kind: String, Codable {
        case guessData       // payload: lat/lon
        case guessSubmitted
        case timeExpired
        case reveal
        case readyNext
        case proceedNext
    }
    private struct NetEvent: Codable {
        let kind: Kind
        let playerID: String
        let payload: [String:String]?
    }

    private func send(_ kind: Kind, payload: [String:String]? = nil, mode: GKMatch.SendDataMode = .reliable) {
        guard let match else { return }
        let ev = NetEvent(kind: kind, playerID: localID, payload: payload)
        if let data = try? JSONEncoder().encode(ev) {
            try? match.sendData(toAllPlayers: data, with: mode)
        }
    }

    func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        guard let ev = try? JSONDecoder().decode(NetEvent.self, from: data) else { return }

        switch ev.kind {
        case .guessData:
            guard let latS = ev.payload?["lat"], let lonS = ev.payload?["lon"],
                  let lat = Double(latS), let lon = Double(lonS),
                  let tgt = currentTarget else { break }
            let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            let distanceKm = distanceKmBetween(tgtCoord: CLLocationCoordinate2D(latitude: tgt.latitude, longitude: tgt.longitude), guess: coord)
            let delta = scoreFor(distanceKm: distanceKm)
            roundGuesses[ev.playerID] = Guess(coord: coord, distanceKm: distanceKm, scoreDelta: delta)

        case .guessSubmitted:
            // Peer guessed → clamp to 30 s and show the cue
            if remainingSec > 30 { remainingSec = 30 }
            guessedPlayers.insert(ev.playerID)
            triggerShockwave()
            coordinatorTryReveal(reason: "peerGuess")

        case .timeExpired:
            expiredPlayers.insert(ev.playerID)
            coordinatorTryReveal(reason: "peerTimeout")

        case .reveal:
            guard !isRevealed else { break }
            isRevealed = true
            revealReason = ev.payload?["reason"] ?? "peer"
            enableResultPhase(reason: revealReason ?? "peer")

        case .readyNext:
            nextReadyPlayers.insert(ev.playerID)
            coordinatorTryProceedNext()

        case .proceedNext:
            advanceToNextRound()
        }
    }

    func match(_ match: GKMatch, didFailWithError error: Error?) {
        #if DEBUG
        print("[SessionVM] Match error:", error?.localizedDescription ?? "unknown")
        #endif
    }

    // MARK: - Effects / scoring / distance

    private func triggerShockwave() {
        showShockwave = true
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.showShockwave = false }
    }

    private func distanceKmBetween(tgtCoord: CLLocationCoordinate2D, guess: CLLocationCoordinate2D) -> Double {
        let a = CLLocation(latitude: tgtCoord.latitude, longitude: tgtCoord.longitude)
        let b = CLLocation(latitude: guess.latitude, longitude: guess.longitude)
        return a.distance(from: b) / 1000.0
    }

    private func scoreFor(distanceKm: Double) -> Int {
        // Max 1000, minus 1 per km, clamped to >= 0 (your rule)
        return max(0, 1000 - Int(round(distanceKm)))
    }

    private func buildRoundPlan(forceRebuild: Bool) {
        if !forceRebuild && !roundPlan.isEmpty { return }
        let src = LocationsStore.load()
        guard !src.isEmpty else {
            #if DEBUG
            print("[SessionVM] locations.json not found or empty.")
            #endif
            roundPlan = []
            rounds = [0]
            return
        }
        let shuffled = src.shuffled(seed: seed == 0 ? 1 : seed)
        let count = min(5, shuffled.count)
        roundPlan = Array(shuffled.prefix(count)).map { x in
            Target(name: x.name, latitude: x.latitude, longitude: x.longitude, zoomHint: x.zoomHint)
        }
        rounds = Array(0..<max(1, roundPlan.count))
    }

    private func buildResultVisualization() {
        guard let tgt = currentTarget else { return }
        // If someone hasn't sent a guess, ensure an entry with 0 score / no line?
        // We'll only map what we have.
        resultGuesses = roundGuesses

        // Update cumulative scores
        for (pid, g) in resultGuesses {
            scoreboard[pid, default: 0] += g.scoreDelta
        }

        // Sort by best delta desc
        resultOrder = resultGuesses.keys.sorted {
            let a = resultGuesses[$0]?.scoreDelta ?? 0
            let b = resultGuesses[$1]?.scoreDelta ?? 0
            return a > b
        }

        // Compute region to show all points (target + guesses)
        var coords: [CLLocationCoordinate2D] = resultGuesses.values.map(\.coord)
        coords.append(CLLocationCoordinate2D(latitude: tgt.latitude, longitude: tgt.longitude))
        resultRegion = fitRegion(for: coords)
    }

    private func fitRegion(for coords: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard !coords.isEmpty else { return nil }
        var minLat =  90.0, maxLat = -90.0, minLon =  180.0, maxLon = -180.0
        for c in coords {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }
        let span = MKCoordinateSpan(latitudeDelta: max(0.02, (maxLat - minLat) * 1.6),
                                    longitudeDelta: max(0.02, (maxLon - minLon) * 1.6))
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat)/2.0,
                                            longitude: (minLon + maxLon)/2.0)
        return MKCoordinateRegion(center: center, span: span)
    }
}

// MARK: - Minimal locations loader + deterministic shuffle

struct LocationData: Decodable {
    let name: String
    let latitude: Double
    let longitude: Double
    let zoomHint: Double?
    enum CodingKeys: String, CodingKey { case name, latitude, longitude, zoomHint, lat, lon, lng, zoom }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        name = (try? c.decode(String.self, forKey: .name)) ?? "Unknown"
        let lat = (try? c.decode(Double.self, forKey: .latitude))
            ?? (try? c.decode(Double.self, forKey: .lat))
        let lon = (try? c.decode(Double.self, forKey: .longitude))
            ?? (try? c.decode(Double.self, forKey: .lon))
            ?? (try? c.decode(Double.self, forKey: .lng))
        if let lat, let lon { latitude = lat; longitude = lon } else {
            throw DecodingError.dataCorrupted(.init(codingPath: c.codingPath, debugDescription: "Missing lat/lon"))
        }
        zoomHint = (try? c.decode(Double.self, forKey: .zoomHint)) ?? (try? c.decode(Double.self, forKey: .zoom))
    }
}
enum LocationsStore {
    static func load() -> [LocationData] {
        guard let url = Bundle.main.url(forResource: "locations", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        let dec = JSONDecoder()
        if let arr = try? dec.decode([LocationData].self, from: data) { return arr }
        struct Wrapper: Decodable { let locations: [LocationData] }
        if let w = try? dec.decode(Wrapper.self, from: data) { return w.locations }
        return []
    }
}
struct LCG: RandomNumberGenerator { var state: UInt64; mutating func next() -> UInt64 { state = 6364136223846793005 &* state &+ 1; return state } }
extension Array {
    func shuffled(seed: UInt64) -> [Element] {
        var rng = LCG(state: seed == 0 ? 1 : seed)
        return self.shuffled(using: &rng)
    }
}
