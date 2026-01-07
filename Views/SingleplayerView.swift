//
//  SingleplayerView.swift
//

import SwiftUI
import CoreLocation
import MapKit

struct SingleplayerView: View {
    @StateObject private var model = SingleplayerViewModel()
    @State private var didStart = false

    // Ultra-compact header height (reduce to 30/28 if you want it tighter)
    private let headerHeight: CGFloat = 20

    var body: some View {
        ZStack(alignment: .top) {
            // 1) Unified light background across the whole screen
            AppLightBackgroundView()

            // 2) Content
            Group {
                if let round = model.currentRound {
                    SplitGuessingView(
                        location: model.currentLocation ?? round.target,
                        remainingSec: model.remainingSec,
                        durationSec: model.roundDurationSec,
                        showsMapControls: true,
                        onConfirm: { picked in
                            model.confirmGuess(picked)
                        },
                        onNext: {
                            model.nextRoundOrFinish()
                        }
                    )
                    .id(model.currentIndex)
                    // HUD overlay (unchanged)
                    .overlay(alignment: .topLeading) {
                        VStack(spacing: 6) {
                            RoundScoreTimerHUD(
                                currentIndex: model.currentIndex,
                                totalRounds: model.rounds.count,
                                totalScore: model.totalScore,
                                remainingSec: model.remainingSec
                            )
                            .padding(.leading, 12)
                            .padding(.top, headerHeight) // was 8; slightly tighter
                            .transition(.opacity)

                            GeometryReader { g in
                                FancyCountdownBar(
                                    remainingSec: model.remainingSec,
                                    durationSec: model.roundDurationSec,
                                    height: 12,
                                    tickEvery: 15
                                )
                                .frame(width: g.size.width * 0.6)
                                .frame(maxWidth: .infinity, alignment: .center)
                            }
                            .frame(height: 22)
                            .padding(.horizontal, 12)
                        }
                    }

                } else if let error = model.loadErrorMessage {
                    VStack(spacing: 16) {
                        Text("Error").font(.title2.bold())
                        Text(error).font(.body)
                        Button("Retry") { model.startMatch() }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding()
                } else {
                    ProgressView("Loading…")
                }
            }
            // Leave only the minimal space for the compact header
            .padding(.top, headerHeight)

            // 3) Compact header row (back + globiq logo sized like the arrow + mode)
            HeaderBar(height: headerHeight)
        }
        .onAppear {
            if !didStart {
                model.startMatch()
                didStart = true
            }
        }
        .onChange(of: model.remainingSec) { newValue in
            NotificationCenter.default.post(
                name: .globiqOverlayTimerUpdate,
                object: nil,
                userInfo: ["remainingSec": newValue, "durationSec": model.roundDurationSec]
            )
        }
        .onChange(of: model.currentIndex) { _ in
            NotificationCenter.default.post(
                name: .globiqOverlayTimerUpdate,
                object: nil,
                userInfo: ["remainingSec": model.remainingSec, "durationSec": model.roundDurationSec]
            )
        }

        // We render our own header; hide default back button.
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)

        // Keep the nav bar clear and let iOS choose dark status text (time/Wi-Fi/battery) on light bg.
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(.clear, for: .navigationBar)
        // .toolbarColorScheme(.automatic, for: .navigationBar) // dark status items on light bg
        .tint(.primary) // chevron/buttons adapt to light bg
    }
}

// MARK: - Unified light background
private struct AppLightBackgroundView: View {
    var body: some View {
        // A clean, modern light backdrop (no heavy motion).
        LinearGradient(
            colors: [
                Color(white: 0.96), // soft light
                Color(white: 0.8)  // slightly darker light
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

// MARK: - Compact header (light background) with logo same size as arrow
private struct HeaderBar: View {
    var height: CGFloat
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotate = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Same light background as the rest (so header blends in)
            LinearGradient(
                colors: [
                    Color(white: 0.96),
                    Color(white: 0.93)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .frame(height: height)
            .ignoresSafeArea(edges: .top)

            HStack(spacing: 8) {
                // Back button — compact 28pt circle
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.black.opacity(0.75))
                        .frame(width: 28, height: 28)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)

                // Animated "globiq" logo sized like the arrow (14pt glyph height)
                ZStack {
                    AngularGradient(
                        colors: [.cyan, .blue, .indigo, .purple, .mint, .cyan],
                        center: .center
                    )
                    .rotationEffect(.degrees(rotate ? 360 : 0))
                    .animation(
                        reduceMotion ? nil :
                        .linear(duration: 28).repeatForever(autoreverses: false),
                        value: rotate
                    )
                    .mask(
                        Text("globiq")
                            .font(.system(size: 14, weight: .black)) // match arrow glyph size
                            .tracking(0.4)
                    )
                }
                .shadow(color: .black.opacity(0.10), radius: 1, y: 1)

                // Mode label — compact and readable on light background
                Text("· singleplayer")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer()
            }
            .padding(.horizontal, 12)
        }
        .frame(height: height)
        .onAppear { rotate = true }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Back, globiq singleplayer")
    }
}
