//
//  MatchSummaryView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI

struct MatchSummaryView: View {
    let rounds: [GameRound]
    let totalScore: Int
    let onPlayAgain: () -> Void
    
    var body: some View {
        NavigationStack {
            List {
                Section("Summary") {
                    HStack {
                        Text("Total score")
                        Spacer()
                        Text("\(totalScore)")
                            .font(.title2.weight(.bold))
                    }
                    Text("Rounds: \(rounds.count)")
                        .foregroundColor(.secondary)
                }
                
                Section("Per round") {
                    ForEach(Array(rounds.enumerated()), id: \.offset) { idx, r in
                        HStack {
                            Text("Round \(idx + 1): \(r.target.name)")
                            Spacer()
                            let d = r.distanceKm ?? 0
                            let s = r.score ?? 0
                            Text("\(GeoUtils.formatKm(d)) • \(s) pts")
                                .font(.callout.monospaced())
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Match Finished")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onPlayAgain()
                    } label: {
                        Label("Play Again", systemImage: "arrow.clockwise")
                    }
                }
            }
        }
    }
}

