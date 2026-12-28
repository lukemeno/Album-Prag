import SwiftUI
import LinkPresentation
import UniformTypeIdentifiers
import UIKit
import CoreLocation

struct AlbumPhoto: View {
    var asset: PlaceImageAsset?
    var root: URL? = nil
    /// Für Vorschaubilder: kleinere Datei laden (nur Wikimedia bietet Breiten an).
    var thumbnailWidth: Int? = nil
    /// Blendet den Beschnitt während eines gemeinsamen Übergangs stufenlos in das vollständige Foto über.
    var fitProgress: CGFloat = 0
    var showsPlaceholder = true
    var darkPlaceholder = false
    @State private var preview: UIImage?
    @State private var unavailablePreview: UIImage?
    @State private var unavailablePreviewKey: String?
    var body: some View {
        GeometryReader { geo in
            Group {
                if case .uploaded(let uploaded) = asset, let root, let image = UIImage(contentsOfFile: PlaceImageStorage.localURL(for: uploaded, root: root).path) {
                    imageLayers(Image(uiImage: image), size: geo.size)
                } else if case .uploaded(let uploaded) = asset,
                          uploaded.generatedSource != nil,
                          let resolvedFor = uploaded.resolvedFor {
                    unavailablePhotoPreview(key: "uploaded-\(uploaded.id)", resolvedFor: resolvedFor, size: geo.size)
                } else if let url = asset?.displayImageURL(width: thumbnailWidth), url.isFileURL,
                          let image = UIImage(contentsOfFile: url.path) {
                    imageLayers(Image(uiImage: image), size: geo.size)
                } else if let url = asset?.displayImageURL(width: thumbnailWidth) {
                    RemoteImage(url: url) { phase in
                        if let image = phase.image {
                            imageLayers(image, size: geo.size)
                        } else if phase.error != nil, let page = asset?.previewPageURL {
                            linkPreviewFallback(page, size: geo.size)
                        } else {
                            fallback(size: geo.size)
                        }
                    }
                } else if let preview {
                    imageLayers(Image(uiImage: preview), size: geo.size)
                } else { fallback(size: geo.size) }
            }
            .frame(width: geo.size.width, height: geo.size.height).clipped()
            // `clipped()` beschneidet nur das Bild, nicht die Tippfläche: Ein hohes Foto würde sonst Knöpfe darüber verdecken.
            .contentShape(Rectangle())
        }.task(id: asset?.sourceURL) {
            guard asset?.displayImageURL() == nil, let url = asset?.previewPageURL else { preview = nil; return }
            preview = await LinkPreviewImageLoader.load(url)
        }
    }
    private func unavailablePhotoPreview(key: String, resolvedFor: ResolvedPlaceIdentity, size: CGSize) -> some View {
        ZStack(alignment: .bottom) {
            if unavailablePreviewKey == key, let unavailablePreview {
                imageLayers(Image(uiImage: unavailablePreview), size: size)
            } else {
                empty
            }
            VStack(spacing: 2) {
                Text("Foto nicht verfügbar")
                if unavailablePreviewKey == key, unavailablePreview != nil {
                    Text("Apple Karten · Kartenansicht")
                }
            }
            .schrift(.klein.semibold)
            .foregroundStyle(Stitch.onAction)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Stitch.Space.s)
            .padding(.vertical, Stitch.Space.xs)
            .background(Stitch.scrim.opacity(0.72), in: Capsule())
            .padding(Stitch.Space.s)
        }
        .task(id: key) {
            unavailablePreviewKey = key
            unavailablePreview = nil
            #if DEBUG
            guard ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"] == nil else { return }
            #endif
            let coordinate = CLLocationCoordinate2D(latitude: resolvedFor.latitude, longitude: resolvedFor.longitude)
            guard let data = await PlaceImageResolver.mapSnapshot(at: coordinate), !Task.isCancelled,
                  unavailablePreviewKey == key else { return }
            unavailablePreview = UIImage(data: data)
        }
        .accessibilityLabel(unavailablePreviewKey == key && unavailablePreview != nil
                            ? "Foto nicht verfügbar, Apple Karten Kartenansicht"
                            : "Foto nicht verfügbar")
    }
    private func imageLayers(_ image: Image, size: CGSize) -> some View {
        ZStack {
            image.resizable().scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
                .opacity(1 - fitProgress)
            image.resizable().scaledToFit()
                .frame(width: size.width, height: size.height)
                .opacity(fitProgress)
        }
        .frame(width: size.width, height: size.height)
    }
    @ViewBuilder private func linkPreviewFallback(_ page: URL, size: CGSize) -> some View {
        if let preview {
            imageLayers(Image(uiImage: preview), size: size)
        } else {
            fallback(size: size)
                .task(id: page.absoluteString) {
                    preview = await LinkPreviewImageLoader.load(page)
                }
        }
    }
    @ViewBuilder private func fallback(size: CGSize) -> some View {
        if let asset, !asset.bundledName.isEmpty { imageLayers(Image(asset.bundledName), size: size) }
        else { empty }
    }
    @ViewBuilder var empty: some View {
        if showsPlaceholder {
            ZStack {
                darkPlaceholder ? Stitch.scrim : Stitch.paper
                Image(systemName: "photo").font(.title2)
                    .foregroundStyle((darkPlaceholder ? Stitch.onAction : Stitch.inkSoft).opacity(0.7))
                    .accessibilityHidden(true)
            }
        }
    }
}

