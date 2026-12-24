import CoreLocation
import PhotosUI
import SwiftUI
import UIKit
import Vision

// MARK: - Vorschläge

enum MagicImportConfidence: Equatable {
    case sure
    case ambiguous
    case uncertain
    case needsDestination
    case unmatched
    case unavailable

    var title: String {
        switch self {
        case .sure: "Passt zum Reiseziel"
        case .ambiguous: "Mehrere Orte passen. Wähle den richtigen."
        case .uncertain: "Unsicherer Treffer. Nur übernehmen, wenn er stimmt."
        case .needsDestination: "Ohne Reiseziel nicht sicher zuordenbar."
        case .unmatched: "Kein Ort gefunden."
        case .unavailable: "Die Ortssuche ist gerade nicht erreichbar."
        }
    }
}

struct MagicImportChoice: Identifiable, Equatable {
    var id: String
    var title: String
    var address: String
    var latitude: Double
    var longitude: Double
}

struct MagicImportProposal: Identifiable, Equatable {
    var id: String
    var query: String
    var excerpt: String
    var confidence: MagicImportConfidence
    var choices: [MagicImportChoice]
    var selectedChoiceID: String?
    var confirmed: Bool
    var rememberWithoutPlace: Bool
    var duplicateTitle: String?

    mutating func choose(_ choiceID: String) {
        guard duplicateTitle == nil, choices.contains(where: { $0.id == choiceID }) else { return }
        if selectedChoiceID == choiceID, confirmed {
            confirmed = false
            return
        }
        selectedChoiceID = choiceID
        confirmed = true
        rememberWithoutPlace = false
    }

    mutating func setConfirmed(_ value: Bool) {
        guard duplicateTitle == nil else {
            confirmed = false
            return
        }
        if !value {
            confirmed = false
            return
        }
        if selectedChoiceID == nil, choices.count == 1 {
            selectedChoiceID = choices[0].id
        }
        guard selectedChoiceID != nil || rememberWithoutPlace else { return }
        confirmed = true
    }

    mutating func remember(_ value: Bool) {
        guard duplicateTitle == nil else { return }
        switch confidence {
        case .unmatched, .unavailable, .needsDestination:
            break
        case .sure, .ambiguous, .uncertain:
            guard choices.isEmpty else { return }
        }
        rememberWithoutPlace = value
        if value {
            selectedChoiceID = nil
            confirmed = true
        } else if selectedChoiceID == nil {
            confirmed = false
        }
    }
}

struct MagicImportIdea: Equatable {
    var title: String
    var address: String
    var latitude: Double?
    var longitude: Double?
    var sourceURL: String
    var note: String
}

enum MagicImportDuplicates {
    static func match(title: String, places: [Place]) -> Place? {
        let active = places.filter { !$0.deleted }
        return active.first { titlesMatch($0.title, title) }
    }

    static func titlesMatch(_ left: String, _ right: String) -> Bool {
        let foldedLeft = fold(left)
        let foldedRight = fold(right)
        guard !foldedLeft.isEmpty, !foldedRight.isEmpty else { return false }
        if foldedLeft == foldedRight { return true }
        return CollectionPlaceResolver.namesMatch(name: left, query: right)
            || CollectionPlaceResolver.namesMatch(name: right, query: left)
    }

