//
//  ViewControllerResolver.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI
import UIKit

/// Provides a UIKit presenter VC to SwiftUI so we can present Game Center controllers.
struct ViewControllerResolver: UIViewControllerRepresentable {
    let onResolve: (UIViewController) -> Void
    
    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIViewController()
        // Resolve asynchronously so SwiftUI hierarchy is ready
        DispatchQueue.main.async { onResolve(vc) }
        return vc
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        // no-op
    }
}

