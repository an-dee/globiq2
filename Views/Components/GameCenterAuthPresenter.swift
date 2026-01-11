//
//  GameCenterAuthPresenter.swift
//  globiq
//
//  Created by Andreas Lidzba on 07.01.26.
//



import SwiftUI
import GameKit

/// Presents the Game Center sign-in UI using GKLocalPlayer.authenticateHandler.
/// Use `GameCenterAuthPresenter.signIn()` from any SwiftUI view.
enum GameCenterAuthPresenter {
    static func signIn() {
        // The handler is called immediately and whenever authentication state changes.
        GKLocalPlayer.local.authenticateHandler = { viewController, error in
            if let error {
                #if DEBUG
                print("Game Center auth error:", error.localizedDescription)
                #endif
            }
            // If Apple gives us a view controller, we must present it.
            if let vc = viewController {
                present(vc)
            } else {
                // No VC means either: already authenticated or authentication finished/failed.
                // You can inspect GKLocalPlayer.local.isAuthenticated if needed.
                #if DEBUG
                print("Game Center isAuthenticated:", GKLocalPlayer.local.isAuthenticated)
                #endif
            }
        }
    }

    private static func present(_ vc: UIViewController) {
        // Present from the key window's root VC (safe for SwiftUI apps).
        guard let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .flatMap({ $0.windows })
                .first(where: { $0.isKeyWindow })?
                .rootViewController
        else { return }

        // If something is already presented, hop to it.
        let presenter = root.presentedViewController ?? root
        presenter.present(vc, animated: true)
    }
}