struct PhotoCard: View {
    @Environment(\.dynamicTypeSize) private var type
    var asset: PlaceImageAsset?
    var root: URL? = nil
    var title: String
    var subtitle: String
    var detail: String = ""
    var display = false
    /// Kleinere Fassung laden (nur Wikimedia bietet Breiten an); nil: wie geliefert.
    var thumbnailWidth: Int? = nil
    /// Aus, wenn der Name schon direkt unter dem Foto steht (Ortsdetail).
    var showsCaption = true
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AlbumPhoto(asset: asset, root: root, thumbnailWidth: thumbnailWidth)
            if showsCaption { caption }
        }.clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
    }

    private var caption: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(stops: [
                .init(color: type.isAccessibilitySize ? Stitch.scrim.opacity(0.55) : .clear, location: 0),
                .init(color: Stitch.scrim.opacity(type.isAccessibilitySize ? 0.6 : 0.06), location: 0.48),
                .init(color: Stitch.scrim.opacity(type.isAccessibilitySize ? 0.72 : 0.58), location: 0.68),
                .init(color: Stitch.scrim.opacity(0.86), location: 1)
            ], startPoint: type.isAccessibilitySize ? .top : .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(title).schrift(.ortGross).ohneWortbruch(title)
                Text(subtitle).schrift(.neben)
                if !detail.isEmpty { Text(detail).schrift(.klein) }
            }.foregroundStyle(Stitch.onAction).padding(Stitch.Space.m)
        }
    }
}

/// Lädt fremde Bildadressen. Anders als `AsyncImage` folgt der Abruf keiner Weiterleitung ins Heimnetz.
enum RemoteImageLoader {
    static func load(_ url: URL) async throws -> UIImage {
        // `bytes(for:)` statt `data(for:)`: Diese stürzte im Test bei einer gestoppten Weiterleitung in Foundation ab.
        let (bytes, response) = try await URLSession.shared.bytes(for: URLRequest(url: url), delegate: PublicRedirectGuard.shared)
        // Eine gestoppte Weiterleitung kommt als 3xx-Antwort zurück, nicht als Fehler.
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count > 15_000_000 { throw URLError(.dataLengthExceedsMaximum) }
        }
        guard let image = UIImage(data: data) else { throw URLError(.cannotDecodeContentData) }
        return image
    }
}

/// Ersatz für `AsyncImage` mit `RemoteImageLoader`; iOS 17 erlaubt dort keine eigene URLSession.
struct RemoteImage<Content: View>: View {
    let url: URL
    @ViewBuilder var content: (AsyncImagePhase) -> Content
    @State private var loaded: (url: URL, phase: AsyncImagePhase)?

    var body: some View {
        // Nach einem Adresswechsel zeigt die Ansicht nicht das Bild der alten Adresse.
        content(loaded.flatMap { $0.url == url ? $0.phase : nil } ?? .empty)
            .task(id: url) {
                let phase: AsyncImagePhase
                do { phase = .success(Image(uiImage: try await RemoteImageLoader.load(url))) }
                catch { phase = .failure(error) }
                guard !Task.isCancelled else { return }
                loaded = (url, phase)
            }
    }
}

private enum LinkPreviewImageLoader {
    static func load(_ url: URL) async -> UIImage? {
        do {
            let metadata = try await LPMetadataProvider().startFetchingMetadata(for: url)
            guard let provider = metadata.imageProvider else { return nil }
            return try await withCheckedThrowingContinuation { continuation in
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, error in
                    if let data, let image = UIImage(data: data) { continuation.resume(returning: image) }
                    else { continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown)) }
                }
            }
        } catch { return nil }
    }
}
