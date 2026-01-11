//
//  AuroraSplashBackground.swift
//  globiq
//
//  Created by Andreas Lidzba on 07.01.26.
//



import SwiftUI

/// Animated aurora blobs for the splash (Canvas + TimelineView).
/// Efficient and fully vector, adapts to light/dark themes.
struct AuroraSplashBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TimelineView(.animation) { context in
            Canvas { gc, size in
                // Colors adapt slightly to theme
                let base = scheme == .dark
                    ? [Color.indigo, Color.purple, Color.blue, Color.mint]
                    : [Color.cyan, Color.indigo, Color.purple, Color.mint]

                // Animate centers with sin/cos in normalized coordinates
                let t = context.date.timeIntervalSinceReferenceDate
                func pt(_ phase: Double, _ radiusPct: CGFloat) -> CGPoint {
                    // circular motion over time
                    let x = 0.5 + 0.28 * cos(phase + t * 0.35)
                    let y = 0.5 + 0.24 * sin(phase + t * 0.29)
                    return CGPoint(x: x * size.width, y: y * size.height)
                }

                // Draw several blurred radial gradients
                let circles: [(CGPoint, CGFloat, Color, Color)] = [
                    (pt(0.0, 0.38), size.minDimension * 0.60, base[0].opacity(0.55), base[0].opacity(0.05)),
                    (pt(1.4, 0.33), size.minDimension * 0.52, base[1].opacity(0.45), base[1].opacity(0.05)),
                    (pt(2.2, 0.30), size.minDimension * 0.48, base[2].opacity(0.40), base[2].opacity(0.05)),
                    (pt(3.1, 0.28), size.minDimension * 0.46, base[3].opacity(0.38), base[3].opacity(0.05))
                ]

                for (center, radius, c0, c1) in circles {
                    let shading = GraphicsContext.Shading.radialGradient(
                        Gradient(colors: [c0, c1]),
                        center: center,
                        startRadius: 0,
                        endRadius: radius
                    )
                    gc.fill(Path(ellipseIn: CGRect(x: center.x - radius,
                                                   y: center.y - radius,
                                                   width: radius * 2,
                                                   height: radius * 2)),
                             with: shading)
                }

                // Soft overall background to avoid harsh edges
                let colors = scheme == .dark
                    ? [Color(.sRGB, red: 0.07, green: 0.08, blue: 0.11, opacity: 1),
                       Color(.sRGB, red: 0.12, green: 0.14, blue: 0.18, opacity: 1)]
                    : [Color(white: 0.96), Color(white: 0.90)]

                let shading = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: colors),
                    startPoint: .zero,
                    endPoint: CGPoint(x: size.width, y: size.height)
                )
                gc.fill(Path(CGRect(origin: .zero, size: size)), with: shading)
            }
        }
    }
}

private extension CGSize {
    var minDimension: CGFloat { min(width, height) }
}
