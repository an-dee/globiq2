
//
//  MultiplayerSessionView.swift
//

import SwiftUI
import GameKit
import MapKit
import CoreLocation

struct MultiplayerSessionView: View {

    @Environment(\.dismiss) private var dismiss

    let match: GKMatch
    let roomCode: String?        // <-- REQUIRED (no default value)

    @StateObject private var vm = MultiplayerSessionViewModel()

    // Hide/show GC access-point
    @State private var prevAccessPointActive = GKAccessPoint.shared.isActive

    // Prevent multiple attaches on reappear
    @State private var didAttach = false

    // Visual feedback pills
    @State private var showGuessAccepted = false
    @State private var showWaitingOthers = false

    // (Optional) local store needed earlier in dev; kept here if your VM still uses it
    struct LocationData: Decodable {
        let name: String
        let latitude: Double
        let longitude: Double
        let zoomHint: Double?

        enum CodingKeys: String, CodingKey {
            case name, latitude, longitude, zoomHint
            // common aliases
            case lat, lon, lng, zoom
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = (try? c.decode(String.self, forKey: .name)) ?? "Unknown"
            if let lat = try? c.decode(Double.self, forKey: .latitude) {
                latitude = lat
            } else { throw DecodingError.dataCorrupted(.init(codingPath: c.codingPath, debugDescription: "No latitude")) }
            if let lon = try? c.decode(Double.self, forKey: .longitude) {
                longitude = lon
            } else { throw DecodingError.dataCorrupted(.init(codingPath: c.codingPath, debugDescription: "No longitude")) }
            zoomHint = (try? c.decode(Double.self, forKey: .zoomHint)) ?? (try? c.decode(Double.self, forKey: .zoom))
        }
    }

