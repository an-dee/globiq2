
//
//  MultiplayerRoomCodeView.swift
//

import SwiftUI
import GameKit
#if os(iOS)
import UIKit
#endif

struct MultiplayerRoomCodeView: View {
    @Environment(\.dismiss) private var dismiss

    // Presenter kept for possible future auth prompts (unused here)
    @State private var presenterVC: UIViewController?

    // Hide GC access point while this screen is visible
    @State private var prevAccessPointActive = GKAccessPoint.shared.isActive

    // UI
    @State private var typedCode: String = ""
    @State private var errorText: String?

    // Navigation
    @State private var goToLobby = false
    @State private var navCode: String? = nil  // nil = host flow (code generated in Lobby)

    // Debug
    @State private var showDebug = false
    @State private var debugLines: [String] = []

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [RoomTheme.bgTop, RoomTheme.bgBottom],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {

                    // HEADER
                    RoomGlassCard {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Multiplayer")
                                    .font(.title2.weight(.bold))
                                Text("Create a lobby or join with a code.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                withAnimation(.easeInOut) { showDebug.toggle() }
                            } label: {
                                Label(showDebug ? "Hide Debug" : "Show Debug",
                                      systemImage: showDebug ? "eye.slash" : "eye")
                                    .labelStyle(.titleAndIcon)
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    // HOST (no code generation here; lobby will generate & show it)
                    RoomGlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Create Lobby")
                                .font(.headline.weight(.semibold))

                            HStack {
                                Button {
                                    errorText = nil
                                    navCode = nil               // host flow
                                    goToLobby = true
                                    log("Host: navigate to lobby (will generate code there)")
                                } label: {
                                    Label("Create Lobby", systemImage: "person.2.crop.square.stack")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(RoomTheme.accent)
                                Spacer()
                            }
                        }
                    }

                    // JOIN
                    RoomGlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Join Lobby")
                                .font(.headline.weight(.semibold))

                            HStack(spacing: 8) {
                                TextField("Enter 6‑char code", text: $typedCode)
                                    .textInputAutocapitalization(.characters)
                                    .disableAutocorrection(true)
                                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(.thinMaterial))

                                Button {
                                    let sanitized = typedCode.trimmingCharacters(in: .whitespacesAndNewlines)
                                    guard let code = normalizeRoomCode(sanitized) else {
                                        errorText = "Please enter a valid 6‑character code (A–Z, 2–7)."
                                        log("Join rejected: invalid code →", sanitized)
                                        return
                                    }
                                    errorText = nil
                                    navCode = code
                                    goToLobby = true
                                    log("Joiner: navigate to lobby with code:", code)
                                } label: {
                                    Label("Join", systemImage: "arrow.right.circle.fill")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(RoomTheme.accent)
                            }
                        }
                    }

                    // STATUS / DEBUG
                    RoomGlassCard {
                        VStack(alignment: .leading, spacing: 8) {
                            if let err = errorText {
                                Text(err)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            if showDebug {
                                Divider().opacity(0.2)
                                Text("Debug")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                ScrollView(.vertical) {
                                    LazyVStack(alignment: .leading, spacing: 3) {
                                        ForEach(Array(debugLines.enumerated()), id: \.offset) { (_, line) in
                                            Text(line)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(.secondary)
                                                .textSelection(.enabled)
                                        }
                                    }
                                }
                                .frame(maxHeight: 140)
                                HStack {
                                    Button("Clear logs") { debugLines.removeAll() }
                                        .buttonStyle(.bordered)
                                    Spacer()
                                }
                            }
                        }
                    }

                    Text("Host creates a lobby and shares the code. Others enter the code to join the same room.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Spacer(minLength: 8)
                }
                .padding(16)
            }
        }
        .background(
            ViewControllerResolver { vc in
                presenterVC = vc
            }
        )
        .onAppear {
            prevAccessPointActive = GKAccessPoint.shared.isActive
            GKAccessPoint.shared.isActive = false
        }
        .onDisappear {
            GKAccessPoint.shared.isActive = prevAccessPointActive
        }
        .navigationDestination(isPresented: $goToLobby) {
            // incomingMatch: nil → Lobby owns matchmaking
            MultiplayerLobbyView(incomingMatch: nil, roomCode: navCode)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Back") { dismiss() }
            }
        }
    }

    private func log(_ items: Any...) {
        let line = items.map { String(describing: $0) }.joined(separator: " ")
        #if DEBUG
        print("[RoomCode]", line)
        #endif
        debugLines.append(line)
        if debugLines.count > 200 { debugLines.removeFirst(debugLines.count - 200) }
    }
}

// MARK: - Glass Card style
private struct RoomGlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(0.10), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.08), radius: 10, y: 8)
            content
                .padding(16)
        }
    }
}

// MARK: - Theme
private enum RoomTheme {
    static let bgTop    = Color(red: 0.09, green: 0.10, blue: 0.14)
    static let bgBottom = Color(red: 0.14, green: 0.16, blue: 0.20)
    static let accent   = Color(red: 1.00, green: 0.60, blue: 0.10)
}
