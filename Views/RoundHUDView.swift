//
//  RoundHUDView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI

struct RoundHUDView: View {
    let currentIndex: Int
    let totalRounds: Int
    let totalScore: Int
    
    var body: some View {
        HStack(spacing: 12) {
            Label("Round \(currentIndex + 1)/\(totalRounds)", systemImage: "flag.checkered")
                .labelStyle(.titleAndIcon)
            Divider().frame(height: 18)
            Label("Score \(totalScore)", systemImage: "star.circle.fill")
                .labelStyle(.titleAndIcon)
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .shadow(radius: 1)
        .padding(.top, 8)
    }
}


