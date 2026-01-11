
//
//  LookAroundViewRepresentable.swift
//

import SwiftUI
import MapKit
import UIKit
import GameKit

// Notification used to push timer ticks from SwiftUI to the fullscreen overlay
extension Notification.Name {
    static let globiqOverlayTimerUpdate = Notification.Name("GlobiqOverlayTimerUpdate")
}

/// Embeds MKLookAroundViewController and shows:
/// - Preview (embedded): optional time chip (disabled by default to avoid duplicates).
/// - Fullscreen: time chip (top-left) + centered FancyCountdownBar under it (60% width).
/// - Multiplayer cue: thin orange strip + pulse on the bar when peer submits (time clamps to 30s).
///
/// The overlay is kept in sync via SwiftUI updates and seeded with last-known values
/// to avoid flashing "00:00" on presentation. Apple's badge is kept top-right.
struct LookAroundViewRepresentable: UIViewControllerRepresentable {
    let location: Location
    var fallbackToSatelliteIfUnavailable: Bool = true

    /// Remaining seconds and round duration (for the bar and label).
    var remainingSec: Int
    var durationSec: Int

    /// Whether to show the embedded (preview) chip inside the representable.
    /// Keep this false because your SwiftUI HUD already shows a timer in preview.
    var showEmbeddedTimerChip: Bool = false

    /// Multiplayer cue: when true, pulse the countdown bar and show a thin top strip ("peer guessed — 30s left").
    /// Singleplayer callers can ignore this (defaults to false).
    var peerCue: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator(location: location,
                    fallback: fallbackToSatelliteIfUnavailable,
                    remainingSec: remainingSec)
    }

    func makeUIViewController(context: Context) -> LookAroundContainerViewController {
        let vc = LookAroundContainerViewController()
        vc.view.backgroundColor = .clear
        context.coordinator.attach(to: vc)
        context.coordinator.loadSceneAsync()

        // Configure preview chip visibility and seed timer values
        vc.setEmbeddedTimerVisibility(showEmbeddedTimerChip)
        vc.updateEmbeddedTimer(seconds: remainingSec)
        vc.setLastKnownTimer(seconds: remainingSec, duration: durationSec)
        vc.setPeerCueVisible(peerCue) // seed peer cue state

        return vc
    }

    func updateUIViewController(_ uiViewController: LookAroundContainerViewController, context: Context) {
        // Keep preview visibility and timer synced
        uiViewController.setEmbeddedTimerVisibility(showEmbeddedTimerChip)
        uiViewController.updateEmbeddedTimer(seconds: remainingSec)
        uiViewController.updateFullscreenOverlay(seconds: remainingSec, durationSec: durationSec, peerCue: peerCue)
        uiViewController.setLastKnownTimer(seconds: remainingSec, duration: durationSec)
        uiViewController.setPeerCueVisible(peerCue)

        context.coordinator.remainingSec = remainingSec
    }

    static func dismantleUIViewController(_ uiViewController: LookAroundContainerViewController,
                                          coordinator: Coordinator) {
        coordinator.cancelLoadingTask()
    }

    // MARK: - Coordinator
    final class Coordinator {
        var location: Location
        weak var container: LookAroundContainerViewController?
        let fallback: Bool
        var loadingTask: Task<Void, Never>?
        var remainingSec: Int

        init(location: Location, fallback: Bool, remainingSec: Int) {
            self.location = location
            self.fallback = fallback
            self.remainingSec = remainingSec
        }

        func attach(to container: LookAroundContainerViewController) { self.container = container }
        func cancelLoadingTask() { loadingTask?.cancel(); loadingTask = nil }

        func loadSceneAsync() {
            cancelLoadingTask()
            loadingTask = Task { [weak self] in
                guard let self else { return }
                let req = MKLookAroundSceneRequest(coordinate: self.location.coordinate)
                do {
                    let maybeScene = try await req.scene // MKLookAroundScene?
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        if let scene = maybeScene {
                            self.container?.showLookAround(scene: scene)
                        } else {
                            if self.fallback {
                                self.container?.showSatelliteMap(center: self.location.coordinate,
                                                                 zoomHint: self.location.zoomHint)
                            } else {
                                self.container?.showUnavailable()
                            }
                        }
                        self.container?.updateEmbeddedTimer(seconds: self.remainingSec)
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    await MainActor.run {
                        if self.fallback {
                            self.container?.showSatelliteMap(center: self.location.coordinate,
                                                             zoomHint: self.location.zoomHint)
                        } else {
                            self.container?.showUnavailable()
                        }
                        self.container?.updateEmbeddedTimer(seconds: self.remainingSec)
                    }
                }
            }
        }
    }
}


