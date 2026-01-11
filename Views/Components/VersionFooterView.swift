//
//  VersionFooterView.swift
//  globiq
//
//  Created by Andreas Lidzba on 07.01.26.
//



import SwiftUI

struct VersionFooterView: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("v\(version) (\(build))")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(Color.clear)
        .accessibilityLabel("Version \(version), build \(build)")
    }
}
