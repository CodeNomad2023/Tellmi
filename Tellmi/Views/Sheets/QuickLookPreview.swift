//
//  QuickLookPreview.swift
//  Tellmi
//
//  Quick Look preview for files with "Open in..." support
//

import SwiftUI
import QuickLook

struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL
    @Environment(\.dismiss) var dismiss
    
    func makeUIViewController(context: Context) -> UINavigationController {
        let previewController = QLPreviewController()
        previewController.dataSource = context.coordinator
        previewController.delegate = context.coordinator
        
        // Add "Open in..." button (shows Copy to Excel, Word, etc.)
        let openButton = UIBarButtonItem(
            image: UIImage(systemName: "square.and.arrow.up.on.square"),
            style: .plain,
            target: context.coordinator,
            action: #selector(Coordinator.openInExternalApp)
        )
        previewController.navigationItem.rightBarButtonItem = openButton
        
        let navController = UINavigationController(rootViewController: previewController)
        return navController
    }
    
    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {
        // No update needed
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }
    
    class Coordinator: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
        let url: URL
        weak var previewController: QLPreviewController?
        
        init(url: URL) {
            self.url = url
        }
        
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int {
            self.previewController = controller
            return 1
        }
        
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            return url as QLPreviewItem
        }
        
        @objc func openInExternalApp() {
            let documentController = UIDocumentInteractionController(url: url)
            
            // Use presentOpenInMenu specifically (shows "Copy to Excel", "Copy to Word", etc.)
            if let viewController = previewController {
                documentController.presentOpenInMenu(
                    from: viewController.view.bounds,
                    in: viewController.view,
                    animated: true
                )
            }
        }
    }
}
