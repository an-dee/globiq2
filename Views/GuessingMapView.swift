
import SwiftUI
import MapKit
import CoreLocation

struct GuessingMapView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: GuessingViewModel
    
    /// Show a live countdown while the sheet is fullscreen.
    let remainingSec: Int?
    let onConfirm: (CLLocationCoordinate2D) -> Void
    
    init(
        target: CLLocationCoordinate2D,
        remainingSec: Int? = nil,
        onConfirm: @escaping (CLLocationCoordinate2D) -> Void
    ) {
        _vm = StateObject(wrappedValue: GuessingViewModel(target: target))
        self.remainingSec = remainingSec
        self.onConfirm = onConfirm
    }
    
    var body: some View {
        NavigationStack {
            MapReader { proxy in
                ZStack {
                    Map(position: $cameraPosition, interactionModes: .all) {
                        if let guess = vm.guess {
                            Annotation("Your guess", coordinate: guess) {
                                ZStack {
                                    Circle().fill(Color.blue.opacity(0.9)).frame(width: 18, height: 18)
                                    Circle().stroke(Color.white, lineWidth: 2).frame(width: 22, height: 22)
                                }
                                .accessibilityLabel("Your guess")
                            }
                        }
                    }
                    .ignoresSafeArea() // full bleed map
                    
                    // Tap to place a pin
                    .gesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                let pt = value.location
                                if let coord = proxy.convert(pt, from: .local) {
                                    vm.setGuess(coord)
                                }
                            }
                    )
                }
            }
            .toolbarTitleDisplayMode(.inline)
            .navigationTitle("Place Your Guess")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Confirm") {
                        if let coord = vm.guess {
                            onConfirm(coord)
                            dismiss()
                        }
                    }
                    .disabled(vm.guess == nil)
                }
            }
            // Hide only the navigation bar background so our overlay chip stays visually clear
            .toolbarBackground(.hidden, for: .navigationBar)
            
        }
        // 🔸 Always-visible countdown chip on top of everything
        .overlay(alignment: .topTrailing) {
            if let remainingSec, remainingSec > 0 {
                CountdownBadgeView(remainingSec: remainingSec)
                    .padding(.top, 12)
                    .padding(.trailing, 12)
                    .allowsHitTesting(false)
                    .zIndex(1000)
            }
        }
    }
    
    // MARK: - Camera (current MapKit SwiftUI APIs)
    @State private var cameraPosition: MapCameraPosition = {
        let world = MKCoordinateRegion(
            center: .init(latitude: 0, longitude: 0),
            span: MKCoordinateSpan(latitudeDelta: 120, longitudeDelta: 120)
        )
        return .region(world)
    }()
}