// MARK: - Container VC

final class LookAroundContainerViewController: UIViewController, MKLookAroundViewControllerDelegate {
    private var childLookAroundVC: MKLookAroundViewController?
    private var satelliteMapView: MKMapView?
    private var prevAccessPointActive: Bool = GKAccessPoint.shared.isActive

    // Preview chip (optional)
    private var embeddedChipVisible: Bool = false
    private var embeddedChip: UIVisualEffectView?
    private var embeddedLabel: UILabel?

    // Fullscreen overlay (lives in window): chip + FancyCountdownBar + peer cue strip
    private var fullscreenWindowContainer: UIView?
    private var fullscreenWindowLabel: UILabel?
    private var fullscreenBarHost: UIHostingController<FancyCountdownBar>?

    // Peer cue (thin strip)
    private var peerCueVisible: Bool = false
    private var peerCueHost: UIHostingController<PeerCueStripView>?

    private var overlayObserver: NSObjectProtocol?

    // Seed values to avoid “00:00” flash and bar jump
    private var lastRemainingSec: Int = 0
    private var lastDurationSec: Int = 0

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        overlayObserver = NotificationCenter.default.addObserver(
            forName: .globiqOverlayTimerUpdate,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self else { return }
            let s = note.userInfo?["remainingSec"] as? Int ?? 0
            let d = note.userInfo?["durationSec"] as? Int ?? 0

            self.lastRemainingSec = s
            self.lastDurationSec = d

            self.updateEmbeddedTimer(seconds: s)
            self.updateFullscreenOverlay(seconds: s, durationSec: d, peerCue: self.peerCueVisible)
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // DO NOT remove overlay here; it breaks mid-transition visuals
        // removeFullscreenOverlay()
    }

    deinit {
        if let obs = overlayObserver { NotificationCenter.default.removeObserver(obs) }
    }

    // MARK: Public API

    func setEmbeddedTimerVisibility(_ visible: Bool) {
        embeddedChipVisible = visible
        if !visible {
            embeddedChip?.removeFromSuperview()
            embeddedChip = nil
            embeddedLabel = nil
        }
    }

    func updateEmbeddedTimer(seconds: Int) {
        guard embeddedChipVisible else { return }
        if embeddedChip == nil { installEmbeddedChipIfNeeded() }
        embeddedLabel?.text = formatMMSS(seconds)
    }

    func setLastKnownTimer(seconds: Int, duration: Int) {
        lastRemainingSec = seconds
        lastDurationSec = duration
    }

    func setPeerCueVisible(_ visible: Bool) {
        peerCueVisible = visible
        // If overlay is installed, ensure the peer strip matches visibility
        if let win = view.window {
            updatePeerCueStrip(in: win, visible: visible)
        }
    }

    /// Update fullscreen chip and FancyCountdownBar + peer cue strip.
    func updateFullscreenOverlay(seconds: Int, durationSec: Int, peerCue: Bool) {
        fullscreenWindowLabel?.text = formatMMSS(seconds)

        if let host = fullscreenBarHost {
            // If you haven't added 'pulse:' in FancyCountdownBar yet, remove the 'pulse' parameter below.
            host.rootView = FancyCountdownBar(
                remainingSec: seconds,
                durationSec: durationSec,
                height: 12,
                tickEvery: 15,
                pulse: peerCue
            )
        }

        lastRemainingSec = seconds
        lastDurationSec = durationSec

        if let win = view.window {
            updatePeerCueStrip(in: win, visible: peerCue)
        }
    }

    // MARK: Content switching

    func showLookAround(scene: MKLookAroundScene) {
        removeChildren()

        let lookVC = MKLookAroundViewController(scene: scene)
        lookVC.isNavigationEnabled = true
        lookVC.showsRoadLabels = false
        lookVC.pointOfInterestFilter = .excludingAll
        lookVC.badgePosition = .topTrailing                    // Apple attribution (required)
        lookVC.delegate = self

        addChild(lookVC)
        view.addSubview(lookVC.view)
        lookVC.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            lookVC.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            lookVC.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lookVC.view.topAnchor.constraint(equalTo: view.topAnchor),
            lookVC.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        lookVC.didMove(toParent: self)
        childLookAroundVC = lookVC

        // transparent
        view.backgroundColor = .clear
        lookVC.view.backgroundColor = .clear

        installEmbeddedChipIfNeeded()
        hideUIKitLabels(in: lookVC.view)
    }

