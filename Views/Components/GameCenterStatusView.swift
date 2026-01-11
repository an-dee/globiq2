//
//  GameCenterStatusView.swift
//  globiq
//
//  Created by Andreas Lidzba on 07.01.26.
//



import SwiftUI
import GameKit

struct GameCenterStatusView: View {
    private var isAuthenticated: Bool {
        GKLocalPlayer.local.isAuthenticated
    }
    private var displayName: String {
        GKLocalPlayer.local.displayName
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isAuthenticated ? .green : .secondary)

            if isAuthenticated {
                Text("Signed in as ")
                    .foregroundStyle(.secondary)
                Text(displayName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Text("Game Center not signed in")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.thinMaterial, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isAuthenticated ? "Game Center signed in" : "Game Center not signed in")
    }
}
