//
//  SingleplayerView.swift
//

import SwiftUI
import CoreLocation
import MapKit

struct SingleplayerView: View {

    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = SingleplayerViewModel()
    @State private var didStart = false
    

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

                        // ✅ End singleplayer round immediately on confirm
                        onConfirm: { picked in
                            let result = model.confirmGuess(picked)
                            // model.nextRoundOrFinish()
                            return result
                        },

                        // Still keep Next action (e.g., if a UI button exists)
                        onNext: {
                            model.nextRoundOrFinish()
                        }
                    )
                    .id(model.currentIndex)
                    // HUD overlay (unchanged, just slight top spacing)
                    .overlay(alignment: .topLeading) {
                        VStack(spacing: 6) {
                            RoundScoreTimerHUD(
                                currentIndex: model.currentIndex,
                                totalRounds: model.rounds.count,
                                totalScore: model.totalScore,
                                remainingSec: model.remainingSec
                            )
                            .padding(.leading, 12)
                            .padding(.top, 8) // compact spacing under the custom top bar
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
        }
        .onAppear {
            if !didStart {
                model.startMatch()
                didStart = true
            }
        }

        // We render our own header; hide the default nav bar to remove extra white area.
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)

        // Compact custom top bar inserted above content (only uses necessary height).
        .safeAreaInset(edge: .top) {
            TopLogoBar(modeLabel: "singleplayer") {
                dismiss()
            }
        }

        // ✅ Full-screen summary after 5 rounds
        .fullScreenCover(isPresented: $model.matchFinished) {
            EndOfMatchSummaryView(
                totalScore: model.totalScore,
                roundsPlayed: model.rounds.count
            ) {
                // OK -> return to the main menu (pop the view)
                dismiss()
            }
        }
        

        .sheet(isPresented: $model.showResultSheet) {
            if let r = model.lastResult {
                RoundResultSheetView(
                    roundIndex: model.currentIndex + 1,
                    totalRounds: model.rounds.count,
                    target: r.target,
                    guess: r.guess,
                    distanceKm: r.distanceKm,
                    score: r.score,
                    cumulativeTotal: model.totalScore,       // 👈 add this
                    onContinue: { model.continueAfterResult() }
                )
            }
        }


        // Keep buttons tinted appropriately on the light background.
        .tint(.primary)
    }
}