    enum LocationsStore {
        static func load() -> [LocationData] {
            guard let url = Bundle.main.url(forResource: "locations", withExtension: "json"),
                  let data = try? Data(contentsOf: url) else {
                #if DEBUG
                print("[Locations] locations.json not found or unreadable.")
                #endif
                return []
            }
            let dec = JSONDecoder()
            // Try flat array
            if let arr = try? dec.decode([LocationData].self, from: data) {
                #if DEBUG
                print("[Locations] loaded \(arr.count) locations (flat).")
                #endif
                return arr
            }
            // Try { "locations": [...] }
            struct Wrapper: Decodable { let locations: [LocationData] }
            if let wrap = try? dec.decode(Wrapper.self, from: data) {
                #if DEBUG
                print("[Locations] loaded \(wrap.locations.count) locations (wrapped).")
                #endif
                return wrap.locations
            }
            #if DEBUG
            print("[Locations] decode failed; check JSON structure.")
            #endif
            return []
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let target = vm.currentTarget {
                // ---------- Guessing / gameplay ----------
                SplitGuessingView(
                    location: Location(
                        name: target.name,
                        latitude: target.latitude,
                        longitude: target.longitude,
                        zoomHint: target.zoomHint ?? 0.5
                    ),
                    remainingSec: vm.remainingSec,
                    durationSec: vm.roundDurationSec,
                    
                    showsMapControls: true
                ) { picked in
                    // Send to VM
                    vm.confirmGuess(picked)

                    // Visual: show “Guess submitted” briefly
                    showGuessAccepted = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { showGuessAccepted = false }

                    // If SplitGuessingView expects an optional result to render inline, return nil because VM handles scoring.
                    return nil
                }
                .id(vm.currentIndex)

                // ---------- HUD overlay ----------
                .overlay(alignment: .topLeading) {
                    VStack(spacing: 6) {
                        RoundScoreTimerHUD(
                            currentIndex: vm.currentIndex,
                            totalRounds: vm.rounds.count,
                            totalScore: myTotalScore,
                            remainingSec: vm.remainingSec
                        )
                        .padding(.leading, 12)
                        .padding(.top, 8)

                        GeometryReader { g in
                            FancyCountdownBar(
                                remainingSec: vm.remainingSec,
                                durationSec: vm.roundDurationSec,
                                height: 12,
                                tickEvery: 15,
                                // 🔔 pulse briefly when a peer submits (time clamps to 30 s)
                                pulse: vm.showShockwave
                            )
                            .frame(width: g.size.width * 0.6)               // 60%
                            .frame(maxWidth: .infinity, alignment: .center) // centered
                        }
                        .frame(height: 22)
                        .padding(.horizontal, 12)
                    }
                }

                // ---------- Result overlay (map + leaderboard + Next) ----------
                if vm.isRevealed {
                    ResultOverlayView(
                        vm: vm,
                        onTappedNext: {
                            // Visual: “Waiting for others…” pill
                            showWaitingOthers = true
                            // Optional safety clear if host never proceeds within 20 s
                            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                showWaitingOthers = false
                            }
                        }
                    )
                    .padding(.top, 72) // leave space for TopLogoBar
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
                }
            } else {
                // Waiting / no target yet
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Waiting for the next round…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 24)
            }
        }
        // Hide stock nav bar; we render our own header
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)

        // ---------- Full‑screen peer cue + shockwave ----------
        .overlay {
            if vm.showShockwave {
                // Thin, progress-bar-like top strip
                PeerMoveStrip()
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(1000)

                // Rings + dim
                GuessShockwaveOverlay()
                    .transition(.opacity)
                    .allowsHitTesting(false)
                    .zIndex(999)
            }
        }

        // “Guess submitted” pill (I)
        .overlay(alignment: Alignment.top) {
            if showGuessAccepted {
                GuessAcceptedToast()
                    .padding(.top, 80) // below your TopLogoBar
                    .transition(AnyTransition.opacity)
                    .zIndex(1000)
            }
        }

        // “Waiting for others…” pill (I after Next)
        .overlay(alignment: Alignment.top) {
            if showWaitingOthers {
                WaitingOthersToast()
                    .padding(.top, 80)
                    .transition(AnyTransition.opacity)
                    .zIndex(1000)
            }
        }

        // Extra banner copy (optional; keep if you like)
        .overlay(alignment: .top) {
            if vm.showShockwave {
                Text("A player has guessed — 30 seconds left!")
                    .font(.footnote.weight(.bold))
                    .padding(10)
                    .background(Capsule().fill(.thinMaterial))
                    .overlay(Capsule().stroke(.white.opacity(0.18)))
                    .padding(.top, 80)
                    .transition(.opacity)
                    .zIndex(1000)
            }
        }

        // Top logo bar (like singleplayer)
        .safeAreaInset(edge: .top) {
            TopLogoBar(modeLabel: "multiplayer") {
                dismiss()
            }
        }

        // Attach once; seed deterministic order by room code
        .onAppear {
            // Hide Game Center access‑point (prevents covering back/timer)
            prevAccessPointActive = GKAccessPoint.shared.isActive
            GKAccessPoint.shared.isActive = false

            guard !didAttach else { return }

            // 1) Seed first (so both devices build the same round plan from locations.json)
            if let code = roomCode, !code.isEmpty {
                let seedValue = UInt64(playerGroup(from: code))   // from Services/RoomCode.swift
                vm.setDeterministicSeed(seedValue)
            }

            // 2) Then attach the match (VM will build/apply round 1 and start the round timer)
            vm.attach(match: match)

            didAttach = true
        }
        .onDisappear {
            // Restore access-point state
            GKAccessPoint.shared.isActive = prevAccessPointActive
        }
        
        // Clear “Waiting for others…” pill when a new round starts
        .onChange(of: vm.currentIndex) { _, _ in
            showWaitingOthers = false
        }

        // Clear when we leave the result overlay (host proceeded)
        .onChange(of: vm.isRevealed) { _, revealed in
            if revealed == false { showWaitingOthers = false }
        }


        // Keep a clear title for large-screen contexts (not shown due to toolbar hidden)
        .navigationTitle("Session")
        .navigationBarTitleDisplayMode(.inline)
        .tint(.primary)
    }

    // MARK: - Helpers

    private var myTotalScore: Int {
        let id = GKLocalPlayer.local.gamePlayerID
        return vm.scoreboard[id] ?? 0
    }
}

// MARK: - Shockwave overlay (30s cut alert)
private struct GuessShockwaveOverlay: View {
    @State private var anim = false
    var body: some View {
        ZStack {
            // Dim the background slightly
            Color.black.opacity(0.20)
                .ignoresSafeArea()
                .transition(.opacity)

            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height)
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(lineWidth: 6)
                        .fill(
                            LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.0)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: anim ? size * 0.9 : 40,
                               height: anim ? size * 0.9 : 40)
                        .opacity(anim ? 0.0 : 1.0)
                        .scaleEffect(anim ? 1.0 : CGFloat(0.2 + 0.2 * Double(i)))
                        .animation(.easeOut(duration: 1.0).delay(0.08 * Double(i)), value: anim)
                }
            }

            VStack {
                Text("A player has guessed — 30 seconds left!")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(.thinMaterial))
                    .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.3), radius: 6, y: 4)
                Spacer().frame(height: 24)
            }
        }
        .onAppear { anim = true }
    }
}

