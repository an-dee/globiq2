
//
//  TopLogoBar.swift
//  globiq
//
//  Created by Andreas Lidzba on 08.01.26.
//

import SwiftUI

// MARK: - Icon palette (adjust if needed to match your icon exactly)
private enum IconTheme {
    static let skyBlue   = Color(red: 0.08, green: 0.55, blue: 0.95)   // top-left blue
    static let cyanBlue  = Color(red: 0.00, green: 0.64, blue: 0.96)   // cyan/blue
    static let orange    = Color(red: 1.00, green: 0.60, blue: 0.10)   // tile/orange
    static let roadCream = Color(red: 0.96, green: 0.88, blue: 0.72)   // road ribbon
    static let redPin    = Color(red: 0.98, green: 0.25, blue: 0.20)   // pin (not used in bg but here for future)
}

// MARK: - Creative header background (gradient + very soft animated wash + ribbon accent)
private struct CreativeHeaderBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The fixed bar height we’re masking to (keeps animation contained)
    let barHeight: CGFloat

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate

            ZStack {
                // Base gradient (light/dark friendly) using icon blues
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color(.sRGB, red: 0.09, green: 0.10, blue: 0.14, opacity: 1),
                           Color(.sRGB, red: 0.14, green: 0.16, blue: 0.20, opacity: 1)]
                        : [IconTheme.skyBlue, IconTheme.cyanBlue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Subtle aurora wash—gentle rotation; disabled when Reduce Motion is ON
                AngularGradient(
                    colors: [
                        IconTheme.cyanBlue.opacity(0.28),
                        IconTheme.skyBlue.opacity(0.24),
                        IconTheme.orange.opacity(0.18),
                        IconTheme.cyanBlue.opacity(0.24)
                    ],
                    center: .center
                )
                .blur(radius: 34)
                .scaleEffect(1.08)
                .rotationEffect(.degrees(reduceMotion ? 0 : sin(t * 0.10) * 5))

                // Thin route ribbon accent hugging the bottom edge of the bar
                HeaderRibbonAccent()
                    .stroke(
                        LinearGradient(
                            colors: [IconTheme.roadCream.opacity(0.85), IconTheme.orange.opacity(0.65)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 3, lineJoin: .round)
                    )
                    .frame(height: barHeight)
                    .padding(.bottom, 1) // sit right above the bottom divider
                    .alignmentGuide(.bottom) { d in d[.bottom] }
            }
            // Clip the whole thing to bar height so the gradient stays within the header
            .frame(height: barHeight)
            .clipped()
        }
    }
}

// MARK: - A gentle ribbon curve (drawn as a path across the bar)
private struct HeaderRibbonAccent: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let y = rect.maxY - 6  // near bottom edge
        let w = rect.width

        // A gentle S-curve from left to right
        p.move(to: CGPoint(x: rect.minX - 16, y: y))
        p.addCurve(
            to: CGPoint(x: rect.maxX + 16, y: y - 4),
            control1: CGPoint(x: w * 0.25, y: y - 20),
            control2: CGPoint(x: w * 0.75, y: y + 12)
        )
        return p
    }
}

/// A compact, HIG-friendly top bar with a back chevron, your app logo (asset "logo"),
/// and a small mode label. Height is fixed to 44pt.
/// - Shows a confirmation alert on back by default (customizable).
struct TopLogoBar: View {
    let modeLabel: String
    var onBack: () -> Void

    /// Enable/disable confirmation when tapping back (default: true)
    var confirmOnBack: Bool = true

    /// Optional custom texts for the confirmation alert (defaults provided)
    var backTitle: String? = nil
    var backMessage: String? = nil
    var backConfirmLabel: String = "Leave"
    var backCancelLabel: String = "Cancel"

    // MARK: - UI constants
    private let barHeight: CGFloat = 44
    private let arrowSize: CGFloat = 20
    private let logoHeight: CGFloat = 24   // larger logo
    private let modeSize: CGFloat  = 17

    @State private var showBackConfirm = false

    var body: some View {
        ZStack {
            // ✨ Modern, creative background that matches the app icon
            CreativeHeaderBackground(barHeight: barHeight)

            HStack(spacing: 10) {
                // Back — 44×44 tap target with optional confirmation
                Button {
                    if confirmOnBack {
                        showBackConfirm = true
                    } else {
                        onBack()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: arrowSize, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: barHeight, height: barHeight)
                        .contentShape(Rectangle())
                        .accessibilityLabel("Back")
                        .accessibilityHint("Go back to the previous screen")
                }
                .buttonStyle(.plain)

                // New logo (larger)
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: logoHeight)
                    .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
                    .accessibilityLabel("globiq logo")

                // Mode label
                Text("· \(modeLabel)")
                    .font(.system(size: modeSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92)) // reads well on the gradient
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer()
            }
            .padding(.horizontal, 8)
            .frame(height: barHeight)
        }
        .overlay(Divider(), alignment: .bottom)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Back, globiq \(modeLabel)")
        // Confirmation alert
        .alert(
            backAlertTitle,
            isPresented: $showBackConfirm
        ) {
            Button(backCancelLabel, role: .cancel) { }
            Button(backConfirmLabel, role: .destructive) {
                onBack()
            }
        } message: {
            if let msg = backAlertMessage {
                Text(msg)
            }
        }
    }

    // MARK: - Helpers
    private var backAlertTitle: String {
        backTitle ?? "Leave \(modeLabel.capitalized)?"
    }
    private var backAlertMessage: String? {
        backMessage ?? "Are you sure you want to go back?"
    }
}
