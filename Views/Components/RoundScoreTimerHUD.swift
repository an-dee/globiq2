//
//  RoundScoreTimerHUD.swift
//  globiq
//
//  Created by Andreas Lidzba on 06.01.26.
//



import SwiftUI

/// Unified round/score/timer HUD for the preview.
/// Order: time (left) • round • score
struct RoundScoreTimerHUD: View {
    let currentIndex: Int
    let totalRounds: Int
    let totalScore: Int
    let remainingSec: Int

    var body: some View {
        HStack(spacing: 12) {
            // ⏱ Time (top-left)
            Label(TimeUtils.formatMMSS(remainingSec), systemImage: "timer")
                .labelStyle(.titleAndIcon)

            Divider().frame(height: 18)

            // 🏁 Round
            Label("Round \(currentIndex + 1)/\(totalRounds)", systemImage: "flag.checkered")
                .labelStyle(.titleAndIcon)

            Divider().frame(height: 18)

            // ⭐️ Score
            Label("Score \(totalScore)", systemImage: "star.circle.fill")
                .labelStyle(.titleAndIcon)
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().stroke(.secondary.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Time \(TimeUtils.formatMMSS(remainingSec)), Round \(currentIndex + 1) of \(totalRounds), Score \(totalScore)")
    }
}
