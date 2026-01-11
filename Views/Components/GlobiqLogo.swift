//
//  GlobiqLogo.swift
//  globiq
//
//  Created by Andreas Lidzba on 07.01.26.
//



import SwiftUI

/// A reusable, non-animated multi-gradient "globiq" logo.
/// - Parameter size: Base font size for the wordmark.
public struct GlobiqLogo: View {
    public let size: CGFloat
    public init(size: CGFloat) { self.size = size }

    private let palette: [Color] = [
        Color.cyan, Color.blue, Color.indigo, Color.purple, Color.pink, Color.mint, Color.cyan
    ]

    public var body: some View {
        let gradient = LinearGradient(
            gradient: Gradient(colors: palette),
            startPoint: .leading, endPoint: .trailing
        )

        Text("globiq")
            .font(.system(size: size, weight: .black))
            .tracking(0.4)
            .foregroundStyle(gradient)
            .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
            // Subtle top highlight for depth (still non-animated):
            .overlay {
                Text("globiq")
                    .font(.system(size: size, weight: .black))
                    .tracking(0.4)
                    .foregroundStyle(
                        LinearGradient(colors: [Color.white.opacity(0.25), .clear],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .blendMode(.plusLighter)
                    .mask(
                        Text("globiq")
                            .font(.system(size: size, weight: .black))
                            .tracking(0.4)
                    )
            }
            .accessibilityLabel("globiq")
    }
}
