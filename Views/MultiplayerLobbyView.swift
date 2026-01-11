
//
//  MultiplayerLobbyView.swift
//

import SwiftUI
import GameKit
import Combine

struct MultiplayerLobbyView: View {
    /// If you navigate from Room Code without a ready match, pass `incomingMatch: nil`.
    let incomingMatch: GKMatch?
    /// nil → host flow: lobby generates code; non‑nil → joiner flow.
    let roomCode: String?

    @Environment(\.dismiss) private var dismiss

    // App nickname (instead of GC name)
    @AppStorage("globiq.playerName") private var playerName: String = "Player"

    @StateObject private var observer = MatchObserver()
    @State private var goToSession = false

    @State private var match: GKMatch? = nil
    @State private var effectiveCode: String = ""   // header code (host-generated or joiner-provided)

    // Matchmaking state
    @State private var isMatching = false
    @State private var connectError: String?

    // Presence beacon (repeat HELLO briefly for instant appearance)
    @State private var presenceTask: Task<Void, Never>? = nil

    // Joiner modal
    @State private var showJoinSheet = false

    // Temporarily hide the GC access-point while this screen is visible
    @State private var prevAccessPointActive = GKAccessPoint.shared.isActive

    var body: some View {
        ZStack {
            LinearGradient(colors: [LobbyTheme.bgTop, LobbyTheme.bgBottom],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    // HEADER
                    LobbyGlassCard {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Waiting Room")
                                    .font(.title2.weight(.bold))

                                HStack(spacing: 8) {
                                    Label("Code: \(effectiveCode.isEmpty ? "— — — — — —" : effectiveCode)", systemImage: "number")
                                        .labelStyle(.titleAndIcon)
                                        .font(.callout.weight(.semibold))
                                        .textSelection(.enabled)

                                    Button {
                                        #if os(iOS)
                                        UIPasteboard.general.string = effectiveCode
                                        #endif
                                    } label: {
                                        Image(systemName: "doc.on.doc")
                                            .font(.callout.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(effectiveCode.isEmpty)

                                    Spacer()
                                }
                            }
                            Spacer()
                        }
                    }

                    // STATUS STRIP
                    LobbyGlassCard {
                        HStack(spacing: 10) {
                            Image(systemName: "person.2")
                                .font(.headline)

                            Text("Connected \(observer.connectedCount)/\(GKMatchRequest.maxPlayersAllowedForMatch(of: .peerToPeer))")
                                .font(.footnote.weight(.semibold))

                            Divider().opacity(0.15)

                            if let m = match {
                                if m.expectedPlayerCount > 0 {
                                    // ✅ Clear message for host (and general case while waiting)
                                    Image(systemName: "hourglass")
                                    Text("Waiting for more players… (\(m.expectedPlayerCount))")
                                        .font(.footnote.monospaced())
                                        .foregroundStyle(.secondary)
                                } else {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                    Text("Ready")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            } else if isMatching {
                                ProgressView().controlSize(.small)
                                Text("Connecting…")
                                    .font(.footnote.monospaced())
                                    .foregroundStyle(.secondary)
                            } else if let err = connectError {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                                Text(err).font(.footnote).foregroundStyle(.secondary)
                            } else {
                                Text("Starting…").foregroundStyle(.secondary)
                            }

                            Spacer()
                        }
                    }

                    // PLAYERS GRID
                    LobbyGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Players in room")
                                .font(.headline.weight(.semibold))

                            let entries = observer.displayEntries(appNickname: playerName)
                            if entries.isEmpty {
                                Text("No players yet…")
                                    .foregroundStyle(.secondary)
                            } else {
                                let cols = [GridItem(.adaptive(minimum: 220), spacing: 10)]
                                LazyVGrid(columns: cols, spacing: 10) {
                                    ForEach(entries, id: \.id) { entry in
                                        PlayerTile(entry: entry)
                                    }
                                }
                            }
                        }
                    }

                    // ACTIONS
                    LobbyGlassCard {
                        VStack(spacing: 10) {
                            Button {
                                sendStart()
                            } label: {
                                Label("Start", systemImage: "play.fill")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(LobbyTheme.accent)
                            .disabled((match == nil) || observer.connectedCount < 2)

                            Button {
                                // Cancel matchmaking (if any) and leave
                                GKMatchmaker.shared().cancel()
                                dismiss()
                                match?.disconnect()
                            } label: {
                                Label("Leave Room", systemImage: "rectangle.portrait.and.arrow.right")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    Text("Start is enabled when at least two players are connected. Max players in a peer‑to‑peer Game Center match is \(GKMatchRequest.maxPlayersAllowedForMatch(of: .peerToPeer)).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Spacer(minLength: 8)
                }
                .padding(16)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            TopLogoBar(modeLabel: "multiplayer") {
                // Cancel any in‑flight matchmaking and leave
                GKMatchmaker.shared().cancel()
                dismiss()
            }
        }

        // Joiner’s modal: "Logging in to (CODE), please wait" + Cancel
        .sheet(isPresented: $showJoinSheet) {
            VStack(spacing: 14) {
                Text("Logging in to \(effectiveCode)")
                    .font(.headline.weight(.semibold))
                Text("Please wait while we connect you to the lobby…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ProgressView().padding(.top, 4)

                Button {
                    // Cancel matchmaking and return to Room Code
                    GKMatchmaker.shared().cancel()
                    showJoinSheet = false
                    dismiss()
                } label: {
                    Label("Cancel", systemImage: "xmark.circle")
                }
                .buttonStyle(.bordered)
            }
            .padding(24)
            .presentationDetents([.height(200)])
        }

        .onAppear {
            prevAccessPointActive = GKAccessPoint.shared.isActive
            GKAccessPoint.shared.isActive = false

            if let m = incomingMatch {
                match = m
                if let code = roomCode { effectiveCode = code }
                attach(to: m)
                finishMatchmakingIfNeeded(for: m)
            } else {
                if let code = roomCode, !code.isEmpty {
                    // Joiner flow: use provided code and show modal until we attach
                    effectiveCode = code
                    showJoinSheet = true
                    startLobbyMatchmaking(using: code)
                } else {
                    // Host flow: generate code and start matching
                    effectiveCode = makeRoomCode()                 // from Services/RoomCode.swift
                    startLobbyMatchmaking(using: effectiveCode)
                }
            }
        }
        .onDisappear {
            GKAccessPoint.shared.isActive = prevAccessPointActive
            presenceTask?.cancel()
            presenceTask = nil
            showJoinSheet = false
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name.globiqMultiplayerStartSignal)) { _ in
            goToSession = true
        }
        .navigationDestination(isPresented: $goToSession) {
            if let m = match {
                MultiplayerSessionView(match: m, roomCode: effectiveCode)
            } else {
                Text("Connecting…")
            }
        }
    }

    // MARK: - Attach / Matchmaking

    private func attach(to match: GKMatch) {
        self.match = match
        self.match?.delegate = observer
        observer.attach(match, localNickname: playerName)

        // Immediately announce our presence & nickname
        sendHello()

        // Short presence beacon: repeat HELLO until expectedPlayerCount == 0 (or ~3 seconds)
        presenceTask?.cancel()
        presenceTask = Task { @MainActor in
            var iterations = 0
            while !Task.isCancelled {
                sendHello()
                iterations += 1
                if (self.match?.expectedPlayerCount ?? 0) == 0 || iterations >= 6 { break }
                try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
            }
        }

        // Dismiss joiner modal once attached
        showJoinSheet = false
    }

    private func sendHello() {
        guard let match else { return }
        if let data = try? JSONSerialization.data(withJSONObject: ["type":"HELLO", "name": playerName]) {
            try? match.sendData(toAllPlayers: data, with: .reliable)
        }
    }

    private func startLobbyMatchmaking(using code: String) {
        // Cancel any stale in‑flight request (prevents overlapping request errors)
        GKMatchmaker.shared().cancel()

        guard !isMatching else { return }
        isMatching = true
        connectError = nil

        Task {
            // Authenticate if needed
            if !GKLocalPlayer.local.isAuthenticated {
                guard let rootVC = UIApplication.shared.connectedScenes
                        .compactMap({ $0 as? UIWindowScene })
                        .flatMap({ $0.windows })
                        .first(where: { $0.isKeyWindow })?
                        .rootViewController else {
                    connectError = "Cannot present sign‑in UI."
                    isMatching = false
                    return
                }
                do { try await GameCenterService.shared.ensureAuthenticated(presenting: rootVC) }
                catch {
                    connectError = error.localizedDescription
                    isMatching = false
                    return
                }
            }
            // Respect Screen Time restrictions
            if GKLocalPlayer.local.isMultiplayerGamingRestricted {
                connectError = "Multiplayer is restricted for this account."
                isMatching = false
                return
            }

            // ✔ Force immediate finish as soon as 2 players meet (host + one joiner)
            let req = GKMatchRequest()
            req.minPlayers = 2
            req.maxPlayers = 2
            req.playerGroup = Int(playerGroup(from: code))          // Services/RoomCode.swift

            do {
                let m = try await findMatchAsync(request: req)
                isMatching = false
                attach(to: m)
                finishMatchmakingIfNeeded(for: m)
            } catch {
                connectError = error.localizedDescription
                isMatching = false
            }
        }
    }

    private func findMatchAsync(request: GKMatchRequest) async throws -> GKMatch {
        let mm = GKMatchmaker.shared()
        // No artificial cancel timer → join happens as soon as minPlayers is met
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<GKMatch, Error>) in
            mm.findMatch(for: request) { match, error in
                if let match {
                    continuation.resume(returning: match)
                } else {
                    continuation.resume(throwing: error ?? NSError(
                        domain: "globiq.matchmaker",
                        code: 100,
                        userInfo: [NSLocalizedDescriptionKey: "No match found."]
                    ))
                }
            }
        }
    }

    private func finishMatchmakingIfNeeded(for match: GKMatch) {
        // Stabilize connections on some OS versions
        GKMatchmaker.shared().finishMatchmaking(for: match)
    }

    // MARK: - Start game

    private func sendStart() {
        guard let match else { return }
        if let data = "START".data(using: .utf8) {
            try? match.sendData(toAllPlayers: data, with: .reliable)
        }
        goToSession = true
    }
}

// MARK: - Glass Card (menu-like)
private struct LobbyGlassCard<Content: View>: View {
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

// MARK: - Player Tile (avatar + name + state)
private struct PlayerTile: View {
    let entry: MatchObserver.Entry

    var body: some View {
        HStack(spacing: 12) {
            AvatarInitialCircle(letter: String(entry.name.prefix(1)).uppercased())
                .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.name)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                    if entry.isLocal {
                        Text("You")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(LobbyTheme.accent.opacity(0.2)))
                            .foregroundStyle(LobbyTheme.accent)
                    }
                }
                Text(entry.stateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground).opacity(0.45))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Small Avatar Circle (menu-like tint)
private struct AvatarInitialCircle: View {
    let letter: String
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(colors: [LobbyTheme.avatarStart, LobbyTheme.avatarEnd],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            Text(letter)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
        }
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        .accessibilityHidden(true)
    }
}

// MARK: - Theme (aligns with your menu colors)
private enum LobbyTheme {
    static let bgTop    = Color(red: 0.09, green: 0.10, blue: 0.14)
    static let bgBottom = Color(red: 0.14, green: 0.16, blue: 0.20)
    static let accent   = Color(red: 1.00, green: 0.60, blue: 0.10)  // orange
    static let avatarStart = Color.indigo.opacity(0.85)
    static let avatarEnd   = Color.purple.opacity(0.85)
}

// MARK: - App-wide START signal
extension Notification.Name {
    static let globiqMultiplayerStartSignal = Notification.Name("globiqMultiplayerStartSignal")
}

// MARK: - Match observer (instant presence via HELLO)
final class MatchObserver: NSObject, ObservableObject, GKMatchDelegate {
    @Published private(set) var players: [GKPlayer] = []
    @Published private(set) var connected: Set<String> = []
    @Published private(set) var states: [String: GKPlayerConnectionState] = [:]