// MARK: - Thin peer cue (progress-bar-like strip)
private struct PeerMoveStrip: View {
    @State private var anim = false
    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(Color.orange.opacity(0.15)).frame(height: 6)
            Rectangle()
                .fill(Color.orange)
                .frame(width: anim ? 240 : 40, height: 6)
                .animation(.easeOut(duration: 0.9), value: anim)
        }
        .onAppear { anim = true }
        .overlay(
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill").foregroundStyle(.orange)
                Text("A player has guessed — 30 seconds left")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.orange)
                Spacer()
            }
            .padding(.horizontal, 12)
        )
        .background(.thinMaterial)
    }
}

// MARK: - Result Overlay (map + leaderboard + Next)
private struct ResultOverlayView: View {
    @ObservedObject var vm: MultiplayerSessionViewModel
    var onTappedNext: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            // MAP
            ResultMap(vm: vm)
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.1), lineWidth: 1))

            // LEADERBOARD
            RoundLeaderboard(vm: vm)

            // NEXT
            HStack {
                Button {
                    onTappedNext()               // visual pill in parent
                    vm.signalReadyForNextRound() // networking to host
                } label: {
                    Label("Next round", systemImage: "arrow.right.circle.fill")
                        .font(.headline)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!vm.nextEnabled)

                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.10), lineWidth: 1))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 8)
        )
        .padding(.horizontal, 16)
    }
}

private struct ResultMap: View {
    @ObservedObject var vm: MultiplayerSessionViewModel

    var body: some View {
        if let region = vm.resultRegion, let tgt = vm.currentTarget {
            let targetCoord = CLLocationCoordinate2D(latitude: tgt.latitude, longitude: tgt.longitude)
            Map(initialPosition: MapCameraPosition.region(region)) {
                // Target pin
                Annotation("Target", coordinate: targetCoord) {
                    ZStack {
                        Circle().fill(Color.red).frame(width: 14, height: 14)
                        Circle().stroke(.white, lineWidth: 2).frame(width: 18, height: 18)
                    }
                }
                // Guess pins + lines
                ForEach(Array(vm.resultGuesses.keys), id: \.self) { pid in
                    if let g = vm.resultGuesses[pid] {
                        let coords = [g.coord, targetCoord]
                        MapPolyline(coordinates: coords)
                            .stroke(Color.orange.opacity(0.8), lineWidth: 3)

                        Annotation(pid == GKLocalPlayer.local.gamePlayerID ? "You" : "P",
                                   coordinate: g.coord) {
                            ZStack {
                                Circle().fill(Color.blue).frame(width: 12, height: 12)
                                Circle().stroke(.white, lineWidth: 2).frame(width: 16, height: 16)
                            }
                        }
                    }
                }
            }
        } else {
            ZStack {
                Color.clear
                ProgressView("Preparing map…").padding()
            }
        }
    }
}

private struct RoundLeaderboard: View {
    @ObservedObject var vm: MultiplayerSessionViewModel
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Round results")
                .font(.headline.weight(.semibold))

            ForEach(vm.resultOrder, id: \.self) { pid in
                let name = pid == GKLocalPlayer.local.gamePlayerID ? "You"
                          : (vm.resultGuesses[pid] != nil ? "Player" : "—")
                let delta = vm.resultGuesses[pid]?.scoreDelta ?? 0
                let total = vm.scoreboard[pid] ?? 0
                HStack {
                    Text(name)
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Big-ass numbers style
                    Text("+\(delta)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(delta > 0 ? .green : .secondary)

                    Text("•")
                        .foregroundStyle(.secondary)

                    Text("\(total)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(.primary)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
        }
    }
}

// MARK: - Small overlays (pills)
private struct GuessAcceptedToast: View {
    @State private var anim = false
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text("Guess submitted").font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(.thinMaterial))
        .overlay(Capsule().stroke(.white.opacity(0.18)))
        .opacity(anim ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.2)) { anim = true } }
    }
}

private struct WaitingOthersToast: View {
    @State private var anim = false
    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Waiting for others…").font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(.thinMaterial))
        .overlay(Capsule().stroke(.white.opacity(0.18)))
        .opacity(anim ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.2)) { anim = true } }
    }
}
