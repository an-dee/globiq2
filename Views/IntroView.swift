
import SwiftUI
#if os(iOS)
import UIKit   // for optional asset pre-warm
#endif

// MARK: Entry: splash -> menu (with animated hand-off)
struct IntroView: View {
    @State private var showSplash = true

    var body: some View {
        ZStack {
            if showSplash {
                CalmLogoBarIntro {
                    // Modern removal/insert transitions
                    withAnimation(.easeInOut(duration: 0.65)) {
                        showSplash = false
                    }
                }
                // Splash removal: fade + slight slide up (subtle)
                .transition(
                    .asymmetric(
                        insertion: .opacity,
                        removal: .move(edge: .top).combined(with: .opacity)
                    )
                )
            } else {
                MainMenuView()
                    // Menu insertion: slide up + fade (modern hand-off)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .bottom).combined(with: .opacity),
                            removal: .opacity
                        )
                    )
            }
        }
        // Make sure the above transitions actually animate on state change
        .animation(.easeInOut(duration: 0.65), value: showSplash)
    }
}

// MARK: - Splash (slower, calm; logo + ribbon bar)
private struct CalmLogoBarIntro: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    @State private var appear = false
    @State private var ribbonProgress: CGFloat = 0.0
    @State private var shimmerX: CGFloat = -260

    // ✨ Timing knobs (slower overall + 1s dwell at end)
    private let logoSpringResponse: Double = 1.0
    private let logoSpringDamping: Double = 0.86
    private let taglineDelay: Double = 0.20
    private let taglineDuration: Double = 0.70

    private let ribbonDuration: Double = 2.20    // was ~1.4 — slower
    private let shimmerDuration: Double = 2.40   // was ~1.6 — slower
    private let dwellAfter: Double = 1.00        // extra wait before proceeding

    var body: some View {
        ZStack {
            // Static, icon-matched backdrop (no costly TimelineView)
            LinearGradient(
                colors: scheme == .dark
                    ? [Color(.sRGB, red: 0.08, green: 0.09, blue: 0.12, opacity: 1),
                       Color(.sRGB, red: 0.16, green: 0.17, blue: 0.21, opacity: 1)]
                    : [IconPalette.skyBlue, IconPalette.cyanBlue],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                // LOGO
                ZStack {
                    Image("logo")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 122)
                        .scaleEffect(appear ? 1.0 : 0.93)
                        .opacity(appear ? 1.0 : 0.0)
                        .shadow(color: .black.opacity(0.10), radius: 6, y: 4)
                        .animation(
                            .spring(response: logoSpringResponse, dampingFraction: logoSpringDamping),
                            value: appear
                        )

                    // One slow shimmer pass (disabled on Reduce Motion)
                    if !reduceMotion {
                        ShimmerSweep(xOffset: shimmerX)
                            .mask(
                                Image("logo")
                                    .resizable()
                                    .scaledToFit()
                            )
                            .allowsHitTesting(false)
                    }
                }

                // Tagline (optional)
                Text("play the world")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .opacity(appear ? 1.0 : 0.0)
                    .offset(y: appear ? 0 : 6)
                    .animation(
                        .easeOut(duration: taglineDuration).delay(taglineDelay),
                        value: appear
                    )

                // KEY VISUAL: progress ribbon bar (cream -> orange), grows L->R slowly
                GeometryReader { geo in
                    ProgressRibbonBar(progress: ribbonProgress)
                        .frame(height: 22)
                        .padding(.horizontal, 28)
                        .padding(.top, 6)
                        .frame(width: geo.size.width, alignment: .center)
                }
                .frame(height: 28)

                Spacer(minLength: 24)
            }
            .padding(.top, 84)
            .padding(.bottom, 40)
        }
        .onAppear {
            // Pre-warm the logo asset to avoid first-frame decode on slower devices
            #if os(iOS)
            _ = UIImage(named: "logo")
            #endif

            // 1) Smooth logo entrance
            appear = true

            // 2) Slow ribbon growth
            withAnimation(.easeInOut(duration: ribbonDuration)) {
                ribbonProgress = 1.0
            }

            // 3) Slow shimmer (if motion allowed)
            if !reduceMotion {
                withAnimation(.linear(duration: shimmerDuration)) {
                    shimmerX = 260
                }
            }

            // 4) Hold for a full second after motion completes, then hand off
            let base = reduceMotion ? ribbonDuration : max(ribbonDuration, shimmerDuration)
            let total = base + dwellAfter
            DispatchQueue.main.asyncAfter(deadline: .now() + total) {
                onFinish()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("globiq splash — play the world")
    }
}

// MARK: - Simple slow shimmer sweep (masked to logo)
private struct ShimmerSweep: View {
    let xOffset: CGFloat
    var body: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: .white.opacity(0.00), location: 0.00),
                .init(color: .white.opacity(0.22), location: 0.40),
                .init(color: .white.opacity(0.80), location: 0.50),
                .init(color: .white.opacity(0.22), location: 0.60),
                .init(color: .white.opacity(0.00), location: 1.00)
            ]),
            startPoint: .leading, endPoint: .trailing
        )
        .frame(height: 140)
        .offset(x: xOffset)
        .blur(radius: 6)
    }
}

// MARK: - Ribbon bar filled by progress (0...1)
private struct ProgressRibbonBar: View {
    let progress: CGFloat  // 0...1

    var body: some View {
        ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [IconPalette.roadCream, IconPalette.orangeAccent],
                        startPoint: .leading, endPoint: .trailing
                    )
                )
                .opacity(0.85)
                .overlay( Capsule().strokeBorder(.white.opacity(0.10), lineWidth: 1) )
                .shadow(color: .black.opacity(0.08), radius: 6, y: 4)
                .mask(
                    GeometryReader { g in
                        Rectangle()
                            .frame(width: max(1, g.size.width * min(1, progress)))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                )
        }
    }
}

// MARK: - Icon palette (match your app icon)
private enum IconPalette {
    static let skyBlue      = Color(red: 0.08, green: 0.55, blue: 0.95)
    static let cyanBlue     = Color(red: 0.00, green: 0.64, blue: 0.96)
    static let orangeAccent = Color(red: 1.00, green: 0.60, blue: 0.10)
    static let roadCream    = Color(red: 0.96, green: 0.88, blue: 0.72)
}
