import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    private var sourceText = ""
    private var sourceURL: String?
    private var imageData: Data?
    private var sawImage = false
    private var sourceLabel: UILabel!
    private var noteField: UITextView!
    private var errorLabel: UILabel!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let title = UILabel(); title.text = "In Album sammeln"; title.font = .preferredFont(forTextStyle: .title2)
        sourceLabel = UILabel(); sourceLabel.textColor = .secondaryLabel; sourceLabel.numberOfLines = 3; sourceLabel.font = .preferredFont(forTextStyle: .subheadline)
        noteField = UITextView(); noteField.font = .preferredFont(forTextStyle: .body); noteField.layer.borderWidth = 0.5; noteField.layer.cornerRadius = 8; noteField.accessibilityLabel = "Optionale Nachricht"
        errorLabel = UILabel(); errorLabel.textColor = .systemRed; errorLabel.numberOfLines = 0; errorLabel.font = .preferredFont(forTextStyle: .footnote)
        let saveButton = UIButton(type: .system); saveButton.setTitle("In Album sammeln", for: .normal); saveButton.titleLabel?.font = .preferredFont(forTextStyle: .headline); saveButton.addTarget(self, action: #selector(ShareViewController.save), for: .touchUpInside)
        let cancelButton = UIButton(type: .system); cancelButton.setTitle("Abbrechen", for: .normal); cancelButton.addTarget(self, action: #selector(ShareViewController.cancel), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [title, sourceLabel, noteField, errorLabel, saveButton, cancelButton]); stack.axis = .vertical; stack.spacing = 14; stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack); NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20), stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20), stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20), noteField.heightAnchor.constraint(greaterThanOrEqualToConstant: 90)])
        Task { await loadInput() }
    }

    private func loadInput() async {
        guard let extensionItem = extensionContext?.inputItems.first as? NSExtensionItem else { showError(ShareInboxError.invalidInput); return }
        var link: String?
        var text: String?
        for provider in extensionItem.attachments ?? [] {
            if link == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier), let item = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) {
                if let url = item as? URL, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                    link = url.absoluteString
                    if text == nil { text = url.absoluteString }
                } else if let value = item as? String, let url = ShareInput.firstURL(in: value) {
                    link = url.absoluteString
                    if text == nil { text = value }
                }
            }
            if text == nil, provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier), let item = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier), let value = item as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                text = value
            }
            if imageData == nil, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                sawImage = true
                if let item = try? await provider.loadItem(forTypeIdentifier: UTType.image.identifier) {
                    imageData = Self.jpegData(from: item)
                }
            }
        }
        if link == nil, let text, let url = ShareInput.firstURL(in: text) { link = url.absoluteString }
        if (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let link { text = link }
        sourceURL = link
        sourceText = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if sourceText.isEmpty, imageData == nil {
            if sawImage { errorLabel?.text = "Das Bild konnte nicht gelesen werden." } else { showError(ShareInboxError.invalidInput) }
        }
        let label = sourceURL ?? (sourceText.isEmpty ? "Geteilter Screenshot" : sourceText)
        await MainActor.run { sourceLabel?.text = label; sourceLabel?.accessibilityLabel = "Quelle: \(label)" }
    }

    @objc private func save() {
        guard !sourceText.isEmpty || imageData != nil else {
            if sawImage { errorLabel?.text = "Das Bild konnte nicht gelesen werden." } else { showError(ShareInboxError.invalidInput) }
            return
        }
        guard let context = ShareInbox().loadContext() else { showError(ShareInboxError.missingContext); return }
        let note = noteField.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let original = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let sourceOnlyURL = sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let sharedText = original == sourceOnlyURL ? "" : original
        var payload = [sharedText, note].filter { !$0.isEmpty }.joined(separator: "\n\n")
        if payload.isEmpty, imageData != nil { payload = "Geteilter Screenshot" }
        let item = ShareQueueItem(payload: payload, url: sourceURL, tripKey: context.tripKey)
        if let imageData {
            do { try writeShareImage(imageData, id: item.id, tripKey: context.tripKey, url: sourceURL, note: payload, createdAt: item.createdAt) }
            catch { showError(error); return }
        }
        do {
            try ShareInbox().save(item)
            extensionContext?.completeRequest(returningItems: nil)
        } catch {
            removeShareImage(id: item.id)
            showError(error)
        }
    }

    @objc private func cancel() { extensionContext?.cancelRequest(withError: NSError(domain: "Album.Share", code: 0)) }
    private func showError(_ error: Error) { errorLabel?.text = error.localizedDescription }

    /// Sidecar im App-Group-Ordner: MagicImport-<id>.jpg und MagicImport-<id>.json.
    /// JSON-Schlüssel: tripKey, url, note, createdAt. Dieselbe Vereinbarung liest MagicImportShareFiles.
    private func writeShareImage(_ data: Data, id: String, tripKey: String, url: String?, note: String, createdAt: Date) throws {
        guard Self.isSafeID(id), let root = ShareInbox().containerURL() else { throw ShareInboxError.unavailable }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try data.write(to: root.appendingPathComponent("MagicImport-\(id).jpg"), options: [.atomic, .completeFileProtection])
        let sidecar = ShareImageNote(tripKey: tripKey, url: url, note: note, createdAt: createdAt)
        do { try JSONEncoder().encode(sidecar).write(to: root.appendingPathComponent("MagicImport-\(id).json"), options: [.atomic, .completeFileProtection]) }
        catch {
            try? FileManager.default.removeItem(at: root.appendingPathComponent("MagicImport-\(id).jpg"))
            throw error
        }
    }

    private func removeShareImage(id: String) {
        guard Self.isSafeID(id), let root = ShareInbox().containerURL() else { return }
        for name in ["MagicImport-\(id).jpg", "MagicImport-\(id).json"] {
            try? FileManager.default.removeItem(at: root.appendingPathComponent(name))
        }
    }

    private static func isSafeID(_ id: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-")
        return !id.isEmpty && id.count <= 80 && id.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func jpegData(from item: Any) -> Data? {
        let image: UIImage?
        if let picture = item as? UIImage {
            image = picture
        } else if let data = item as? Data, data.count <= 20_000_000 {
            image = UIImage(data: data)
        } else if let url = item as? URL, url.isFileURL, let data = try? Data(contentsOf: url), data.count <= 20_000_000 {
            image = UIImage(data: data)
        } else {
            image = nil
        }
        guard let image else { return nil }
        let longest = max(image.size.width, image.size.height)
        let rendered: UIImage
        if longest > 2000, longest > 0, image.size.width > 0, image.size.height > 0 {
            let scale = 2000 / longest
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1
            rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        } else {
            rendered = image
        }
        return rendered.jpegData(compressionQuality: 0.82)
    }
}

private struct ShareImageNote: Codable {
    var tripKey: String
    var url: String?
    var note: String
    var createdAt: Date
}

private enum ShareInput {
    static func firstURL(in text: String) -> URL? {
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue), let match = detector.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let url = match.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") { return url }
        return nil
    }
}
