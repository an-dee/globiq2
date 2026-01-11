
//
//  SplitGuessingView.swift
//  Globiq
//

import SwiftUI
import MapKit
import CoreLocation

struct SplitGuessingView: View {
    // MARK: Inputs
    let location: Location                   // round target
    let remainingSec: Int
    let durationSec: Int
    var showsMapControls: Bool = true

    /// Return the result (distanceKm, score) when user confirms
    var onConfirm: (CLLocationCoordinate2D) -> (distanceKm: Double, score: Int)?
    /// When the user moves on (taps Next), tell the parent to advance
    var onNext: () -> Void = {}

    /// Peer cue: when true, show a progress‑bar‑like top strip (“a player has guessed — 30s left”)
    var peerCue: Bool = false

    // MARK: Styling
    private let cardCorner: CGFloat = 16
    private let verticalSpacing: CGFloat = 8
    private let cornerLift: CGFloat = 6

    // MARK: Guess + result
    @State private var guess: CLLocationCoordinate2D?
    @State private var showResult: Bool = false
    @State private var lastDistanceKm: Double = 0
    @State private var lastScore: Int = 0

    // MARK: Info chip visibility + auto-hide scheduler
    @State private var showInfoChip: Bool = true
    @State private var infoChipTask: Task<Void, Never>?

    // Visual feedback pills
    @State private var showGuessAccepted: Bool = false
    @State private var showWaitingOthers: Bool = false

