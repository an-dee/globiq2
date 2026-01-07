//
//  GameCenterService.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import Foundation
import Combine
import GameKit
import UIKit

/// Centralized Game Center handling: authentication, access point, and matchmaker presentation.
final class GameCenterService: NSObject, ObservableObject {
    static let shared = GameCenterService()
    
    @Published var isAuthenticated: Bool = GKLocalPlayer.local.isAuthenticated
    @Published var localPlayerDisplayName: String = GKLocalPlayer.local.isAuthenticated ? GKLocalPlayer.local.displayName : "Guest"
    
    private override init() {
        super.init()
        // Keep GC access point visible for convenience (top-leading looks good with our HUD)
        GKAccessPoint.shared.isActive = true
        GKAccessPoint.shared.location = .topLeading
    }
    
    // MARK: - Authentication
    
    /// Ensures the local player is authenticated. Presents GC sign-in if needed.
    func ensureAuthenticated(presenting presenter: UIViewController) async {
        // Apple’s pattern: set authenticateHandler; present vc if provided
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            if let vc = viewController {
                presenter.present(vc, animated: true, completion: nil)
            } else {
                // Authentication finished or no UI needed
                self?.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                self?.localPlayerDisplayName = GKLocalPlayer.local.isAuthenticated ? GKLocalPlayer.local.displayName : "Guest"
                if let error {
                    #if DEBUG
                    print("Game Center auth error:", error)
                    #endif
                }
            }
        }
    }
    
    // MARK: - Matchmaker (2–4 players)
    
    /// Presents the matchmaker view controller. Returns a GKMatch when created.
    func presentMatchmaker(presenting presenter: UIViewController, minPlayers: Int = 2, maxPlayers: Int = 4) async throws -> GKMatch {
        guard GKLocalPlayer.local.isAuthenticated else {
            throw NSError(domain: "GC", code: 1, userInfo: [NSLocalizedDescriptionKey: "Player not authenticated."])
        }
        
        let req = GKMatchRequest()
        req.minPlayers = minPlayers
        req.maxPlayers = maxPlayers
        
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<GKMatch, Error>) in
            let mmvc = GKMatchmakerViewController(matchRequest: req)!
            let delegate = MatchmakerDelegateBridge(presenter: presenter, continuation: continuation)
            mmvc.matchmakerDelegate = delegate
            
            // Retain delegate during presentation
            objc_setAssociatedObject(mmvc, &AssocKeys.delegateKey, delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            
            presenter.present(mmvc, animated: true, completion: nil)
        }
    }
}

// MARK: - Internal helpers

// MARK: - Internal helpers
private struct AssocKeys {
    // Use a trivial byte as the associated-object key to avoid UnsafeRawPointer warnings
    static var delegateKey: UInt8 = 0
}


private final class MatchmakerDelegateBridge: NSObject, GKMatchmakerViewControllerDelegate {
    private weak var presenter: UIViewController?
    private let continuation: CheckedContinuation<GKMatch, Error>
    
    init(presenter: UIViewController, continuation: CheckedContinuation<GKMatch, Error>) {
        self.presenter = presenter
        self.continuation = continuation
        super.init()
    }
    
    func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        presenter?.dismiss(animated: true) {
            self.continuation.resume(throwing: NSError(domain: "GC", code: 2, userInfo: [NSLocalizedDescriptionKey: "Matchmaker cancelled."]))
        }
    }
    
    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: Error) {
        presenter?.dismiss(animated: true) {
            self.continuation.resume(throwing: error)
        }
    }
    
    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
        presenter?.dismiss(animated: true) {
            self.continuation.resume(returning: match)
        }
    }
}
