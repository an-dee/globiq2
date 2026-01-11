
//
//  MultiplayerMenuView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//

import SwiftUI
import GameKit
#if os(iOS)
import UIKit
#endif

struct MultiplayerMenuView: View {
    @StateObject private var gc = GameCenterService.shared

    @State private var presenterVC: UIViewController?
    @State private var pendingMatch: GKMatch?
    @State private var navigatingToSession = false
    @State private var errorText: String?
    @State private var goToRoomCode = false

    var body: some View {
        List {
            // HEADER
            Section {
                HStack {
                    Text("Multiplayer")
                        .font(.largeTitle.bold())
                    Spacer()
                    if gc.isAuthenticated {
                        // ✅ Use GKLocalPlayer for the display name. No dynamic member needed.
                        Text(GKLocalPlayer.local.displayName)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }

            // STATUS
            Section("Status") {
                HStack {
                    Image(systemName: gc.isAuthenticated ? "person.crop.circle.badge.checkmark"
                                                         : "person.crop.circle.badge.xmark")
                        .foregroundColor(gc.isAuthenticated ? .green : .red)
                    Text(gc.isAuthenticated ? "Signed in to Game Center" : "Not signed in")
                }
                if let errorText {
                    Text(errorText)
                        .foregroundColor(.red)
                        .font(.footnote)
                }
            }


            // ACTIONS
            Section("Actions") {
                // 🔐 Sign-In gate (with error handling)
                Button {
                    guard let presenterVC else { return }
                    Task {
                        do {
                            // Only attempt sign-in if not already authenticated
                            if !GKLocalPlayer.local.isAuthenticated {
                                try await gc.ensureAuthenticated(presenting: presenterVC)
                            }
                        } catch {
                            errorText = error.localizedDescription
                        }
                    }
                } label: {
                    Label("Sign In to Game Center", systemImage: "person.badge.key")
                }
                .disabled(gc.isAuthenticated || presenterVC == nil)

                // 🎮 Host / Join by Room Code (same gating as in MainMenuView.openMultiplayer)
                Button {
                    guard let presenterVC else { return }
                    Task {
                        do {
                            // 1) Ensure auth (present Apple's sign-in UI if needed)
                            if !GKLocalPlayer.local.isAuthenticated {
                                try await gc.ensureAuthenticated(presenting: presenterVC)
                            }

                            // 2) Honor Screen Time/parental controls
                            if GKLocalPlayer.local.isMultiplayerGamingRestricted {
                                errorText = "Multiplayer is restricted for this account (Screen Time)."
                                return
                            }

                            // 3) ✅ Auth OK → proceed to Room-Code screen
                            goToRoomCode = true
                        } catch {
                            errorText = error.localizedDescription
                        }
                    }
                } label: {
                    Label("Host / Join by Room Code", systemImage: "number")
                }
                .disabled(presenterVC == nil)
            }

            // NOTES
            Section("Notes") {
                Text("Invites and automatch are handled by Apple’s Game Center UI. Once players connect, you’ll see them in the session view. Synchronization and gameplay will come next.")
                    .foregroundColor(.secondary)
                    .font(.footnote)
            }
        }
        .navigationTitle("Multiplayer")
        .background(
            ViewControllerResolver { vc in
                self.presenterVC = vc
            }
        )
        .navigationDestination(isPresented: $navigatingToSession) {
            if let match = pendingMatch {
                // This path uses the stock Matchmaker UI → no room code
                MultiplayerSessionView(match: match, roomCode: nil)
            } else {
                Text("No match.")
            }
        }
        
        .navigationDestination(isPresented: $goToRoomCode) {
            MultiplayerRoomCodeView()
        }

    }

    // MARK: - Minimal async wrapper for Matchmaker UI
    private func presentMatchmaker(presenting vc: UIViewController, minPlayers: Int, maxPlayers: Int) async throws -> GKMatch {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<GKMatch, Error>) in
            let request = GKMatchRequest()
            request.minPlayers = minPlayers
            request.maxPlayers = maxPlayers

            guard let mmvc = GKMatchmakerViewController(matchRequest: request) else {
                continuation.resume(throwing: NSError(domain: "globiq.gamecenter", code: 2,
                                                      userInfo: [NSLocalizedDescriptionKey: "Unable to create matchmaker."]))
                return
            }

            let delegate = MatchmakerDelegate { result in
                switch result {
                case .success(let match): continuation.resume(returning: match)
                case .failure(let error): continuation.resume(throwing: error)
                }
                vc.dismiss(animated: true)
            }

            mmvc.matchmakerDelegate = delegate
            // Retain the delegate for the lifetime of the presented VC
            objc_setAssociatedObject(mmvc, "GlobiqMatchmakerDelegate", delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            vc.present(mmvc, animated: true)
        }
    }
}

// MARK: - Delegate shim
private final class MatchmakerDelegate: NSObject, GKMatchmakerViewControllerDelegate {
    private let completion: (Result<GKMatch, Error>) -> Void

    init(completion: @escaping (Result<GKMatch, Error>) -> Void) {
        self.completion = completion
    }

    func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        completion(.failure(NSError(domain: "globiq.gamecenter", code: 3,
                                    userInfo: [NSLocalizedDescriptionKey: "Cancelled."])))
    }

    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: any Error) {
        completion(.failure(error))
    }

    func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
        completion(.success(match))
    }
}
