//
//  OverviewSplitContainer.swift
//  globiq
//
//  Created by Andreas Lidzba on 05.01.26.
//



import SwiftUI

/// A fixed-ratio split container (top/bottom) — no gestures, no movable bar.
struct OverviewSplitContainer__deprecated2<Top: View, Bottom: View>: View {
    let topRatio: CGFloat
    @ViewBuilder var top: () -> Top
    @ViewBuilder var bottom: () -> Bottom

    init(topRatio: CGFloat = 0.40,
         @ViewBuilder top: @escaping () -> Top,
         @ViewBuilder bottom: @escaping () -> Bottom) {
        self.topRatio = max(0.1, min(topRatio, 0.9)) // guard against extremes
        self.top = top
        self.bottom = bottom
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                top()
                    .frame(height: geo.size.height * topRatio)
                    .clipped()

                Divider().opacity(0.15)

                bottom()
                    .frame(height: geo.size.height * (1 - topRatio))
                    .clipped()
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}
