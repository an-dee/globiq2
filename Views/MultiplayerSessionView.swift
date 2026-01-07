//
//  MultiplayerSessionView.swift
//

import SwiftUI
import GameKit
import MapKit
import CoreLocation

struct MultiplayerSessionView: View {
    let match: GKMatch
    
    @StateObject private var vm = MultiplayerSessionViewModel()
    
    // Prevent multiple attaches on reappear
    @State private var didAttach = false
    
    var body: some View {
        ZStack {
            if let target = vm.currentTarget {
                // ---------- Split preview & guessing ----------
                SplitGuessingView(
                    location: Location(
                        name: target.name,
                        latitude: target.latitude,
                        longitude: target.longitude,
                        zoomHint: target.zoomHint
                    ),
                    remainingSec: vm.remainingSec,
                    durationSec: vm.roundDurationSec,
                    showsMapControls: true
                ) { picked in
                    // Multiplayer confirm goes straight to VM;
                    // if you want a per-round result sheet, call it here and present.
                    vm.confirmGuess(picked)
                }
                .overlay(alignment: .topLeading) {
                   // Top HUD (timer chip + centered fancy bar @ 60%)
                   VStack(spacing: 6) {
                   
                       RoundScoreTimerHUD(
                           currentIndex: vm.currentIndex,
                           totalRounds: vm.rounds.count,
                           totalScore: myTotalScore,
                           remainingSec: vm.remainingSec
                       )
                       .padding(.leading, 12)
                       .padding(.top, 8)

                        // Centered fancy bar, capped at 60% width
                        GeometryReader { g in
                            FancyCountdownBar(
                                remainingSec: vm.remainingSec,
                                durationSec: vm.roundDurationSec,
                                height: 12,
                                tickEvery: 15
                            )
                            .frame(width: g.size.width * 0.6)                // 60%
                            .frame(maxWidth: .infinity, alignment: .center)  // centered
                        }
                        .frame(height: 22)
                        .padding(.horizontal, 12)
                    }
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
        .onAppear {
            // Attach once to avoid duplicate listeners / timers
            if !didAttach {
                vm.attach(match: match)
                didAttach = true
            }
        }
        // Keep fullscreen Look Around overlay in sync (same as Singleplayer)
        .onChange(of: vm.remainingSec) { _, newValue in
            NotificationCenter.default.post(
                name: .globiqOverlayTimerUpdate,
                object: nil,
                userInfo: ["remainingSec": newValue, "durationSec": vm.roundDurationSec]
            )
        }
        
        .navigationTitle("Session")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    // MARK: - Helpers
    
    private var myTotalScore: Int {
        let id = GKLocalPlayer.local.gamePlayerID
        return vm.scoreboard[id] ?? 0
    }
}

