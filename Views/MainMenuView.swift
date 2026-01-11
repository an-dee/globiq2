
import SwiftUI
import GameKit
#if os(iOS)
import UIKit   // for UIViewController presenter
#endif

struct MainMenuView: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ribbonOffset: CGFloat = 24     // starts slightly above

    // Game Center gating state
    @StateObject private var gc = GameCenterService.shared
    @State private var presenterVC: UIViewController?
    @State private var goToMultiplayer = false
    @State private var authErrorText: String?

    // Persisted quick settings
    @AppStorage("globiq.roundDurationSec") private var roundDurationSec: Int = 120
    @AppStorage("globiq.playerName")       private var playerName: String = "Player"

    var body: some View {
        NavigationStack {
            ZStack {
                VibrantGlassBackground()
                    .ignoresSafeArea()

                // Capture a presenter VC for Game Center UI
                ViewControllerResolver { vc in
                    presenterVC = vc
                }

                // Bottom route line (cream -> orange), always visible and above cards
                BottomRouteLine()
                    .stroke(
                        LinearGradient(colors: [IconTheme.roadCream, IconTheme.orange.opacity(0.70)],
                                       startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                    )
                    .frame(height: 28)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .offset(y: ribbonOffset)  // animated slide-in from 24 -> 0
                    .opacity(0.9)
                    .allowsHitTesting(false)
                    .zIndex(10)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.30), value: ribbonOffset)

                // Orange tile badge bottom-right
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        OrangeTileBadge()
                            .frame(width: 120, height: 120)
                            .padding(.trailing, 16)
                            .padding(.bottom, 20)
                    }
                }
                .allowsHitTesting(false)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {

                        // HERO: Logo + Game Center status
                        HeroTopBar()

                        // Main actions — premium cards (NavigationLinks/Buttons)
                        menuGrid

                        // Modern inline quick settings panel (name + time)
                        QuickSettingsPanel()
                            .padding(.horizontal, 16)
                            .padding(.top, 10)

                        // Uses your existing VersionFooterView (NOT redefined here)
                        VersionFooterView()
                            .padding(.top, 16)
                    }
                    .padding(.bottom, 24)
                }
            }
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .tint(.primary)
            .onAppear {
                // Ribbon slides in
                ribbonOffset = 0
            }

            // ✅ Navigate after auth succeeds
            .navigationDestination(isPresented: $goToMultiplayer) {
                MultiplayerRoomCodeView()
            }

            // Simple alert when sign‑in fails or is cancelled
            .alert("Game Center required",
                   isPresented: Binding(get: { authErrorText != nil },
                                        set: { if !$0 { authErrorText = nil } })) {
                Button("OK") { authErrorText = nil }
            } message: {
                Text(authErrorText ?? "")
            }
        }
    }

    // MARK: - Grid with two premium cards (responsive)
    private var menuGrid: some View {
        let columns = [GridItem(.adaptive(minimum: 320), spacing: 12)]

        return LazyVGrid(columns: columns, spacing: 12) {
            // SINGLEPLAYER
            NavigationLink {
                SingleplayerView()
            } label: {
                PrimaryMenuButton(
                    title: "Singleplayer",
                    subtitle: "5 rounds · Europe focus",
                    symbol: "gamecontroller.fill",
                    gradient: LinearGradient(
                        colors: [IconTheme.skyBlue, IconTheme.cyanBlue],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            }
            .buttonStyle(.plain)

            // MULTIPLAYER — gate with GC auth before navigating
            Button {
                Task { await openMultiplayer() }
            } label: {
                PrimaryMenuButton(
                    title: "Multiplayer",
                    subtitle: "Host or join by room code",
                    symbol: "mappin.circle.fill",
                    gradient: LinearGradient(
                        colors: [IconTheme.orange, IconTheme.redPin.opacity(0.85)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }


    // MARK: - Gate helper
    private func openMultiplayer() async {
        // We need a presenter to show Apple's sign-in UI if required.
        guard let presenterVC else {
            authErrorText = "Unable to present Game Center sign‑in."
            return
        }

        do {
            // 1) Authenticate (only if still unauthenticated)
            if !GKLocalPlayer.local.isAuthenticated {
                try await gc.ensureAuthenticated(presenting: presenterVC)
            }

            // 2) Optional: honor Screen Time / parental controls
            if GKLocalPlayer.local.isMultiplayerGamingRestricted {
                authErrorText = "Multiplayer is restricted for this account (Screen Time)."
                return
            }

            // 3) Auth OK → proceed to Room Code flow
            goToMultiplayer = true

        } catch {
            // Surface any sign-in error to the UI
            authErrorText = error.localizedDescription
        }
    }
}

// MARK: - HERO top bar with logo + GC status
private struct HeroTopBar: View {
    @State private var appear = false

    var body: some View {
        VStack(spacing: 12) {
            Image("logo")
                .resizable()
                .scaledToFit()
                .frame(height: 56)
                .shadow(color: .black.opacity(0.10), radius: 4, y: 2)

            GameCenterStatusStrip()
                .opacity(appear ? 1.0 : 0.0)
                .offset(y: appear ? 0 : 6)
                .animation(.easeOut(duration: 0.45).delay(0.1), value: appear)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .onAppear { appear = true }
    }
}

// MARK: - Premium primary button card
private struct PrimaryMenuButton: View {
    let title: String
    let subtitle: String
    let symbol: String
    let gradient: LinearGradient

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.10), radius: 10, y: 8)

            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(gradient.opacity(0.20))
                    Image(systemName: symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(gradient)
                }
                .frame(width: 50, height: 50)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, minHeight: 76)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Game Center status (with Sign-In button)
private struct GameCenterStatusStrip: View {
    private var isAuthenticated: Bool { GKLocalPlayer.local.isAuthenticated }
    private var displayName: String { GKLocalPlayer.local.displayName }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isAuthenticated ? .green : .secondary)

            if isAuthenticated {
                Text("Signed in as ")
                    .foregroundStyle(.secondary)
                Text(displayName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
            } else {
                Text("Game Center not signed in")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer()

                Button {
                    GameCenterAuthPresenter.signIn()
                } label: {
                    Label("Sign In", systemImage: "person.fill.badge.plus")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.thinMaterial, in: Capsule())
        .overlay(
            Capsule().strokeBorder(.white.opacity(0.20), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isAuthenticated ? "Game Center signed in" : "Game Center not signed in")
    }
}

// MARK: - Modern inline Quick Settings panel
private struct QuickSettingsPanel: View {
    @AppStorage("globiq.roundDurationSec") private var roundDurationSec: Int = 120
    @AppStorage("globiq.playerName")       private var playerName: String = "Player"

    @Environment(\.colorScheme) private var scheme
    private let presets: [Int] = [30, 60, 120, 180]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.06), radius: 8, y: 6)

            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Text("Quick Settings")
                        .font(.headline.weight(.semibold))
                    Spacer()
                }

                // NAME — modern, large, with avatar initial
                HStack(spacing: 12) {
                    AvatarInitial(name: playerName)
                        .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Player name")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)

                        TextField("Player", text: $playerName)
                            .textContentType(.nickname)
                            .textInputAutocapitalization(.words)
                            .disableAutocorrection(true)
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(.thinMaterial)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                            )
                    }
                }

                // TIME — presets + discrete slider
                VStack(alignment: .leading, spacing: 10) {
                    Text("Round time")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)

                    FlowChips(
                        items: presets.map { "\($0)s" },
                        selected: "\(roundDurationSec)s"
                    ) { label in
                        if let seconds = Int(label.dropLast()) {
                            roundDurationSec = seconds
                            Haptics.light()
                        }
                    }

                    MenuDiscreteSlider(
                        value: $roundDurationSec,
                        range: 30...300,
                        step: 15
                    )
                    .padding(.top, 4)

                    HStack {
                        BigAssNumber(value: "\(roundDurationSec)", suffix: "sec", size: 34)
                            .shadow(color: IconTheme.skyBlue.opacity(0.25), radius: 3, y: 1)
                        Spacer()
                    }
                }
            }
            .padding(16)
        }
        .overlay(alignment: .bottomTrailing) {
            AmbientGlobe()
                .frame(width: 120, height: 120)
                .opacity(scheme == .dark ? 0.25 : 0.28)
                .allowsHitTesting(false)
                .offset(x: 6, y: 6)
        }
    }
}

