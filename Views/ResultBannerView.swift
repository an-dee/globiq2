//
//  ResultBannerView.swift
//  globiq
//
//  Created by Andreas Lidzba on 05.01.26.
//


//
//  ResultBannerView.swift
//

import SwiftUI

struct ResultBannerView: View {
    let distanceKm: Double
    let score: Int
    let onNext: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Distance + score
            VStack(alignment: .leading, spacing: 4) {
                Label("\(String(format: "%.1f", distanceKm)) km away", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    .font(.headline)
                Text("Score +\(score)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onNext) {
                Label("Next", systemImage: "arrow.right.circle.fill")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.thinMaterial, in: Capsule())
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.12), radius: 18, y: 6)
        // Keep the banner compact and non-obtrusive
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }
}