    private weak var match: GKMatch?
    private var localNickname: String = "Player"
    private var customNames: [String:String] = [:]

    func attach(_ match: GKMatch, localNickname: String) {
        self.match = match
        self.localNickname = localNickname
        self.players = match.players

        let localID = GKLocalPlayer.local.gamePlayerID
        connected.insert(localID)
        states[localID] = .connected
        customNames[localID] = localNickname

        for p in players {
            states[p.gamePlayerID] = states[p.gamePlayerID] ?? .unknown
        }
    }

    // Live updates
    func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        states[player.gamePlayerID] = state
        switch state {
        case .connected:
            connected.insert(player.gamePlayerID)
            if !players.contains(where: { $0.gamePlayerID == player.gamePlayerID }) {
                players.append(player)
            }
        case .disconnected:
            connected.remove(player.gamePlayerID)
            players.removeAll { $0.gamePlayerID == player.gamePlayerID }
        default:
            break
        }
        objectWillChange.send()
        #if DEBUG
        print("[Lobby] didChange:", player.displayName, "→", state.rawValue,
              "| expected:", match.expectedPlayerCount, "| connected:", connected.count)
        #endif
    }

    // Presence + START signal
    func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        if let obj = try? JSONSerialization.jsonObject(with: data, options: []),
           let dict = obj as? [String:Any],
           let type = dict["type"] as? String, type == "HELLO" {
            if let name = dict["name"] as? String {
                customNames[player.gamePlayerID] = name
            }
            // Ensure fast presence: add peer immediately if needed
            if !players.contains(where: { $0.gamePlayerID == player.gamePlayerID }) {
                players.append(player)
            }
            connected.insert(player.gamePlayerID)
            states[player.gamePlayerID] = states[player.gamePlayerID] ?? .unknown
            objectWillChange.send()
            return
        }

