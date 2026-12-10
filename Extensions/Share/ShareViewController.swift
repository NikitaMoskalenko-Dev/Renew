import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Receives shared text (a receipt or renewal email, a web page) and shows a form filled from it.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Task { @MainActor [weak self] in
            guard let self else { return }
            let text = await sharedText()
            let model = ShareFormModel(text: text, catalog: .bundled, now: .now, calendar: .current)
            let context = extensionContext
            let form = ShareFormView(model: model) { saved in
                if saved {
                    context?.completeRequest(returningItems: nil)
                } else {
                    context?.cancelRequest(withError: CocoaError(.userCancelled))
                }
            }
            let host = UIHostingController(rootView: form)
            addChild(host)
            host.view.frame = view.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(host.view)
            host.didMove(toParent: self)
        }
    }

    /// All shared text joined, plain text first, then a shared link.
    private func sharedText() async -> String {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        var parts: [String] = []
        for item in extensionContext?.inputItems as? [NSExtensionItem] ?? [] {
            if let body = item.attributedContentText?.string, !body.isEmpty { parts.append(body) }
            if let title = item.attributedTitle?.string, !title.isEmpty { parts.append(title) }
        }
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
               let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                parts.append(text)
            } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                      let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
                parts.append(url.absoluteString)
            }
        }
        var seen = Set<String>()
        return parts.filter { seen.insert($0).inserted }.joined(separator: "\n")
    }
}