    static func fold(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de_DE"))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum MagicImportPlanner {
    static let searchLimit = 8

    static func limit(_ candidates: [CollectionPlaceCandidate]) -> (kept: [CollectionPlaceCandidate], truncated: Bool) {
        (Array(candidates.prefix(searchLimit)), candidates.count > searchLimit)
    }

    static func proposals(
        candidates: [CollectionPlaceCandidate],
        outcomes: [String: PlaceResolutionOutcome],
        places: [Place]
    ) -> [MagicImportProposal] {
        candidates.map { candidate in
            let outcome = outcomes[candidate.id] ?? .failed(retryable: true)
            let choices = choices(from: outcome)
            let confidence = confidence(from: outcome)
            let duplicate = duplicateTitle(query: candidate.query, choices: choices, confidence: confidence, places: places)
            let prepared = duplicate == nil && confidence == .sure && choices.count == 1
            return MagicImportProposal(
                id: candidate.id,
                query: candidate.query,
                excerpt: candidate.context,
                confidence: confidence,
                choices: choices,
                selectedChoiceID: prepared ? choices[0].id : nil,
                confirmed: prepared,
                rememberWithoutPlace: false,
                duplicateTitle: duplicate
            )
        }
    }

    static func ideas(from proposals: [MagicImportProposal], sourceURL: String, sourceNote: String) -> [MagicImportIdea] {
        var seen = Set<String>()
        var ideas: [MagicImportIdea] = []
        for proposal in proposals {
            guard proposal.duplicateTitle == nil, proposal.confirmed else { continue }
            if let choiceID = proposal.selectedChoiceID, let choice = proposal.choices.first(where: { $0.id == choiceID }) {
                let key = MagicImportDuplicates.fold(choice.title) + String(format: "|%.4f|%.4f", choice.latitude, choice.longitude)
                guard seen.insert(key).inserted else { continue }
                ideas.append(MagicImportIdea(
                    title: choice.title,
                    address: choice.address,
                    latitude: choice.latitude,
                    longitude: choice.longitude,
                    sourceURL: sourceURL,
                    note: note(for: proposal, sourceNote: sourceNote)
                ))
            } else if proposal.rememberWithoutPlace {
                let key = "text:" + MagicImportDuplicates.fold(proposal.query)
                guard seen.insert(key).inserted else { continue }
                ideas.append(MagicImportIdea(
                    title: proposal.query,
                    address: "",
                    latitude: nil,
                    longitude: nil,
                    sourceURL: sourceURL,
                    note: note(for: proposal, sourceNote: sourceNote)
                ))
            }
        }
        return ideas
    }

    private static func choices(from outcome: PlaceResolutionOutcome) -> [MagicImportChoice] {
        let candidates: [PlaceResolutionCandidate]
        switch outcome {
        case .resolved(let candidate):
            candidates = [candidate]
        case .needsReview(let listed, _):
            candidates = listed
        case .notFound, .failed:
            candidates = []
        }
        var seen = Set<String>()
        var choices: [MagicImportChoice] = []
        for candidate in candidates.prefix(5) {
            let title = candidate.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let identifier = seen.insert(candidate.id).inserted ? candidate.id : "\(candidate.id)-\(choices.count)"
            choices.append(MagicImportChoice(
                id: identifier,
                title: title,
                address: candidate.address,
                latitude: candidate.latitude,
                longitude: candidate.longitude
            ))
        }
        return choices
    }

    private static func confidence(from outcome: PlaceResolutionOutcome) -> MagicImportConfidence {
        switch outcome {
        case .resolved:
            return .sure
        case .needsReview(_, let reason):
            switch reason {
            case .ambiguous: return .ambiguous
            case .missingContext: return .needsDestination
            case .weakMatch, .genericConcept: return .uncertain
            }
        case .notFound:
            return .unmatched
        case .failed:
            return .unavailable
        }
    }

    private static func duplicateTitle(
        query: String,
        choices: [MagicImportChoice],
        confidence: MagicImportConfidence,
        places: [Place]
    ) -> String? {
        if let match = MagicImportDuplicates.match(title: query, places: places) { return match.title }
        let relevant = confidence == .sure ? choices : []
        for choice in relevant {
            if let match = MagicImportDuplicates.match(title: choice.title, places: places) { return match.title }
        }
        return nil
    }

    private static func note(for proposal: MagicImportProposal, sourceNote: String) -> String {
        let source = sourceNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !source.isEmpty { return String(source.prefix(180)) }
        let excerpt = proposal.excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
        if excerpt.isEmpty || MagicImportDuplicates.fold(excerpt) == MagicImportDuplicates.fold(proposal.query) { return "" }
        if excerpt.count <= 160 { return excerpt }
        return String(excerpt.prefix(159)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

// MARK: - Text und Links

enum MagicImportText {
    static func caption(title: String?, description: String?, paste: String, recognized: String) -> (title: String?, body: String?) {
        let parts = [description, paste, recognized]
            .map { $0?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
            .filter { !$0.isEmpty }
        var seen = Set<String>()
        let body = parts.filter { seen.insert($0).inserted }.joined(separator: "\n")
        let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let usableTitle = (cleanTitle?.isEmpty == false) ? cleanTitle : nil
        return (usableTitle, body.isEmpty ? nil : body)
    }

    static func previewLine(_ text: String?) -> String? {
        guard var line = text?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else { return nil }
        line = line.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        if line.count <= 280 { return line }
        return String(line.prefix(277)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

enum MagicImportLinks {
    static func accepted(in text: String) -> URL? {
        guard let url = LinkValidation.url(text), CollectionURL.canonicalize(url.absoluteString) != nil else { return nil }
        return url
    }

    static func blocksImport(_ text: String) -> Bool {
        let lower = text.lowercased()
        guard lower.contains("http://") || lower.contains("https://") else { return false }
        return accepted(in: text) == nil
    }

    static func effective(attached: String?, paste: String) -> String? {
        if let found = accepted(in: paste) { return found.absoluteString }
        if let attached, let found = accepted(in: attached) { return found.absoluteString }
        return nil
    }

    static func sourceName(for url: URL) -> String {
        let host = url.host?.lowercased() ?? ""
        if host == "tiktok.com" || host.hasSuffix(".tiktok.com") { return "TikTok" }
        if host == "instagram.com" || host.hasSuffix(".instagram.com") { return "Instagram" }
        if host.isEmpty { return "Link" }
        return host.replacingOccurrences(of: "www.", with: "")
    }

    static func readableTitle(_ preview: OEmbedService.Preview, url: URL) -> String? {
        let title = preview.conciseTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let lower = title.lowercased()
        let host = (url.host ?? "").replacingOccurrences(of: "www.", with: "").lowercased()
        let neutral = CollectionURL.neutralTitle(for: url).lowercased()
        if ["instagram", "tiktok", "facebook", "reiseidee"].contains(lower) { return nil }
        if lower == host || lower == neutral || lower.hasSuffix("-link") { return nil }
        return title
    }

    static func metadataIsMissing(_ preview: OEmbedService.Preview?, url: URL) -> Bool {
        guard let preview else { return true }
        if readableTitle(preview, url: url) != nil { return false }
        let description = preview.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return description.isEmpty
    }
}

// MARK: - Bild

enum MagicImportOCRError: LocalizedError, Equatable {
    case unreadable
    case empty

    var errorDescription: String? {
        switch self {
        case .unreadable: "Das Bild konnte nicht gelesen werden."
        case .empty: "Im Bild ist kein Text zu erkennen."
        }
    }
}

enum MagicImportImage {
    static func jpeg(from image: UIImage, maxSide: CGFloat = 2000) -> Data? {
        let longest = max(image.size.width, image.size.height)
        let rendered: UIImage
        if longest > maxSide, longest > 0, image.size.width > 0, image.size.height > 0 {
            let scale = maxSide / longest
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

enum MagicImportOCR {
    static func recognize(_ data: Data) async throws -> String {
        guard !data.isEmpty else { throw MagicImportOCRError.unreadable }
        return try await Task.detached(priority: .userInitiated) {
            try read(data)
        }.value
    }

    private static func read(_ data: Data) throws -> String {
        guard let image = UIImage(data: data)?.cgImage else { throw MagicImportOCRError.unreadable }
        do {
            return try recognize(image, languages: ["de-DE", "en-US"])
        } catch let error as MagicImportOCRError {
            throw error
        } catch {
            return try recognize(image, languages: nil)
        }
    }

    private static func recognize(_ image: CGImage, languages: [String]?) throws -> String {
        let box = OCRBox()
        let request = VNRecognizeTextRequest { request, error in
            box.error = error
            let lines = (request.results as? [VNRecognizedTextObservation])?.compactMap { $0.topCandidates(1).first?.string } ?? []
            box.text = lines.joined(separator: "\n")
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        if let languages { request.recognitionLanguages = languages }
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        if let requestError = box.error { throw requestError }
        let text = box.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw MagicImportOCRError.empty }
        return text
    }

    private final class OCRBox: @unchecked Sendable {
        var text = ""
        var error: Error?
    }
}

// MARK: - Geteilte Beiträge

struct MagicImportSidecar: Codable, Equatable {
    var tripKey: String
    var url: String?
    var note: String
    var createdAt: Date
}

struct MagicImportIntake: Equatable {
    var text: String
    var url: String?
    var imageData: Data?
    var shareItemID: String?
    var createdAt: Date
    var origin: Origin

    enum Origin: Equatable {
        case queue
        case sidecar
        case collection
    }
}

enum MagicImportTrip {
    static func key(for data: AlbumData) -> String {
        if let tripID = data.collaboration?.tripID { return "trip:\(tripID.uuidString)" }
        return "local:\(data.albumID)"
    }
}

enum MagicImportSkips {
    static let key = "album.magicImport.skippedShares"

    static func ids(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    static func add(_ id: String, defaults: UserDefaults = .standard) {
        guard MagicImportShareFiles.isSafeID(id) else { return }
        var values = defaults.stringArray(forKey: key) ?? []
        values.removeAll { $0 == id }
        values.append(id)
        if values.count > 40 { values.removeFirst(values.count - 40) }
        defaults.set(values, forKey: key)
    }

    static func skip(_ intake: MagicImportIntake, defaults: UserDefaults = .standard) {
        if let id = intake.shareItemID { add(id, defaults: defaults) }
        if let url = intake.url, let postID = CollectionURL.postID(for: url) { add(postID, defaults: defaults) }
    }
}

enum MagicImportShareFiles {
    static let prefix = "MagicImport-"
    static let screenshotMarker = "Geteilter Screenshot"
    static let recentShareWindow: TimeInterval = 180

    static func isSafeID(_ id: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-")
        return !id.isEmpty && id.count <= 80 && id.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    static func write(image: Data?, sidecar: MagicImportSidecar, id: String, inbox: ShareInbox) throws {
        guard let root = inbox.containerURL(), isSafeID(id) else { throw ShareInboxError.invalidInput }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if let image, let url = fileURL(root: root, id: id, ext: "jpg") {
            try image.write(to: url, options: .atomic)
        }
        if let url = fileURL(root: root, id: id, ext: "json") {
            try JSONEncoder().encode(sidecar).write(to: url, options: .atomic)
        }
    }

    static func hasImage(id: String, inbox: ShareInbox) -> Bool {
        guard let root = inbox.containerURL(), let url = fileURL(root:root, id:id, ext:"jpg") else { return false }
        return FileManager.default.fileExists(atPath:url.path)
    }

    static func remove(id: String, inbox: ShareInbox) {
        guard let root = inbox.containerURL(), isSafeID(id) else { return }
        for ext in ["jpg", "json"] {
            if let url = fileURL(root: root, id: id, ext: ext), FileManager.default.fileExists(atPath: url.path) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    static func preferred(inbox: ShareInbox, tripKey: String, skipped: Set<String>) -> (MagicImportIntake, Int)? {
        let matches = intakes(inbox: inbox, tripKey: tripKey).filter { intake in
            guard let id = intake.shareItemID else { return true }
            return !skipped.contains(id)
        }
        guard let first = matches.first else { return nil }
        return (first, matches.count - 1)
    }

    @MainActor static func recentLinkedPost(
        in store: AlbumStore,
        now: Date = Date(),
        maxAge: TimeInterval = recentShareWindow,
        skipped: Set<String> = []
    ) -> CollectionEntry? {
        store.collectionPosts.first { post in
            guard let url = post.url ?? post.canonicalURL, !url.isEmpty else { return false }
            guard !skipped.contains(post.id), store.collectionPlaces(for: post.id).isEmpty else { return false }
            return now.timeIntervalSince(post.createdAt) >= 0 && now.timeIntervalSince(post.createdAt) <= maxAge
        }
    }

    static func intakes(inbox: ShareInbox, tripKey: String) -> [MagicImportIntake] {
        guard let root = inbox.containerURL() else { return [] }
        let queued = inbox.items()
        var consumed = Set<String>()
        var results: [MagicImportIntake] = []
        for item in queued where item.tripKey == tripKey && item.state != .cancelled && item.lastErrorCode != "queue-decode-failed" && isSafeID(item.id) {
            consumed.insert(item.id)
            let image = read(root: root, id: item.id, ext: "jpg")
            let text = cleaned(item.payload)
            if text.isEmpty, (item.url ?? "").isEmpty, image == nil { continue }
            results.append(MagicImportIntake(text: text, url: item.url, imageData: image, shareItemID: item.id, createdAt: item.createdAt, origin: .queue))
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "json" && file.lastPathComponent.hasPrefix(prefix) {
            let id = String(file.deletingPathExtension().lastPathComponent.dropFirst(prefix.count))
            guard isSafeID(id), !consumed.contains(id) else { continue }
            if queued.contains(where: { $0.id == id && ($0.state == .cancelled || $0.tripKey != tripKey) }) { continue }
            guard let sidecar = readSidecar(root: root, id: id), sidecar.tripKey == tripKey else { continue }
            let image = read(root: root, id: id, ext: "jpg")
            let text = cleaned(sidecar.note)
            if text.isEmpty, (sidecar.url ?? "").isEmpty, image == nil { continue }
            results.append(MagicImportIntake(text: text, url: sidecar.url, imageData: image, shareItemID: id, createdAt: sidecar.createdAt, origin: .sidecar))
        }
        return results.sorted { $0.createdAt > $1.createdAt }
    }

    private static func cleaned(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed == screenshotMarker ? "" : trimmed
    }

    private static func fileURL(root: URL, id: String, ext: String) -> URL? {
        guard isSafeID(id) else { return nil }
        return root.appendingPathComponent("\(prefix)\(id).\(ext)")
    }

    private static func read(root: URL, id: String, ext: String) -> Data? {
        guard let url = fileURL(root: root, id: id, ext: ext) else { return nil }
        return try? Data(contentsOf: url)
    }

    private static func readSidecar(root: URL, id: String) -> MagicImportSidecar? {
        guard let data = read(root: root, id: id, ext: "json") else { return nil }
        return try? JSONDecoder().decode(MagicImportSidecar.self, from: data)
    }
}

// MARK: - Dienste

struct MagicImportServices {
    var preview: (URL) async throws -> OEmbedService.Preview
    var resolve: (Place, TripRegionContext) async -> PlaceResolutionOutcome
    var recognizeText: (Data) async throws -> String

    static var live: MagicImportServices {
        MagicImportServices(
            preview: { url in
                if MagicImportLiveGate.blocked { throw OEmbedService.PreviewError.unavailable }
                return try await OEmbedService.preview(url)
            },
            resolve: { place, context in
                if MagicImportLiveGate.blocked {
                    return context.source == .none ? .needsReview([], .missingContext) : .notFound
                }
                return await PlaceResolver.resolve(place: place, context: context)
            },
            recognizeText: { data in
                try await MagicImportOCR.recognize(data)
            }
        )
    }
}

private enum MagicImportLiveGate {
    static var blocked: Bool {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["ALBUM_LIVE_SEARCH_QA"] == "1" { return false }
        return environment["XCTestConfigurationFilePath"] != nil || environment["ALBUM_TEST_STORE"] != nil
        #else
        return false
        #endif
    }
}

struct MagicImportReadout: Equatable {
    var sourceName: String
    var title: String?
    var detail: String?
    var metadataMissing: Bool
    var authorNote: String
    var truncated: Bool
    var rejectedLink: Bool
}

// MARK: - Blatt

struct MagicImportView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    private let services: MagicImportServices

    @State private var paste = ""
    @State private var imageData: Data?
    @State private var imageToken = 0
    @State private var attachedURL: String?
    @State private var shareOrigin: MagicImportIntake.Origin?
    @State private var shareItemID: String?
    @State private var extraShares = 0
    @State private var didOfferShare = false
    @State private var phase: Phase = .idle
    @State private var progress: String?
    @State private var message: String?
    @State private var readout: MagicImportReadout?
    @State private var proposals: [MagicImportProposal] = []
    @State private var authorNote = ""
    @State private var searchedPaste = ""
    @State private var searchedImageToken = -1
    @State private var searchedAttachedURL: String?
    @State private var searchedURL = ""
    @State private var searchedContext: TripRegionContext?
    @State private var searchGeneration = 0
    @State private var task: Task<Void, Never>?
    @State private var photoItem: PhotosPickerItem?
    @FocusState private var pasteFocused: Bool

    private enum Phase: Equatable { case idle, reading, ready, saving }

    init(services: MagicImportServices = .live) {
        self.services = services
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.m) {
                    intro
                    composeSection
                    if phase == .reading {
                        ProgressView(progress ?? "Wird gelesen …")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let readout { readoutCard(readout) }
                    if phase == .ready, !resultsAreCurrent {
                        Text("Der Text hat sich geändert. Such die Orte erneut, bevor du sicherst.")
                            .font(.footnote)
                            .foregroundStyle(Stitch.inkSoft)
                    }
                    proposalList
                    if let message {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(Stitch.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Stitch.Space.page)
                .padding(.bottom, Stitch.Space.l)
            }
            .background(Stitch.paper.ignoresSafeArea())
            .navigationTitle("Ideen erkennen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen", action: close)
                        .accessibilityIdentifier("magic-import-close")
                }
            }
            .safeAreaInset(edge: .bottom) { saveBar }
            .onAppear(perform: loadSharedIfNeeded)
            .onDisappear { task?.cancel() }
        }
        .accessibilityIdentifier("magic-import-sheet")
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text("Füge einen Link, Text oder Screenshot ein. Album erkennt mögliche Orte am Reiseziel. Nichts wird gespeichert, bevor du die Auswahl sicherst.")
                .font(.subheadline)
                .foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if let name = store.tripRegionContext.name, !name.isEmpty {
                Text("Reiseziel: \(name)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Stitch.ink)
            } else {
                Text("Diese Reise hat noch kein Ziel. Gefundene Namen bleiben unsicher.")
                    .font(.subheadline)
                    .foregroundStyle(Stitch.inkSoft)
            }
        }
    }

    private var composeSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            if shareOrigin != nil {
                shareBanner
            }
            TextField("Text oder Link einfügen", text: $paste, axis: .vertical)
                .lineLimit(3...8)
                .focused($pasteFocused)
                .textFieldStyle(.plain)
                .accessibilityIdentifier("magic-import-paste")
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 180)
                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    .accessibilityLabel("Screenshot")
            }
            Button("Einfügen", action: pasteFromClipboard)
                .buttonStyle(StitchButton())
                .accessibilityIdentifier("magic-import-insert")
            PhotosPicker(selection: $photoItem, matching: .images) {
                Label("Screenshot wählen", systemImage: "photo")
            }
            .buttonStyle(StitchButton())
            .accessibilityIdentifier("magic-import-photo")
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await loadPhoto(item) }
            }
            Button(phase == .reading ? "Suche läuft …" : "Orte suchen", action: search)
                .buttonStyle(StitchButton(primary: true))
                .disabled(phase == .reading || phase == .saving || !hasMaterial)
                .accessibilityIdentifier("magic-import-search")
        }
        .stitchCard()
    }

    private var shareBanner: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(shareOrigin == .collection ? "Zuletzt gesammelter Link" : "Geteilter Beitrag")
                .font(.headline)
            if extraShares == 1 {
                Text("Noch ein weiterer geteilter Beitrag.")
                    .font(.footnote)
                    .foregroundStyle(Stitch.inkSoft)
            } else if extraShares > 1 {
                Text("Noch \(extraShares) weitere geteilte Beiträge.")
                    .font(.footnote)
                    .foregroundStyle(Stitch.inkSoft)
            }
            Button(imageData == nil ? "Beitrag überspringen" : "Geteiltes Bild verwerfen", action: skipShared)
                .font(.footnote.weight(.semibold))
                .frame(minHeight: Stitch.Size.touch)
                .accessibilityIdentifier("magic-import-skip")
        }
    }

    @ViewBuilder private var proposalList: some View {
        if phase == .ready, proposals.isEmpty, resultsAreCurrent {
            Text("Kein konkreter Ort erkannt. Ein bloßer Stadt- oder Ländername zählt nicht.")
                .font(.subheadline)
                .foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        ForEach(Array(proposals.enumerated()), id: \.element.id) { index, proposal in
            proposalCard(proposal, index: index)
        }
    }

    private func proposalCard(_ proposal: MagicImportProposal, index: Int) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(proposal.query)
                .font(.headline)
                .foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let duplicate = proposal.duplicateTitle {
                Text("Schon in euren Ideen: \(duplicate)")
                    .font(.subheadline)
                    .foregroundStyle(Stitch.inkSoft)
            } else {
                Text(proposal.confidence.title)
                    .font(.subheadline)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                if proposal.confidence == .sure, let choice = proposal.choices.first {
                    choiceButton(choice, proposal: proposal, selected: proposal.confirmed)
                } else {
                    ForEach(proposal.choices) { choice in
                        choiceButton(choice, proposal: proposal, selected: proposal.confirmed && proposal.selectedChoiceID == choice.id)
                    }
                }
                if proposal.duplicateTitle == nil, canRemember(proposal) {
                    Button(proposal.rememberWithoutPlace ? "Doch nicht merken" : "Trotzdem als Idee merken") {
                        update(proposal.id) { $0.remember(!$0.rememberWithoutPlace) }
                    }
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: Stitch.Size.touch, alignment: .leading)
                    .accessibilityIdentifier("magic-import-remember-\(index)")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
        .accessibilityIdentifier("magic-import-proposal-\(index)")
    }

    private func choiceButton(_ choice: MagicImportChoice, proposal: MagicImportProposal, selected: Bool) -> some View {
        Button {
            if proposal.confidence == .sure, proposal.choices.count == 1 {
                update(proposal.id) { $0.setConfirmed(!selected) }
            } else {
                update(proposal.id) { $0.choose(choice.id) }
            }
        } label: {
            HStack(alignment: .top, spacing: Stitch.Space.s) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(Stitch.ink)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(choice.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Stitch.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !choice.address.isEmpty {
                        Text(choice.address)
                            .font(.caption)
                            .foregroundStyle(Stitch.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(choice.title), \(choice.address)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func readoutCard(_ readout: MagicImportReadout) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text(readout.sourceName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Stitch.inkSoft)
            if let title = readout.title {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Stitch.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let detail = readout.detail {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if readout.metadataMissing {
                Text("Zu diesem Link gibt es keine lesbare Vorschau. Eingefügter Text und erkannte Bildzeilen werden trotzdem geprüft.")
                    .font(.footnote)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if readout.rejectedLink {
                Text("Einen Link im Text übernimmt Album nicht.")
                    .font(.footnote)
                    .foregroundStyle(Stitch.warning)
            }
            if readout.truncated {
                Text("Es werden höchstens acht Orte geprüft.")
                    .font(.footnote)
                    .foregroundStyle(Stitch.inkSoft)
            }
            if attachedURL != nil {
                Button("Link entfernen") { attachedURL = nil }
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: Stitch.Size.touch, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    private var saveBar: some View {
        VStack(spacing: Stitch.Space.xs) {
            Button(saveTitle, action: confirm)
                .buttonStyle(StitchButton(primary: true))
                .disabled(!canSave)
                .accessibilityIdentifier("magic-import-save")
                .accessibilityHint("Speichert die angehakten Orte als Ideen")
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, Stitch.Space.s)
        .background(Stitch.paper)
    }

    private var hasMaterial: Bool {
        !paste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || imageData != nil || attachedURL != nil
    }

    private var resultsAreCurrent: Bool {
        phase == .ready
            && paste == searchedPaste
            && imageToken == searchedImageToken
            && attachedURL == searchedAttachedURL
            && store.tripRegionContext == searchedContext
    }

    private var readyIdeas: [MagicImportIdea] {
        guard resultsAreCurrent else { return [] }
        return MagicImportPlanner.ideas(from: proposals, sourceURL: searchedURL, sourceNote: authorNote)
    }

    private var canSave: Bool {
        phase != .reading && phase != .saving && !readyIdeas.isEmpty
    }

    private var saveTitle: String {
        if phase == .saving { return "Wird gesichert …" }
        switch readyIdeas.count {
        case 0: return "Als Ideen sichern"
        case 1: return "Eine Idee sichern"
        default: return "\(readyIdeas.count) Ideen sichern"
        }
    }

    private func canRemember(_ proposal: MagicImportProposal) -> Bool {
        switch proposal.confidence {
        case .unmatched, .unavailable, .needsDestination: return true
        case .sure, .ambiguous, .uncertain: return proposal.choices.isEmpty
        }
    }

    private func update(_ id: String, _ change: (inout MagicImportProposal) -> Void) {
        guard let index = proposals.firstIndex(where: { $0.id == id }) else { return }
        change(&proposals[index])
    }

    private func close() {
        task?.cancel()
        dismiss()
    }

    private func pasteFromClipboard() {
        let board = UIPasteboard.general
        var text = board.string?.trimmingCharacters(in: .whitespacesAndNewlines)
        if (text ?? "").isEmpty, let url = board.url, MagicImportLinks.accepted(in: url.absoluteString) != nil {
            text = url.absoluteString
        }
        var pastedImage = false
        if board.hasImages, let image = board.image, let jpeg = MagicImportImage.jpeg(from: image) {
            imageToken += 1
            imageData = jpeg
            pastedImage = true
        }
        if let text, !text.isEmpty {
            paste = text
        } else if !pastedImage {
            message = "In der Zwischenablage liegt kein Text und kein Bild."
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        let token = searchGeneration
        do {
            guard let data = try await item.loadTransferable(type: Data.self), !Task.isCancelled, token == searchGeneration else { return }
            guard let image = UIImage(data: data), let jpeg = MagicImportImage.jpeg(from: image) else {
                message = MagicImportOCRError.unreadable.localizedDescription
                return
            }
            imageToken += 1
            imageData = jpeg
            photoItem = nil
        } catch {
            guard !Task.isCancelled else { return }
            message = MagicImportOCRError.unreadable.localizedDescription
        }
    }

    private func search() {
        pasteFocused = false
        task?.cancel()
        searchGeneration += 1
        let token = searchGeneration
        phase = .reading
        progress = "Wird gelesen …"
        message = nil
        let snapshot = SearchSnapshot(
            paste: paste,
            image: imageData,
            imageToken: imageToken,
            attached: attachedURL,
            context: store.tripRegionContext
        )
        task = Task { await perform(token: token, snapshot: snapshot) }
    }

    private struct SearchSnapshot {
        var paste: String
        var image: Data?
        var imageToken: Int
        var attached: String?
        var context: TripRegionContext
    }

    private func perform(token: Int, snapshot: SearchSnapshot) async {
        let rawURL = MagicImportLinks.effective(attached: snapshot.attached, paste: snapshot.paste)
        var preview: OEmbedService.Preview?
        var linkURL: URL?
        if let rawURL, let url = LinkValidation.url(rawURL) {
            linkURL = url
            progress = "Link wird gelesen …"
            do {
                preview = try await services.preview(url)
            } catch {
                if Task.isCancelled || token != searchGeneration { return }
                preview = nil
            }
        }
        guard !Task.isCancelled, token == searchGeneration else { return }
        var recognized = ""
        var imageNotice: String?
        if let image = snapshot.image {
            progress = "Text im Bild wird gelesen …"
            do {
                recognized = try await services.recognizeText(image)
            } catch let error as MagicImportOCRError {
                if Task.isCancelled || token != searchGeneration { return }
                imageNotice = error.localizedDescription
            } catch {
                if Task.isCancelled || token != searchGeneration { return }
                imageNotice = MagicImportOCRError.unreadable.localizedDescription
            }
        }
        guard !Task.isCancelled, token == searchGeneration else { return }
        let readable = linkURL.flatMap { url in preview.flatMap { MagicImportLinks.readableTitle($0, url: url) } }
        let fields = MagicImportText.caption(
            title: readable,
            description: preview?.description,
            paste: snapshot.paste,
            recognized: recognized
        )
        let extracted = CollectionPlaceExtractor.candidates(title: fields.title, caption: fields.body, comments: [])
        let limited = MagicImportPlanner.limit(extracted)
        progress = "Orte werden dem Reiseziel zugeordnet …"
        var outcomes: [String: PlaceResolutionOutcome] = [:]
        for candidate in limited.kept {
            guard !Task.isCancelled, token == searchGeneration else { return }
            let place = Place(title: candidate.query, category: "Idee")
            outcomes[candidate.id] = await services.resolve(place, snapshot.context)
        }
        guard !Task.isCancelled, token == searchGeneration, store.tripRegionContext == snapshot.context else {
            if token == searchGeneration, !Task.isCancelled {
                phase = .idle
                progress = nil
                message = "Das Reiseziel hat sich geändert. Such die Orte erneut."
            }
            return
        }
        let sourceName = linkURL.map(MagicImportLinks.sourceName(for:)) ?? (snapshot.image == nil ? "Text" : "Screenshot")
        let author = authorLine(preview?.author_name)
        readout = MagicImportReadout(
            sourceName: sourceName,
            title: readable,
            detail: MagicImportText.previewLine(preview?.description ?? (snapshot.paste.isEmpty ? recognized : nil)),
            metadataMissing: linkURL.map { MagicImportLinks.metadataIsMissing(preview, url: $0) } ?? false,
            authorNote: author,
            truncated: limited.truncated,
            rejectedLink: MagicImportLinks.blocksImport(snapshot.paste)
        )
        proposals = MagicImportPlanner.proposals(candidates: limited.kept, outcomes: outcomes, places: store.places)
        authorNote = author
        searchedPaste = snapshot.paste
        searchedImageToken = snapshot.imageToken
        searchedAttachedURL = snapshot.attached
        searchedURL = rawURL ?? ""
        searchedContext = snapshot.context
        phase = .ready
        progress = nil
        if let imageNotice, recognized.isEmpty, snapshot.paste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, rawURL == nil {
            message = imageNotice
        } else if proposals.isEmpty, imageNotice != nil {
            message = imageNotice
        } else {
            message = nil
        }
    }

    private func authorLine(_ author: String?) -> String {
        let name = author?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !name.isEmpty, !name.contains("http"), name.count <= 80 else { return "" }
        if ["tiktok", "instagram", "facebook"].contains(name.lowercased()) { return "" }
        return "Quelle: \(name)"
    }

    private func confirm() {
        let ideas = readyIdeas.filter { idea in
            MagicImportDuplicates.match(title: idea.title, places: store.places) == nil
        }
        guard !ideas.isEmpty else {
            message = "Diese Orte sind schon in euren Ideen."
            return
        }
        phase = .saving
        message = nil
        var saved: [Place] = []
        for idea in ideas {
            let place = Place(
                title: idea.title,
                note: idea.note,
                sourceURL: idea.sourceURL,
                category: "Idee",
                author: store.me,
                address: idea.address,
                lat: idea.latitude,
                lng: idea.longitude
            )
            guard store.upsert(place) else {
                phase = .ready
                message = saved.isEmpty ? "Speichern ist fehlgeschlagen." : "\(saved.count) Ideen sind gesichert, der Rest nicht."
                return
            }
            saved.append(place)
        }
        do {
            if let postID = try attach(saved) {
                MagicImportSkips.add(postID)
            }
        } catch {
            phase = .ready
            message = "Die Ideen sind gesichert. Der Beitrag konnte nicht verknüpft werden."
            return
        }
        finishShare(removeQueue: true)
        dismiss()
    }

    private func attach(_ places: [Place]) throws -> String? {
        if shareOrigin == .collection, let id = shareItemID {
            for place in places { _ = try store.linkCollectionPlace(postID: id, placeID: place.id) }
            return id
        }
        if let raw = searchedURL.nilIfBlank, MagicImportLinks.accepted(in: raw) != nil {
            let caption = collectionCaption
            let post = try store.addCollectionPost(text: "", url: raw, caption: caption, deterministicID: shareItemID)
            for place in places { _ = try store.linkCollectionPlace(postID: post.id, placeID: place.id) }
            return post.id
        }
        if shareOrigin == .queue || shareOrigin == .sidecar, let id = shareItemID {
            let body = collectionCaption ?? places.map(\.title).joined(separator: " · ")
            let post = try store.addCollectionPost(text: body, deterministicID: id)
            for place in places { _ = try store.linkCollectionPlace(postID: post.id, placeID: place.id) }
            return post.id
        }
        return nil
    }

    private var collectionCaption: String? {
        let trimmed = paste.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == attachedURL || trimmed == searchedURL { return nil }
        return String(trimmed.prefix(4000))
    }

    private func finishShare(removeQueue: Bool) {
        let intake = MagicImportIntake(
            text: paste,
            url: attachedURL ?? searchedURL.nilIfBlank,
            imageData: imageData,
            shareItemID: shareItemID,
            createdAt: Date(),
            origin: shareOrigin ?? .queue
        )
        MagicImportSkips.skip(intake)
        if let id = shareItemID {
            if removeQueue, shareOrigin == .queue, let item = store.shareInbox.items().first(where: { $0.id == id }) {
                do { try store.shareInbox.remove(item) } catch { return }
            }
            MagicImportShareFiles.remove(id: id, inbox: store.shareInbox)
            if shareOrigin == .queue { store.drainShareQueue() }
        }
    }

    private func skipShared() {
        finishShare(removeQueue:imageData != nil)
        clearForm()
        didOfferShare = false
        loadSharedIfNeeded()
    }

    private func clearForm() {
        searchGeneration += 1
        task?.cancel()
        paste = ""
        imageData = nil
        imageToken += 1
        attachedURL = nil
        shareOrigin = nil
        shareItemID = nil
        extraShares = 0
        phase = .idle
        progress = nil
        message = nil
        readout = nil
        proposals = []
        authorNote = ""
        searchedContext = nil
    }

    private func loadSharedIfNeeded() {
        guard !didOfferShare else { return }
        didOfferShare = true
        guard paste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, imageData == nil else { return }
        let skipped = MagicImportSkips.ids()
        let tripKey = MagicImportTrip.key(for: store.data)
        if let (intake, extra) = MagicImportShareFiles.preferred(inbox: store.shareInbox, tripKey: tripKey, skipped: skipped) {
            apply(intake, extra: extra)
            return
        }
        guard let post = MagicImportShareFiles.recentLinkedPost(in: store, skipped: skipped) else { return }
        let comments = store.collectionComments(for: post.id).compactMap(\.text).joined(separator: "\n")
        let text = [post.caption, post.text, comments].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        apply(MagicImportIntake(text: text, url: post.url ?? post.canonicalURL, imageData: nil, shareItemID: post.id, createdAt: post.createdAt, origin: .collection), extra: 0)
    }

    private func apply(_ intake: MagicImportIntake, extra: Int) {
        extraShares = extra
        shareOrigin = intake.origin
        shareItemID = intake.shareItemID
        attachedURL = MagicImportLinks.effective(attached: intake.url, paste: "")
        paste = intake.text
        if let image = intake.imageData {
            imageToken += 1
            imageData = image
        }
        search()
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
