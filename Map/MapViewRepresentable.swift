//
//  MapViewRepresentable.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI
import MapKit

/// UIViewRepresentable wrapping MKMapView to satisfy PoC requirements:
/// - interactive (pan + zoom)
/// - centered on a random coordinate from locations.json
/// - uses zoomHint to set a reasonable camera distance
/// - NO street/city labels (uses MKImageryMapConfiguration)
/// - Bottom Apple attribution hidden via overlay (in SingleplayerView)
struct MapViewRepresentable: UIViewRepresentable {
    let location: Location
    
    func makeCoordinator() -> Coordinator {
        Coordinator(location: location)
    }
    
    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        
        // Use imagery (satellite) configuration to avoid street/city labels completely.
        if #available(iOS 16.0, *) {
            let cfg = MKImageryMapConfiguration(elevationStyle: .flat)
            mapView.preferredConfiguration = cfg
        } else {
            // Fallback: near equivalent older mapType
            mapView.mapType = .satellite
        }
        
        mapView.delegate = context.coordinator
        
        // Interactivity:
        mapView.isZoomEnabled = true
        mapView.isScrollEnabled = true
        mapView.isRotateEnabled = true
        mapView.isPitchEnabled = true
        
        // Hide UI adornments:
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.showsUserLocation = false
        
        // Exclude POIs for cleaner image
        if #available(iOS 13.0, *) {
            mapView.pointOfInterestFilter = .excludingAll
        }
        
        // Apply camera based on location + zoomHint
        context.coordinator.applyCamera(on: mapView)
        
        // Attempt to hide any residual UILabels created by MapKit (e.g., legal attributions)
        // Note: Street/city labels are not regular UILabels; they are part of the tile rendering.
        // We use imagery to ensure none are visible in the map content itself.
        context.coordinator.hideUIKitLabels(in: mapView)
        
        return mapView
    }
    
    func updateUIView(_ uiView: MKMapView, context: Context) {
        // If location changes (not in this PoC), reapply camera
        context.coordinator.applyCamera(on: uiView)
        context.coordinator.hideUIKitLabels(in: uiView)
    }
    
    
    // MARK: - Coordinator
    final class Coordinator: NSObject, MKMapViewDelegate {
        let location: Location
        
        init(location: Location) {
            self.location = location
        }
        
        func applyCamera(on mapView: MKMapView) {
            let center = location.coordinate
            
            // Approximate camera distance from zoomHint.
            // You can tune the base and exponent to match the feel you want.
            let distance = cameraDistance(for: location.zoomHint)
            
            // Use MKMapCamera for a modern camera feel.
            print ("-----> applying camera: center \(center), distance \(distance)m")
            let camera = MKMapCamera()
            camera.centerCoordinate = center
            camera.centerCoordinateDistance = distance
            camera.pitch = 0 // flat; you can adjust if you prefer some tilt
            camera.heading = 0
            
            mapView.setCamera(camera, animated: false)
        }
        
        func cameraDistance(for zoomHint: Double) -> CLLocationDistance {
            // A simple heuristic: zoomHint 14 ~ 1500m; each step +/- doubles/halves distance
            // 16 -> ~375m, 12 -> ~6000m, etc.
            let base: Double = 1500
            let delta = 14.0 - zoomHint
            let distance = base * pow(2.0, delta)
            return max(50, distance) // clamp to a sensible minimum
        }
        
        /// Tries to hide UILabels inside MKMapView (e.g., legal attribution).
        /// This does NOT affect vector-rendered street/city labels—which we avoid by using imagery configuration.
        func hideUIKitLabels(in view: UIView) {
            // Sweep through the subview hierarchy and hide any UILabels
            // that commonly represent the legal/attribution footer.
            func sweep(_ v: UIView) {
                for sub in v.subviews {
                    if let label = sub as? UILabel {
                        // You can be stricter here if you find specific texts like "Legal" or "Apple"
                        // For PoC, hide all labels inside the MKMapView hierarchy.
                        label.alpha = 0.0
                        label.isHidden = true
                    }
                    sweep(sub)
                }
            }
            sweep(view)
        }
        
        // Optional: keep hiding after layout changes.
        func mapViewDidFinishRenderingMap(_ mapView: MKMapView, fullyRendered: Bool) {
            hideUIKitLabels(in: mapView)
        }
        
        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            hideUIKitLabels(in: mapView)
        }
    }
}
