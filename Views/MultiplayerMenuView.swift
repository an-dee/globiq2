//
//  MultiplayerMenuView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI
import GameKit

struct MultiplayerMenuView: View {
    @StateObject private var gc = GameCenterService.shared
    @State private var presenterVC: UIViewController?
    @State private var pendingMatch: GKMatch?
    @State private var navigatingToSession = false
    @State private var errorText: String?
    
    var body: some View {
        List {
            Section {
                HStack {
                    Text("Multiplayer")
                        .font(.largeTitle.bold())
                    Spacer()
                    if gc.isAuthenticated {
                        Text(gc.localPlayerDisplayName)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Section("Status") {
                HStack {
                    Image(systemName: gc.isAuthenticated ? "person.crop.circle.badge.checkmark" : "person.crop.circle.badge.xmark")
                        .foregroundColor(gc.isAuthenticated ? .green : .red)
                    Text(gc.isAuthenticated ? "Signed in to Game Center" : "Not signed in")
                }
                if let errorText {
                    Text(errorText)
                        .foregroundColor(.red)
                        .font(.footnote)
                }
            }
            
            Section("Actions") {
                Button {
                    guard let presenterVC else { return }
                    Task { await gc.ensureAuthenticated(presenting: presenterVC) }
                } label: {
                    Label("Sign In to Game Center", systemImage: "person.badge.key")
                }
                .disabled(gc.isAuthenticated || presenterVC == nil)
                
                Button {
                    guard let presenterVC else { return }
                    Task {
                        do {
                            let match = try await gc.presentMatchmaker(presenting: presenterVC, minPlayers: 2, maxPlayers: 4)
                            pendingMatch = match
                            navigatingToSession = true
                        } catch {
                            errorText = error.localizedDescription
                        }
                    }
                } label: {
                    Label("Create Match (2–4 players)", systemImage: "person.3.sequence")
                }
                .disabled(!gc.isAuthenticated || presenterVC == nil)
            }
            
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
                MultiplayerSessionView(match: match)
            } else {
                Text("No match.")
            }
        }
    }
}

