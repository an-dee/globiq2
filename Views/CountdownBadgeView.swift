//
//  CountdownBadgeView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI

struct CountdownBadgeView: View {
    let remainingSec: Int
    var body: some View {
        Label(TimeUtils.formatMMSS(remainingSec), systemImage: "timer")
            .labelStyle(.titleAndIcon)
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .shadow(radius: 1)
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(.green, lineWidth: 0))
    }
}