    func showSatelliteMap(center: CLLocationCoordinate2D, zoomHint: Double?) {
        removeChildren()

        let mapView = MKMapView(frame: .zero)
        if #available(iOS 16.0, *) {
            mapView.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
        } else {
            mapView.mapType = .satellite
        }
        mapView.pointOfInterestFilter = .excludingAll
        mapView.isZoomEnabled = true; mapView.isScrollEnabled = true
        mapView.isRotateEnabled = true; mapView.isPitchEnabled = true

        let distance = max(50, 1500 * pow(2.0, 14.0 - (zoomHint ?? 8.0)))
        let camera = MKMapCamera()
        camera.centerCoordinate = center
        camera.centerCoordinateDistance = distance
        mapView.setCamera(camera, animated: false)

        view.addSubview(mapView)
        mapView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        satelliteMapView = mapView

        // transparent
        view.backgroundColor = .clear
        mapView.backgroundColor = .clear

        installEmbeddedChipIfNeeded()
    }

    func showUnavailable() {
        removeChildren()
        let label = UILabel()
        label.text = "Look Around not available here."
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        view.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16)
        ])
        installEmbeddedChipIfNeeded()
    }

    private func removeChildren() {
        embeddedChip?.removeFromSuperview(); embeddedChip = nil; embeddedLabel = nil
        removeFullscreenOverlay()

        if let childLookAroundVC {
            childLookAroundVC.willMove(toParent: nil)
            childLookAroundVC.view.removeFromSuperview()
            childLookAroundVC.removeFromParent()
            self.childLookAroundVC = nil
        }
        if let satelliteMapView {
            satelliteMapView.removeFromSuperview()
            self.satelliteMapView = nil
        }
    }

    // MARK: Preview chip (optional)

    private func installEmbeddedChipIfNeeded() {
        guard embeddedChipVisible, embeddedChip == nil else { return }

        let fx = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
        fx.isUserInteractionEnabled = false
        fx.layer.cornerRadius = 18; fx.clipsToBounds = true

        let lbl = UILabel()
        lbl.textColor = .label
        lbl.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        lbl.textAlignment = .center
        lbl.text = formatMMSS(lastRemainingSec) // seed with last-known
        fx.contentView.addSubview(lbl)
        lbl.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(fx)
        fx.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            lbl.leadingAnchor.constraint(equalTo: fx.contentView.leadingAnchor, constant: 12),
            lbl.trailingAnchor.constraint(equalTo: fx.contentView.trailingAnchor, constant: -12),
            lbl.topAnchor.constraint(equalTo: fx.contentView.topAnchor, constant: 6),
            lbl.bottomAnchor.constraint(equalTo: fx.contentView.bottomAnchor, constant: -6),

            fx.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            fx.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8)
        ])

        embeddedChip = fx
        embeddedLabel = lbl
    }

    // MARK: Fullscreen overlay (chip + centered FancyCountdownBar @ 60% width + peer cue strip)

    private func installFullscreenOverlay(in window: UIWindow) {
        if fullscreenWindowContainer?.superview === window { return }

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.isUserInteractionEnabled = false
        container.backgroundColor = .clear

        // Time chip (top-left)
        let fx = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
        fx.isUserInteractionEnabled = false
        fx.layer.cornerRadius = 18
        fx.clipsToBounds = true
        fx.translatesAutoresizingMaskIntoConstraints = false

        let lbl = UILabel()
        lbl.textColor = .label
        lbl.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        lbl.textAlignment = .center
        lbl.text = formatMMSS(lastRemainingSec) // seed
        lbl.translatesAutoresizingMaskIntoConstraints = false
        fx.contentView.addSubview(lbl)

        // Fancy bar (SwiftUI) centered under the chip — constrained to 60% width
        let barHost = UIHostingController(rootView: FancyCountdownBar(
            remainingSec: lastRemainingSec,
            durationSec: lastDurationSec,
            height: 12,
            tickEvery: 15,
            pulse: peerCueVisible   // pulse when peer cue requested
        ))
        barHost.view.backgroundColor = .clear
        barHost.view.translatesAutoresizingMaskIntoConstraints = false

        // Peer cue strip (SwiftUI), initially hidden
        let stripHost = UIHostingController(rootView: PeerCueStripView())
        stripHost.view.backgroundColor = .clear
        stripHost.view.translatesAutoresizingMaskIntoConstraints = false
        stripHost.view.isHidden = !peerCueVisible

        container.addSubview(fx)
        container.addSubview(barHost.view)
        container.addSubview(stripHost.view)
        window.addSubview(container)

        let guide = window.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            container.topAnchor.constraint(equalTo: guide.topAnchor),
            container.bottomAnchor.constraint(equalTo: guide.bottomAnchor),

            fx.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            fx.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),

            lbl.leadingAnchor.constraint(equalTo: fx.contentView.leadingAnchor, constant: 12),
            lbl.trailingAnchor.constraint(equalTo: fx.contentView.trailingAnchor, constant: -12),
            lbl.topAnchor.constraint(equalTo: fx.contentView.topAnchor, constant: 6),
            lbl.bottomAnchor.constraint(equalTo: fx.contentView.bottomAnchor, constant: -6),

            // Centered bar: 60% width of the safe area, centered horizontally
            barHost.view.topAnchor.constraint(equalTo: fx.bottomAnchor, constant: 6),
            barHost.view.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            barHost.view.widthAnchor.constraint(equalTo: container.widthAnchor, multiplier: 0.6),
            barHost.view.heightAnchor.constraint(equalToConstant: 22),

            // Peer cue strip pinned to very top (below safe top)
            stripHost.view.topAnchor.constraint(equalTo: container.topAnchor),
            stripHost.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stripHost.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stripHost.view.heightAnchor.constraint(equalToConstant: 6)
        ])

        window.bringSubviewToFront(container)
        container.layer.zPosition = 9999

        fullscreenWindowContainer = container
        fullscreenWindowLabel = lbl
        fullscreenBarHost = barHost
        peerCueHost = stripHost
    }

    private func removeFullscreenOverlay() {
        peerCueHost?.view.removeFromSuperview()
        peerCueHost = nil
        fullscreenBarHost?.view.removeFromSuperview()
        fullscreenBarHost = nil
        fullscreenWindowLabel = nil
        fullscreenWindowContainer?.removeFromSuperview()
        fullscreenWindowContainer = nil
    }

    // MARK: Delegate hooks (install seeded overlay)

    func lookAroundViewControllerWillPresentFullScreen(_ vc: MKLookAroundViewController) {
        
        // Hide GC access‑point while fullscreen is active
        prevAccessPointActive = GKAccessPoint.shared.isActive
        GKAccessPoint.shared.isActive = false

        if let win = vc.view.window {
            installFullscreenOverlay(in: win)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                win.bringSubviewToFront(self.fullscreenWindowContainer!)
                self.fullscreenWindowContainer?.layer.zPosition = 9999
            }
        }
    }

    func lookAroundViewControllerDidPresentFullScreen(_ vc: MKLookAroundViewController) {
        if let win = vc.view.window {
            installFullscreenOverlay(in: win)
            win.bringSubviewToFront(fullscreenWindowContainer!)
            fullscreenWindowContainer?.layer.zPosition = 9999
        }
    }

    func lookAroundViewControllerDidDismissFullScreen(_ vc: MKLookAroundViewController) {
        GKAccessPoint.shared.isActive = prevAccessPointActive
        removeFullscreenOverlay()
    }

    // MARK: Peer cue visibility toggling

    private func updatePeerCueStrip(in window: UIWindow, visible: Bool) {
        peerCueVisible = visible
        // Ensure overlay exists
        installFullscreenOverlay(in: window)
        // Toggle strip visibility
        peerCueHost?.view.isHidden = !visible
        // Also pulse the bar host once when becoming visible
        if let barHost = fullscreenBarHost {
            barHost.rootView = FancyCountdownBar(
                remainingSec: lastRemainingSec,
                durationSec: lastDurationSec,
                height: 12,
                tickEvery: 15,
                pulse: visible
            )
        }
    }

    // MARK: Utilities

    private func hideUIKitLabels(in root: UIView) {
        // Defensive sweep: do not hide our overlays or Apple’s badge
        func sweep(_ v: UIView) {
            for sub in v.subviews {
                if sub === fullscreenWindowContainer || sub === embeddedChip { continue }
                if sub === fullscreenWindowLabel || sub === embeddedLabel { continue }
                if sub is UILabel { sub.isHidden = true; sub.alpha = 0.0 }
                sweep(sub)
            }
        }
        sweep(root)
    }

    private func formatMMSS(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return String(format: "%02d:%02d", s/60, s%60)
    }
}


// MARK: - SwiftUI peer cue strip (thin, progress-bar-like)
private struct PeerCueStripView: View {
    @State private var anim = false
    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(Color.orange.opacity(0.15))
            Rectangle()
                .fill(Color.orange)
                .frame(width: anim ? 240 : 40)
                .animation(.easeOut(duration: 0.9), value: anim)
        }
        .frame(height: 6)
        .background(.thinMaterial)
        .overlay(
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill").foregroundStyle(.orange)
                Text("A player has guessed — 30 seconds left")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                Spacer()
            }
            .padding(.horizontal, 12)
        )
        .onAppear { anim = true }
        .allowsHitTesting(false)
    }
}
