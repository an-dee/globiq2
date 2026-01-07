import SwiftUI
import UIKit

/// Multi-window aware HUD overlay service.
/// Attaches a top-right countdown chip to ALL visible windows in foreground scenes,
/// and keeps it reattached when the key window changes or scenes become active.
@MainActor
final class HUDOverlayService {
    static let shared = HUDOverlayService()
    
    private var hosts: [UIWindow: UIHostingController<TimerHUD>] = [:]
    private var containers: [UIWindow: UIView] = [:]
    private var debugBorder: Bool = false      // set to true to see a green outline while testing
    
    private init() {
        // Track window changes and app foregrounding
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(handleDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification,
                                               object: nil)
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(handleWindowKeyChanged),
                                               name: UIWindow.didBecomeKeyNotification,
                                               object: nil)
    }
    
    // MARK: - Public API
    
    /// Show/update the chip with given seconds across all foreground windows.
    func show(seconds: Int) {
        guard seconds > 0 else { hide(); return }
        let windows = foregroundWindows()
        ensureAttachments(to: windows)
        
        for (_, host) in hosts {
            host.rootView = TimerHUD(seconds: seconds, debugBorder: debugBorder)
        }
        // Make sure containers are visible and on top
        for (win, container) in containers {
            container.isHidden = false
            win.bringSubviewToFront(container)
        }
    }
    
    /// Remove the HUD from all windows.
    func hide() {
        for (_, host) in hosts { host.view.removeFromSuperview() }
        for (_, container) in containers { container.removeFromSuperview() }
        hosts.removeAll()
        containers.removeAll()
    }
    
    // MARK: - Observers
    
    @objc private func handleDidBecomeActive() {
        // App returned to foreground; refresh attachments
        let windows = foregroundWindows()
        ensureAttachments(to: windows)
    }
    
    @objc private func handleWindowKeyChanged(_ note: Notification) {
        // Key window changed (e.g., fullscreen viewer appeared); refresh attachments
        let windows = foregroundWindows()
        ensureAttachments(to: windows)
    }
    
    // MARK: - Internal
    
    private func ensureAttachments(to windows: [UIWindow]) {
        // Remove attachments for windows no longer visible
        let current = Set(containers.keys)
        let target = Set(windows)
        let toRemove = current.subtracting(target)
        for win in toRemove {
            hosts[win]?.view.removeFromSuperview()
            containers[win]?.removeFromSuperview()
            hosts.removeValue(forKey: win)
            containers.removeValue(forKey: win)
        }
        
        // Add attachments for new windows
        for win in windows where containers[win] == nil {
            attach(to: win)
        }
    }
    
    private func attach(to window: UIWindow) {
        let container = UIView()
        container.backgroundColor = .clear
        container.isUserInteractionEnabled = false
        container.translatesAutoresizingMaskIntoConstraints = false
        
        let host = UIHostingController(rootView: TimerHUD(seconds: 0, debugBorder: debugBorder))
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        
        window.addSubview(container)
        container.addSubview(host.view)
        
        // Pin container & host to SAFE AREA so the chip sits correctly in notched devices
        let guide = window.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            container.topAnchor.constraint(equalTo: guide.topAnchor),
            container.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            
            host.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: container.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        
        // Bring to front within the window
        window.bringSubviewToFront(container)
        
        if debugBorder {
            container.layer.borderColor = UIColor.systemGreen.cgColor
            container.layer.borderWidth = 1
        }
        
        containers[window] = container
        hosts[window] = host
    }
    
    private func foregroundWindows() -> [UIWindow] {
        // Gather all windows from foreground-active scenes
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap { scene in
                scene.windows.filter { !$0.isHidden && $0.alpha > 0.0 }
            }
        print("HUD windows:", windows.count)
      
        return windows
    }
}

/// Top-right HUD view. Uses your app's CountdownBadgeView.
private struct TimerHUD: View {
    let seconds: Int
    var debugBorder: Bool
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.clear.ignoresSafeArea()
            CountdownBadgeView(remainingSec: seconds)
                .padding(.top, 8)
                .padding(.trailing, 8)
                .allowsHitTesting(false)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(debugBorder ? Color.green : Color.clear, lineWidth: 1)
                )
        }
    }
}