    private func scheduleInfoChipAutoHide(after seconds: Double = 2.5) {
        infoChipTask?.cancel()
        withAnimation(.easeInOut(duration: 0.25)) { showInfoChip = true }
        infoChipTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            withAnimation(.easeInOut(duration: 0.35)) { showInfoChip = false }
        }
    }

    // MARK: Map camera & overlay state
    @State private var mapPosition: MapCameraPosition = {
        let center = CLLocationCoordinate2D(latitude: 54.5260, longitude: 15.2551)
        #if os(iOS)
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let distance: CLLocationDistance = isPad ? 4_800_000 : 6_400_000
        #else
        let distance: CLLocationDistance = 2_600_000
        #endif
        let camera = MapCamera(centerCoordinate: center, distance: distance, pitch: 0)
        return .camera(camera)
    }()

    // MARK: Reset helper
    private func resetForNewRound() {
        guess = nil
        showResult = false
        lastDistanceKm = 0
        lastScore = 0
        mapPosition = {
            let world = MKCoordinateRegion(
                center: .init(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 120, longitudeDelta: 120)
            )
            return .region(world)
        }()
        // clear pills
        showGuessAccepted = false
        showWaitingOthers = false
    }

    // MARK: Body
    var body: some View {
        GeometryReader { geo in
            let totalH = geo.size.height
            let cardH = max(0, (totalH - verticalSpacing) / 2)

            ZStack {
                VStack(spacing: verticalSpacing) {

                    // ---------- TOP CARD: Look Around preview ----------
                    ZStack {
                        GeometryReader { g in
                            LookAroundViewRepresentable(
                                location: location,
                                fallbackToSatelliteIfUnavailable: true,
                                remainingSec: remainingSec,
                                durationSec: durationSec,
                                showEmbeddedTimerChip: false,
                                peerCue: peerCue            // 👈 forward the cue into fullscreen HUD
                            )
                            .frame(width: g.size.width, height: g.size.height)
                            .contentShape(Rectangle())

                            // Countdown overlay (top), pulses when peerCue = true
                            VStack(spacing: 6) {
                                // slim bar
                                FancyCountdownBar(
                                    remainingSec: remainingSec,
                                    durationSec: durationSec,
                                    height: 8,
                                    tickEvery: 30,
                                    pulse: peerCue
                                )
                                .padding(.horizontal, 12)
                                .padding(.top, 8)

                                // optional “30s” chip when clamped / peerCue visible
                                if peerCue || remainingSec <= 30 {
                                    HStack(spacing: 6) {
                                        Image(systemName: "bolt.fill")
                                            .foregroundStyle(.orange)
                                        Text("30 seconds left")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.orange)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                }

                                Spacer()
                            }

                            // Info chip (fullscreen hint)
                            .overlay(alignment: .bottom) {
                                if showInfoChip {
                                    HStack(spacing: 8) {
                                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                                            .font(.subheadline.weight(.semibold))
                                        Text("Tap to walk around in fullscreen...")
                                            .font(.subheadline.weight(.semibold))
                                    }
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(Capsule().stroke(Color.secondary.opacity(0.18), lineWidth: 1))
                                    .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                                    .padding(.bottom, 8)
                                    .allowsHitTesting(false)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                                }
                            }
                        }
                    }
                    .frame(height: cardH)
                    .clipShape(RoundedRectangle(cornerRadius: cardCorner, style: .continuous))
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.06), radius: 14, y: 8)

                    // ---------- BOTTOM CARD: World map to pin guess ----------
                    ZStack {
                        MapReader { proxy in
                            ZStack {
                                Map(position: $mapPosition, interactionModes: .all) {
                                    // Guess pin
                                    if let g = guess {
                                        Annotation("Your guess", coordinate: g) {
                                            ZStack {
                                                Circle().fill(Color.orange).frame(width: 14, height: 14)
                                                Circle().stroke(Color.white, lineWidth: 2).frame(width: 18, height: 18)
                                            }
                                            .transition(.scale.combined(with: .opacity))
                                        }
                                    }
                                    // Line guess → target after result
                                    if showResult, let g = guess {
                                        MapPolyline(coordinates: [g, location.coordinate])
                                            .stroke(.cyan, lineWidth: 3)
                                    }
                                    // Target after result
                                    if showResult {
                                        Annotation("Target", coordinate: location.coordinate) {
                                            ZStack {
                                                Circle().fill(Color.blue).frame(width: 12, height: 12)
                                                Circle().stroke(Color.white, lineWidth: 2).frame(width: 16, height: 16)
                                            }
                                        }
                                    }
                                }
                                .mapStyle(.standard(elevation: .realistic))
                                .clipShape(RoundedRectangle(cornerRadius: cardCorner, style: .continuous))
                                .mapControls {
                                    if showsMapControls {
                                        MapCompass()
                                        MapPitchToggle()
                                        MapScaleView()
                                    }
                                }
                                .gesture(
                                    SpatialTapGesture()
                                        .onEnded { value in
                                            let pt = value.location
                                            if let coord = proxy.convert(pt, from: .local), !showResult {
                                                withAnimation(.easeInOut(duration: 0.15)) {
                                                    guess = coord
                                                }
                                            }
                                        }
                                )

                                // Confirm button
                                if !showResult {
                                    VStack {
                                        Spacer()
                                        HStack {
                                            Spacer()
                                            Button {
                                                guard let g = guess,
                                                      let result = onConfirm(g)
                                                else { return }
                                                lastDistanceKm = result.distanceKm
                                                lastScore = result.score
                                                withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                                                    showResult = true
                                                }
                                                // Visual feedback: “Guess submitted”
                                                showGuessAccepted = true
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                                    showGuessAccepted = false
                                                }
                                            } label: {
                                                Label("Confirm", systemImage: "checkmark.circle.fill")
                                                    .font(.headline)
                                                    .padding(.horizontal, 14)
                                                    .padding(.vertical, 10)
                                                    .background(.ultraThickMaterial, in: Capsule())
                                            }
                                            .disabled(guess == nil)
                                            .padding(.trailing, 16)
                                            .padding(.bottom, 14)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .frame(height: max(0, cardH - cornerLift))
                    .shadow(color: .black.opacity(0.08), radius: 18, y: 10)
                }
                .padding([.horizontal, .bottom], 12)

                // ---------- Non-blocking result banner ----------
                if showResult {
                    ResultBannerView(distanceKm: lastDistanceKm, score: lastScore) {
                        // “Waiting for others…” pill after my Next tap
                        showWaitingOthers = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                            showWaitingOthers = false
                        }
                        resetForNewRound()
                        onNext()
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(10)
                }

                // ---------- Visual feedback pills ----------
                VStack {
                    if showGuessAccepted {
                        GuessAcceptedToast()
                            .padding(.top, 80)   // below your TopLogoBar
                            .transition(.opacity)
                            .zIndex(1000)
                    }
                    if showWaitingOthers {
                        WaitingOthersToast()
                            .padding(.top, 80)
                            .transition(.opacity)
                            .zIndex(1000)
                    }
                    Spacer()
                }
            }
        }
        .onAppear { scheduleInfoChipAutoHide() }
        .onDisappear { infoChipTask?.cancel() }
        .onChange(of: location.name) { oldValue, newValue in
            guard oldValue != newValue else { return }
            resetForNewRound()
            scheduleInfoChipAutoHide()
        }
        .onChange(of: location.coordinate.latitude) { oldValue, newValue in
            guard oldValue != newValue else { return }
            resetForNewRound()
            scheduleInfoChipAutoHide()
        }
    }
}

// MARK: - Small overlays (pills / strip)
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