        if let s = String(data: data, encoding: .utf8), s == "START" {
            NotificationCenter.default.post(name: .globiqMultiplayerStartSignal, object: nil)
        }
    }

    func match(_ match: GKMatch, didFailWithError error: Error?) {
        print("[Lobby] Match error:", error?.localizedDescription ?? "unknown")
    }

    // Computed helpers for UI
    var connectedCount: Int { connected.count }

    struct Entry {
        let id: String
        let name: String
        let isLocal: Bool
        let stateText: String
    }

    func displayEntries(appNickname: String) -> [Entry] {
        var entries: [Entry] = []
        let localID = GKLocalPlayer.local.gamePlayerID

        // Local first
        entries.append(Entry(id: localID,
                             name: customNames[localID] ?? appNickname,
                             isLocal: true,
                             stateText: "You"))

        // Others
        for p in players {
            let st = states[p.gamePlayerID] ?? .unknown
            let name = customNames[p.gamePlayerID] ?? p.displayName
            entries.append(Entry(id: p.gamePlayerID,
                                 name: name,
                                 isLocal: false,
                                 stateText: stateString(st)))
        }
        return entries
    }

    private func stateString(_ s: GKPlayerConnectionState) -> String {
        switch s {
        case .connected:    return "Connected"
        case .disconnected: return "Disconnected"
        default:            return "Joining…"
        }
    }
}
