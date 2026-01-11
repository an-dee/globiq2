
//
//  GameCenterService.swift
//  globiq
//

@preconcurrency import Foundation
import Combine
@preconcurrency import GameKit      // Treat GameKit callbacks conservatively for Swift 6 concurrency
import UIKit

/// Centralized Game Center handling: authentication, access point, and matchmaker presentation.
@MainActor
final class GameCenterService: NSObject, ObservableObject,  GKLocalPlayerListener {

    static let shared = GameCenterService()

    // Published UI state
    @Published var isAuthenticated: Bool = GKLocalPlayer.local.isAuthenticated
    @Published var localPlayerDisplayName: String = GKLocalPlayer.local.isAuthenticated
        ? GKLocalPlayer.local.displayName
        : "Guest"

    private var authChangeToken: NSObjectProtocol?

    private override init() {
        super.init()

        // Keep GC access point visible globally (your views can hide/restore where needed)
        GKAccessPoint.shared.isActive = true
        GKAccessPoint.shared.location = .topLeading

        // ⚠️ Do NOT capture `self` inside potentially-concurrent closures.
        // Hop to the MainActor and reference the singleton to mutate @Published state.
        GKLocalPlayer.local.authenticateHandler = { _, _ in
            Task { @MainActor in
                GameCenterService.shared.refreshLocalPlayerState()
            }
        }

        // Same rule for NotificationCenter callbacks
        authChangeToken = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.GKPlayerAuthenticationDidChangeNotificationName,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                GameCenterService.shared.refreshLocalPlayerState()
            }
        }

        // ✅ Register listener early so automatch/invite plumbing is ready
        GKLocalPlayer.local.register(self)
    }

    

    deinit {
        if let authChangeToken {
            NotificationCenter.default.removeObserver(authChangeToken)
        }
        GKLocalPlayer.local.unregisterListener(self)
    }

    // MARK: - Public API

    /// Ensures the local player is authenticated. Presents Apple's GC sign-in UI if needed.
    /// - Parameter presenter: A visible UIViewController to present Apple's sign-in controller.
    func ensureAuthenticated(presenting presenter: UIViewController) async throws {
        // Fast path
        if GKLocalPlayer.local.isAuthenticated {
            refreshLocalPlayerState()
            return
        }

        // Avoid capturing `self`; use MainActor + singleton and present UI from `presenter`.
        GKLocalPlayer.local.authenticateHandler = { vc, _ in
            Task { @MainActor in
                GameCenterService.shared.refreshLocalPlayerState()
                if let vc, presenter.presentedViewController == nil {
                    presenter.present(vc, animated: true)
                }
            }
        }

        // Wait until GKLocalPlayer becomes authenticated (with a small timeout).
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            // ✅ Declare a mutable token first so closures can safely reference & clear it.
            var token: NSObjectProtocol?

            token = NotificationCenter.default.addObserver(
                forName: NSNotification.Name.GKPlayerAuthenticationDidChangeNotificationName,
                object: nil,
                queue: .main
            ) { _ in
                Task { @MainActor in
                    if GKLocalPlayer.local.isAuthenticated {
                        if let t = token { NotificationCenter.default.removeObserver(t) }
                        token = nil
                        continuation.resume()
                    }
                }
            }

            // Optional timeout guard (e.g., 20s)
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                Task { @MainActor in
                    if !GKLocalPlayer.local.isAuthenticated {
                        if let t = token { NotificationCenter.default.removeObserver(t) }
                        token = nil
                        continuation.resume(throwing: NSError(
                            domain: "globiq.gamecenter",
                            code: 1,
                            userInfo: [NSLocalizedDescriptionKey: "Game Center sign‑in timed out."]
                        ))
                    }
                }
            }
        }
    }

    // MARK: - Private

    private func refreshLocalPlayerState() {
        isAuthenticated = GKLocalPlayer.local.isAuthenticated
        localPlayerDisplayName = isAuthenticated ? GKLocalPlayer.local.displayName : "Guest"
    }

    // MARK: - GKLocalPlayerListener (minimal, no‑op invite handling)
    func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        // Not using invites; you can ignore or log
        #if DEBUG
        print("[GC] didAccept invite from:", player.displayName)
        #endif
    }

    func player(_ player: GKPlayer, didRequestMatchWithRecipients recipientPlayers: [GKPlayer]) {
        // Not using programmatic invites; ignore or log
        #if DEBUG
        print("[GC] didRequestMatchWithRecipients:", recipientPlayers.map(\.displayName))
        #endif
    }
}

