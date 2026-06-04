// ─────────────────────────────────────────
// FILE: BMO Vault/ShareExtension/ShareViewController.swift
// TARGET: Share Extension
// ─────────────────────────────────────────
//
// Manual Xcode setup:
// 1. Add Share Extension target in Xcode: File -> New -> Target -> Share Extension.
// 2. Set Deployment Target to match the main app, iOS 16 or newer.
// 3. Add App Groups to BOTH targets:
//    Signing & Capabilities -> + Capability -> App Groups -> group.com.bmovault.shared.
// 4. Set NSExtensionPrincipalClass in Info.plist and remove storyboard references.
// 5. Add URLBookmark.swift to BOTH targets in Target Membership.
// 6. Add the bmovault:// URL scheme to the main app Info.plist.
// 7. Verify group.com.bmovault.shared matches in both entitlements files and all containerURL calls.

import SwiftUI
import UIKit

final class ShareViewController: UIViewController {
    private var hostingController: UIHostingController<ShareView>?

    override func viewDidLoad() {
        super.viewDidLoad()

        let viewModel = ShareExtensionViewModel(extensionContext: extensionContext)
        let shareView = ShareView(
            viewModel: viewModel,
            onCancel: { [weak self] in
                self?.extensionContext?.cancelRequest(withError: ShareExtensionError.cancelled)
            },
            onDone: { [weak self] in
                self?.extensionContext?.completeRequest(returningItems: nil)
            }
        )

        let hostingController = UIHostingController(rootView: shareView)
        hostingController.view.backgroundColor = .clear

        addChild(hostingController)
        view.addSubview(hostingController.view)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hostingController.view.topAnchor.constraint(equalTo: view.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        hostingController.didMove(toParent: self)
        self.hostingController = hostingController
    }
}

private enum ShareExtensionError: LocalizedError {
    case cancelled

    var errorDescription: String? {
        "Share was cancelled."
    }
}
