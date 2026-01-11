
//
//  FancyCountdownBar.swift
//

import SwiftUI

/// A fancy, animated countdown bar for the preview/fullscreen.
/// - Gradient fill (green→yellow→red), animated sheen & edge spark (Reduce Motion aware),
///   rounded corners, ticks, and accessible value text.
/// - Center it by constraining its width and wrapping with a container.
struct FancyCountdownBar: View {
    let remainingSec: Int
    let durationSec: Int
    var height: CGFloat = 12
    var tickEvery: Int = 15       // set to 30 for fewer ticks

    /// When true, the bar glows briefly (e.g., when a peer submits and time clamps to 30s).
    var pulse: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fraction: CGFloat {
        guard durationSec > 0 else { return 0 }
        return max(0, min(1, CGFloat(remainingSec) / CGFloat(durationSec)))
    }
    private var remainingText: String {
        let s = max(0, remainingSec)
        return String(format: "%02d:%02d", s/60, s%60)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = max(6, height)
            let fillW = max(0, w * fraction)

            ZStack(alignment: .leading) {
                // --- Track -------------------------------------------------------------
                RoundedRectangle(cornerRadius: h/2, style: .continuous)
                    .fill(Color.secondary.opacity(0.15))
                    .overlay(
                        TicksView(total: durationSec, step: tickEvery)
                            .stroke(Color.secondary.opacity(0.25), lineWidth: 0.5)
                            .clipShape(RoundedRectangle(cornerRadius: h/2, style: .continuous))
                    )

                // --- Filled segment ----------------------------------------------------
                if fillW > 0 {
                    RoundedRectangle(cornerRadius: h/2, style: .continuous)
                        .fill(LinearGradient(colors: gradientColors(for: fraction),
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: fillW)
                        .overlay(
                            // Sheen (disabled with Reduce Motion)
                            Group {
                                if !reduceMotion {
                                    Sheen()
                                        .frame(width: 80, height: h)
                                        .offset(x: max(0, fillW - 80))
                                        .blendMode(.plusLighter)
                                        .opacity(0.30)
                                }
                            }
                        )
                        .overlay(
                            // Leading spark (soft pulse) — disabled with Reduce Motion
                            Group {
                                if !reduceMotion {
                                    Spark()
                                        .offset(x: max(6, fillW - 6) - 6)
                                        .shadow(color: .white.opacity(0.55), radius: 3)
                                        .opacity(0.9)
                                }
                            }
                        )
                        .mask(
                            // Mask again to ensure overlays never bleed past corners
                            RoundedRectangle(cornerRadius: h/2, style: .continuous)
                                .frame(width: fillW)
                        )
                        .animation(.spring(response: 0.35, dampingFraction: 0.88), value: fillW)
                }
            }
            .frame(height: h)
            .background(.ultraThinMaterial,
                        in: RoundedRectangle(cornerRadius: max(10, h/2), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: max(10, h/2), style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            )
            // 🔔 pulse glow over the bar (brief)
            .overlay(
                RoundedRectangle(cornerRadius: max(10, h/2), style: .continuous)
                    .stroke(Color.orange.opacity(pulse ? 0.8 : 0.0), lineWidth: pulse ? 3 : 0)
                    .animation(.easeOut(duration: 0.45), value: pulse)
            )
            .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Time remaining"))
            .accessibilityValue(Text("\(remainingText), \(Int(fraction * 100)) percent"))
        }
        // Keeps enough room for the drop shadows and sheen
        .frame(height: height + 10)
    }

    // MARK: - Helpers

    /// Stronger green when > 50%, shift to yellow → red near zero.
    private func gradientColors(for fraction: CGFloat) -> [Color] {
        switch fraction {
        case 0.66...1.0:
            return [Color.green.opacity(0.95), Color.green.opacity(0.75)]
        case 0.33..<0.66:
            return [Color.yellow.opacity(0.95), Color.orange.opacity(0.85)]
        default:
            return [Color.orange.opacity(0.95), Color.red.opacity(0.85)]
        }
    }
}

/// Subtle sheen that slides across the filled segment.
private struct Sheen: View {
    @State private var move = false
    var body: some View {
        LinearGradient(colors: [.clear, .white.opacity(0.65), .clear],
                       startPoint: .leading, endPoint: .trailing)
            .mask(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .offset(x: move ? 0 : -80)
            .animation(.linear(duration: 1.6).repeatForever(autoreverses: false), value: move)
            .onAppear { move = true }
            .allowsHitTesting(false)
    }
}

/// A soft pulsing dot at the leading edge.
private struct Spark: View {
    @State private var pulse = false
    var body: some View {
        Circle()
            .fill(Color.white)
            .frame(width: 6, height: 6)
            .scaleEffect(pulse ? 1.15 : 0.9)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
            .onAppear { pulse = true }
            .allowsHitTesting(false)
    }
}

/// Evenly spaced tick marks across the full track width.
private struct TicksView: Shape {
    let total: Int
    let step: Int

    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard total > 0, step > 0 else { return p }
        let ticks = max(1, total / step)
        for i in 1..<ticks {
            let x = rect.minX + rect.width * CGFloat(i) / CGFloat(ticks)
            p.move(to: CGPoint(x: x, y: rect.minY))
            p.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        return p
    }
}
