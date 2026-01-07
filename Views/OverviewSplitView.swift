//
//  OverviewSplitView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI
import MapKit
import CoreLocation

/// Overview screen showing a Look Around preview at the top
/// and a world map at the bottom. The split can be dragged.
struct OverviewSplitView: View {
    let location: Location
    var guess: CLLocationCoordinate2D? = nil
    var showsControls: Bool = true
    
    // Draggable split (0.0...1.0). Default ~58% for the preview.
    @State private var split: CGFloat = 0.58
    
    // Bottom map camera starts as "world"
    @State private var mapPosition: MapCameraPosition = {
        let world = MKCoordinateRegion(
            center: .init(latitude: 0, longitude: 0),
            span: MKCoordinateSpan(latitudeDelta: 120, longitudeDelta: 120)
        )
        return .region(world)
    }()
    
    // Drag handle state
    @State private var dragOffset: CGFloat = 0
    
    var body: some View {
        GeometryReader { geo in
            let totalH = geo.size.height
            let minTop = totalH * 0.35     // prevent collapsing the preview too much
            let maxTop = totalH * 0.80     // keep some room for the map
            let topH  = clamp(split * totalH + dragOffset, minTop, maxTop)
            let bottomH = totalH - topH
            
            VStack(spacing: 0) {
                // --------- TOP: Look Around preview (embedded) ----------
                LookAroundViewRepresentable(
                    location: location,
                    fallbackToSatelliteIfUnavailable: true, remainingSec: 120,
                    durationSec: 120
                )
                .frame(height: topH)
                .overlay(alignment: .topLeading) {
                    // Lightweight label
                    Label("Preview", systemImage: "viewfinder")
                        .font(.footnote.weight(.semibold))
                        .padding(8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(8)
                }
                .overlay(alignment: .bottom) {
                    // Drag handle
                    Handle()
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in dragOffset = value.translation.height }
                                .onEnded { value in
                                    // settle the new split
                                    let proposed = clamp((topH + value.predictedEndTranslation.height)/totalH, 0.35, 0.80)
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) {
                                        split = proposed
                                        dragOffset = 0
                                    }
                                }
                        )
                        .padding(.bottom, 2)
                }
                
                
                // --------- BOTTOM: Interactive world map ----------
                Map(position: $mapPosition, interactionModes: .all) {
                    // Target marker (optional — helpful during development)
                    Annotation(location.name, coordinate: location.coordinate) {
                        Capsule()
                            .fill(.blue.opacity(0.9))
                            .frame(width: 10, height: 10)
                    }
                    // Your guess marker if you want to show it
                    if let g = guess {
                        Annotation("Your guess", coordinate: g) {
                            ZStack {
                                Circle().fill(Color.orange).frame(width: 12, height: 12)
                                Circle().stroke(Color.white, lineWidth: 2).frame(width: 16, height: 16)
                            }
                        }
                    }
                }
                .frame(height: bottomH)
                .mapStyle(.imagery(elevation: .flat))          // nice satellite at-a-glance
                .overlay(alignment: .topLeading) {
                    Label("World Map", systemImage: "globe")
                        .font(.footnote.weight(.semibold))
                        .padding(8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(8)
                }
                .mapControls {
                    if showsControls {
                        MapCompass()
                        MapPitchToggle()
                        MapScaleView()
                    }
                }
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .navigationTitle("Overview")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Minimal handle view for the draggable split
private struct Handle: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(.secondary.opacity(0.6))
            .frame(width: 46, height: 6)
            .padding(.vertical, 8)
            .background(
                Rectangle().fill(.ultraThinMaterial).frame(height: 24)
            )
    }
}

// Simple clamp helper
private func clamp<T: Comparable>(_ value: T, _ minV: T, _ maxV: T) -> T {
    max(minV, min(value, maxV))
}