// MARK: - Avatar initial
private struct AvatarInitial: View {
    let name: String

    private var letter: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "?" : String(trimmed.prefix(1)).uppercased()
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [.indigo.opacity(0.85), .purple.opacity(0.85)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            Text(letter)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
        }
        .shadow(color: .black.opacity(0.10), radius: 4, y: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - Flow chips (wrap when space runs out)
private struct FlowChips: View {
    let items: [String]
    let selected: String
    var onTap: (String) -> Void

    var body: some View {
        let rows: [[String]] = items.chunked(into: 4)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { pair in
                let row = pair.element
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { label in
                        Chip(label: label, isSelected: selected == label) {
                            onTap(label)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

private struct Chip: View {
    let label: String
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? Color.accentColor.opacity(0.85) : Color(.systemBackground).opacity(0.5))
                .clipShape(Capsule())
                .foregroundStyle(isSelected ? .white : .primary)
                .overlay(
                    Capsule().strokeBorder(.white.opacity(0.20), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Simplified discrete slider (compiler-friendly)
private struct MenuDiscreteSlider: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int

    @State private var sliderValue: Double = 0

    private var lower: Double { Double(range.lowerBound) }
    private var upper: Double { Double(range.upperBound) }

    var body: some View {
        Slider(value: $sliderValue, in: lower...upper)
            .onAppear { sliderValue = Double(value) }
            .onChange(of: sliderValue) { old, new in
                let snapped = snap(toStep: new)
                let clamped = min(max(Int(snapped), range.lowerBound), range.upperBound)
                if clamped != value {
                    let oldInt = value
                    value = clamped
                    if oldInt != clamped { Haptics.selection() }
                }
            }
    }

    private func snap(toStep raw: Double) -> Double {
        let s = Double(step)
        return (raw / s).rounded() * s
    }
}

// MARK: - BAN renderer (used for time readout)
private struct BigAssNumber__duplicate: View {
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

// MARK: - Subtle ambient globe accent
private struct AmbientGlobe: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Circle().fill(
                AngularGradient(
                    colors: [.cyan.opacity(0.25), .indigo.opacity(0.25), .mint.opacity(0.25), .purple.opacity(0.25), .cyan.opacity(0.25)],
                    center: .center
                )
            )
            .blur(radius: 10)

            Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1)
            Circle().strokeBorder(.white.opacity(0.10), lineWidth: 8)
            Circle().strokeBorder(.white.opacity(0.06), lineWidth: 14)
        }
    }
}

// MARK: - Tiny haptics helper
private enum Haptics {
    static func light() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
    static func selection() {
        #if os(iOS)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }
}

// MARK: - Icon palette from your app icon (tune if needed)
private enum IconTheme {
    static let skyBlue   = Color(red: 0.08, green: 0.55, blue: 0.95)
    static let cyanBlue  = Color(red: 0.00, green: 0.64, blue: 0.96)
    static let orange    = Color(red: 1.00, green: 0.60, blue: 0.10)
    static let roadCream = Color(red: 0.96, green: 0.88, blue: 0.72)
    static let redPin    = Color(red: 0.98, green: 0.25, blue: 0.20)
}

// MARK: - Apple-like pin (SF Symbol)
private struct ApplePinSymbol: View {
    var color: Color = IconTheme.redPin
    var size: CGFloat = 28
    var body: some View {
        Image(systemName: "mappin.circle.fill")
            .symbolRenderingMode(.palette)
            .foregroundStyle(color, .white)
            .font(.system(size: size, weight: .bold))
            .shadow(color: .black.opacity(0.18), radius: 6, y: 4)
    }
}

// MARK: - Soft route ribbon (header accent)
private struct MenuRouteRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let y = rect.midY
        p.move(to: CGPoint(x: rect.minX - 40, y: y))
        p.addCurve(
            to: CGPoint(x: rect.maxX + 40, y: y - 12),
            control1: CGPoint(x: rect.width * 0.28, y: y - 48),
            control2: CGPoint(x: rect.width * 0.72, y: y + 28)
        )
        let t: CGFloat = 22
        p.addLine(to: CGPoint(x: rect.maxX + 40, y: y - 12 + t))
        p.addCurve(
            to: CGPoint(x: rect.minX - 40, y: y + t),
            control1: CGPoint(x: rect.width * 0.72, y: y + 28 + t),
            control2: CGPoint(x: rect.width * 0.28, y: y - 48 + t)
        )
        p.closeSubpath()
        return p
    }
}

// MARK: - Orange tile badge (bottom-right accent)
private struct OrangeTileBadge: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(IconTheme.orange.opacity(0.18))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.white.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.08), radius: 10, y: 8)
    }
}