// MARK: - Unified light background
private struct AppLightBackgroundView: View {
    var body: some View {
        // A clean, modern light backdrop (no heavy motion).
        LinearGradient(
            colors: [
                Color(white: 0.96), // soft light
                Color(white: 0.8)   // slightly darker light
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

// MARK: - End-of-match summary (inline, modern, returns to menu on OK)
private struct EndOfMatchSummaryView: View {
    let totalScore: Int
    let roundsPlayed: Int
    var onDone: () -> Void
    
    

    private var averageScore: Int {
        guard roundsPlayed > 0 else { return 0 }
        return Int((Double(totalScore) / Double(roundsPlayed)).rounded())
    }

    var body: some View {
        ZStack {
            // Soft vibrant backdrop
            LinearGradient(
                colors: [Color(white: 0.96), Color(white: 0.90)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            AngularGradient(colors: [.cyan.opacity(0.35), .indigo.opacity(0.35),
                                     .purple.opacity(0.35), .mint.opacity(0.35),
                                     .cyan.opacity(0.35)],
                            center: .center)
                .blur(radius: 80)
                .scaleEffect(1.2)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    ModernGradientLogo(size: 36)
                    Text("Game Summary")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)

                    // Total
                    summaryCard {
                        VStack(spacing: 6) {
                            Text("Total Score")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text("\(totalScore)")
                                .font(.system(size: 42, weight: .black, design: .rounded))
                                .foregroundStyle(.primary)
                            Text("\(roundsPlayed) rounds")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 20)
                    }


                    FunFactChipsCard(totalScore: totalScore, roundsPlayed: roundsPlayed)

                    // OK button
                    Button(action: onDone) {
                        Text("OK")
                            .font(.headline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(.white)
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 18)
                .padding(.top, 28)
                .padding(.bottom, 24)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Game Summary with total and average score")
    }

    // MARK: small helpers
    @ViewBuilder
    private func summaryCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.10), radius: 10, y: 8)
            content()
        }
        .frame(maxWidth: .infinity)
    }
    
    
    @ViewBuilder
    private func iconCircle(_ systemName: String, tint: Color) -> some View {
        ZStack {
            Circle().fill(tint.gradient.opacity(0.20))
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: 42, height: 42)
    }
}



// MARK: - Inline round result sheet (interactive map + fit both pins + line + modern triple metrics)
private struct RoundResultSheetView: View {
    let roundIndex: Int
    let totalRounds: Int
    let target: Location
    let guess: CLLocationCoordinate2D
    let distanceKm: Double
    let score: Int
    let cumulativeTotal: Int
    var onContinue: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cameraPosition: MapCameraPosition = .automatic

    var body: some View {
        // No Close/Cancel toolbar anymore — the ONLY exit is “Next Round”/“Finish”
        NavigationStack {
            VStack(spacing: 16) {
                // INTERACTIVE MAP: pan + zoom enabled; always shows both pins plus a gradient line
                Map(position: $cameraPosition, interactionModes: .all) {
                    // Fancy gradient line between guess and destination
                    MapPolyline(coordinates: [guess, target.coordinate])
                        .stroke(
                            LinearGradient(
                                colors: [.blue.opacity(0.9), .purple.opacity(0.9)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            lineWidth: 4
                        )

                    // Destination pin
                    Annotation("Destination", coordinate: target.coordinate) {
                        ZStack {
                            Circle().fill(Color.red.opacity(0.95)).frame(width: 18, height: 18)
                            Circle().stroke(.white, lineWidth: 2).frame(width: 22, height: 22)
                        }
                        .accessibilityLabel("Destination")
                    }

                    // Your guess pin
                    Annotation("Your guess", coordinate: guess) {
                        ZStack {
                            Circle().fill(Color.blue.opacity(0.95)).frame(width: 18, height: 18)
                            Circle().stroke(.white, lineWidth: 2).frame(width: 22, height: 22)
                        }
                        .accessibilityLabel("Your guess")
                    }
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .onAppear {
                    cameraPosition = .region(regionThatFitsPins(a: target.coordinate, b: guess))
                }
                // Quick map helpers: fit pins & recenter to Europe
                .overlay(alignment: .topTrailing) {
                    HStack(spacing: 8) {
                        Button {
                            withAnimation(.easeInOut) {
                                cameraPosition = .region(regionThatFitsPins(a: target.coordinate, b: guess))
                            }
                        } label: {
                            Label("Fit pins", systemImage: "scope")
                                .labelStyle(.iconOnly)
                                .padding(8)
                                .background(.thinMaterial, in: Capsule())
                        }

                        Button {
                            withAnimation(.easeInOut) {
                                cameraPosition = .camera(
                                    MapCamera(centerCoordinate: .init(latitude: 54.5260, longitude: 15.2551),
                                              distance: UIDevice.current.userInterfaceIdiom == .pad ? 2_200_000 : 2_600_000)
                                )
                            }
                        } label: {
                            Label("Europe", systemImage: "globe.europe.africa")
                                .labelStyle(.iconOnly)
                                .padding(8)
                                .background(.thinMaterial, in: Capsule())
                        }
                    }
                    .padding(10)
                }



                BanMetricsColumn(
                    thisRound: score,
                    distanceKm: distanceKm,
                    totalSoFar: cumulativeTotal
                )

                Spacer(minLength: 8)

                Button {
                    onContinue()
                    dismiss() // sheet closes; view model advances to next round or finish
                } label: {
                    Text(roundIndex >= totalRounds ? "Finish" : "Next Round")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)
                }
            }
            .padding(16)
            .navigationTitle("Round \(roundIndex) of \(totalRounds)")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)   // ensure no back/close affordance
            .toolbar(.hidden, for: .navigationBar) // hide the nav bar entirely
        }
    }

    // Fit a region so both coordinates are visible (with margin).
    private func regionThatFitsPins(a: CLLocationCoordinate2D, b: CLLocationCoordinate2D) -> MKCoordinateRegion {
        let minLat = min(a.latitude, b.latitude)
        let maxLat = max(a.latitude, b.latitude)
        let minLon = min(a.longitude, b.longitude)
        let maxLon = max(a.longitude, b.longitude)

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0,
            longitude: (minLon + maxLon) / 2.0
        )

        // Span with padding; enforce minimums so near-identical pins still show context
        let latPad = max(0.6 * (maxLat - minLat), 0.3)
        let lonPad = max(0.6 * (maxLon - minLon), 0.45)

        let span = MKCoordinateSpan(
            latitudeDelta: (maxLat - minLat) + latPad,
            longitudeDelta: (maxLon - minLon) + lonPad
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}




// MARK: - BAN (Big Ass Number) styled metrics — VERTICAL STACK
private struct BanMetricsColumn: View {
    let thisRound: Int
    let distanceKm: Double
    let totalSoFar: Int

    var body: some View {
        VStack(spacing: 12) {
            BanMetricCard(
                title: "This Round",
                valueText: "\(thisRound)",
                suffixText: "pts",
                gradient: LinearGradient(colors: [Color.indigo, Color.purple],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            BanMetricCard(
                title: "Distance",
                valueText: formatKm(distanceKm),
                suffixText: "km",
                gradient: LinearGradient(colors: [Color.mint, Color.cyan],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            BanMetricCard(
                title: "Total so far",
                valueText: "\(totalSoFar)",
                suffixText: "pts",
                gradient: LinearGradient(colors: [Color.orange, Color.pink],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)
            )
        }
    }

    private func formatKm(_ d: Double) -> String {
        String(format: "%.1f", (d * 10).rounded() / 10) // 1 decimal
    }
}

// MARK: - Single gradient tile with title + BAN number (updated for single-line fit)
private struct BanMetricCard: View {
    let title: String
    let valueText: String
    let suffixText: String
    let gradient: LinearGradient

    // Tweak sizes here (slightly larger works fine in vertical layout)
    private var banSize: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 38 : 34
    }
    private let titleSize: CGFloat  = 12
    private let suffixSize: CGFloat = 14

    var body: some View {
        ZStack {
            // Gradient tile + glass overlay + subtle border/shadow
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(gradient)
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .blendMode(.overlay)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.08), radius: 8, y: 6)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)

                // BAN number with glossy highlight and aligned unit
                BigAssNumber(
                    value: valueText,
                    suffix: suffixText,
                    size: banSize
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .frame(maxWidth: .infinity, minHeight: 74)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) \(valueText) \(suffixText)")
    }
}



// MARK: - Compact fun fact card with single-line chips
private struct FunFactChipsCard: View {
    let totalScore: Int
    let roundsPlayed: Int

    // Tune if you ever change scoring rules (currently max 1000 / round)
    private let maxPerRound: Int = 1000

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.08), radius: 8, y: 6)

            VStack(alignment: .leading, spacing: 10) {
                Text("Fun Fact")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)

                // Chips stacked vertically; each chip is single-line
                factChip(
                    icon: "percent",
                    title: "Accuracy",
                    value: "\(accuracyPercentString) %",
                    tint: .indigo
                )

                factChip(
                    icon: "ruler.fill",
                    title: "Total miss",
                    value: "≈ \(formattedKm(approxTotalMissKm)) km",
                    tint: .mint
                )

                factChip(
                    icon: "globe.europe.africa",
                    title: "Similar to",
                    value: closeEquivalenceLabel,
                    tint: .purple
                )
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Fun Fact: accuracy \(accuracyPercentString) percent, total miss \(formattedKm(approxTotalMissKm)) km, similar to \(closeEquivalenceLabel)")
    }

    // MARK: computed metrics
    private var maxTotal: Int { roundsPlayed * maxPerRound }

    private var accuracyPercentString: String {
        let pct = maxTotal > 0 ? (Double(totalScore) / Double(maxTotal) * 100.0) : 0.0
        return String(format: "%.1f", pct)
    }

    private var approxTotalMissKm: Double {
        // 1 point ≈ 1 km (rounded); rough but consistent with scoring
        return Double(maxTotal - totalScore)
    }

    private func formattedKm(_ km: Double) -> String {
        // Round to nearest 10 km for a calmer readout
        let v = (km / 10.0).rounded() * 10.0
        return String(format: "%.0f", v)
    }

    // MARK: playful Europe equivalences (approximate city-to-city distances in km)
    private var closeEquivalenceLabel: String {
        let refPairs: [(name: String, km: Double)] = [
            ("Vienna ↔ Prague",      250),
            ("Oslo ↔ Stockholm",     420),
            ("London ↔ Edinburgh",    530),
            ("Madrid ↔ Barcelona",    620),
            ("Munich ↔ Hamburg",     610),
            ("Paris ↔ Rome",        1100),
            ("Milan ↔ Naples",       650),
            ("Athens ↔ Sofia",       800),
            ("Warsaw ↔ Budapest",    545)
        ]
        let target = approxTotalMissKm
        let best = refPairs.min { abs($0.km - target) < abs($1.km - target) }?.name ?? "Paris ↔ Rome"
        return "≈ \(best)"
    }

    // MARK: chip view
    @ViewBuilder
    private func factChip(icon: String, title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)

            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .lineLimit(1)                 // keep one line
                .minimumScaleFactor(0.85)     // shrink slightly if narrow
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
    }
}

// MARK: - BAN renderer (reuse the one you already have, or paste this slim version)
struct BigAssNumber: View {
    let value: String
    let suffix: String?
    let size: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(value)
                .font(.system(size: size, weight: .black, design: .rounded))
                .kerning(0.5)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.white.opacity(0.98), Color.white.opacity(0.92)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
                .overlay {
                    Text(value)
                        .font(.system(size: size, weight: .black, design: .rounded))
                        .kerning(0.5)
                        .foregroundStyle(
                            LinearGradient(colors: [Color.white.opacity(0.30), .clear],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .blendMode(.plusLighter)
                }

            if let s = suffix {
                Text(s)
                    .font(.system(size: size * 0.40, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.95))
            }
        }
    }
}





// MARK: - Reusable non-animated multi-gradient "globiq" logo (fixed)
private struct ModernGradientLogo: View {
    let size: CGFloat

    private let colors: [Color] = [
        Color.cyan, Color.blue, Color.indigo, Color.purple, Color.pink, Color.mint, Color.cyan
    ]

    private var gradient: LinearGradient {
        LinearGradient(gradient: Gradient(colors: colors),
                       startPoint: .leading, endPoint: .trailing)
    }

    var body: some View {
        Text("globiq")
            .font(.system(size: size, weight: .black))
            .tracking(0.4)
            .foregroundStyle(gradient)
            .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
            .overlay {
                Text("globiq")
                    .font(.system(size: size, weight: .black))
                    .tracking(0.4)
                    .foregroundStyle(
                        LinearGradient(colors: [Color.white.opacity(0.25), .clear],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .blendMode(.plusLighter)
                    .mask(
                        Text("globiq")
                            .font(.system(size: size, weight: .black))
                            .tracking(0.4)
                    )
            }
            .shadow(color: .black.opacity(0.05), radius: 0.5, y: 0.5)
            .accessibilityLabel("globiq")
    }
}

