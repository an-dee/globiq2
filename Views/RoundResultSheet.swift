//
//  RoundResultSheet.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//


import SwiftUI

/// Shared result sheet used by Singleplayer and Multiplayer.
/// Shows distance, score, and a button to continue/finish.
public struct RoundResultSheet__deprecated: View {
    public let distanceKm: Double
    public let score: Int
    public let currentIndex: Int
    public let totalRounds: Int
    public let onClose: () -> Void
    
    public init(
        distanceKm: Double,
        score: Int,
        currentIndex: Int,
        totalRounds: Int,
        onClose: @escaping () -> Void
    ) {
        self.distanceKm = distanceKm
        self.score = score
        self.currentIndex = currentIndex
        self.totalRounds = totalRounds
        self.onClose = onClose
    }
    
    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "target")
                    .font(.system(size: 44))
                    .foregroundColor(.blue)
                
                Text("Distance")
                    .font(.title2.bold())
                Text(GeoUtils.formatKm(distanceKm))
                    .font(.largeTitle.weight(.semibold))
                
                Text("Score")
                    .font(.title2.bold())
                    .padding(.top, 6)
                Text("\(score) pts")
                    .font(.largeTitle.weight(.semibold))
                
                Text("Round \(currentIndex + 1) of \(totalRounds)")
                    .foregroundColor(.secondary)
                    .padding(.top, 8)
                
                Spacer()
                
                Button(action: { onClose() }) {
                    Text(currentIndex + 1 < totalRounds ? "Next Round" : "Finish")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding()
            .navigationTitle("Your Guess")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}