// MARK: - Small chunk helper for chips
private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        var result: [[Element]] = []
        var chunk: [Element] = []
        chunk.reserveCapacity(size)
        for el in self {
            chunk.append(el)
            if chunk.count == size {
                result.append(chunk)
                chunk.removeAll(keepingCapacity: true)
            }
        }
        if !chunk.isEmpty { result.append(chunk) }
        return result
    }
}

// MARK: - Background (animated, vibrant, GPU-friendly)
private struct VibrantGlassBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {

                LinearGradient(
                    colors: scheme == .dark
                        ? [Color(.sRGB, red: 0.09, green: 0.10, blue: 0.14, opacity: 1),
                           Color(.sRGB, red: 0.14, green: 0.16, blue: 0.20, opacity: 1)]
                        : [IconTheme.skyBlue, IconTheme.cyanBlue],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )

                AngularGradient(colors: [.cyan.opacity(0.35), .indigo.opacity(0.35),
                                         .purple.opacity(0.35), .mint.opacity(0.35),
                                         .cyan.opacity(0.35)],
                                center: .center)
                    .blur(radius: 80)
                    .scaleEffect(1.2)
                    .rotationEffect(.degrees(sin(t * 0.12) * 6))
            }
        }
    }
}

// MARK: - Bottom route line (gentle S-curve along the bottom)
private struct BottomRouteLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let y = rect.maxY - 6
        let w = rect.width

        p.move(to: CGPoint(x: rect.minX + 12, y: y))
        p.addCurve(
            to: CGPoint(x: rect.maxX - 12, y: y - 2),
            control1: CGPoint(x: w * 0.30, y: y - 16),
            control2: CGPoint(x: w * 0.70, y: y + 10)
        )
        return p
    }
}
