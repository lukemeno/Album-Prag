import SwiftUI
import LinkPresentation
import UniformTypeIdentifiers
import UIKit
import CoreLocation
import ImageIO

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
    /// Eine Datei, die da ist, sich aber nicht öffnen lässt. Dann gilt derselbe Ersatz wie ohne Datei.
    @State private var unreadableFile: URL?

    private func readable(_ url: URL?) -> URL? {
        guard let url, url.isFileURL, url != unreadableFile, FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    private var uploadedFile: URL? {
        guard case .uploaded(let uploaded) = asset, let root else { return nil }
        return readable(PlaceImageStorage.localURL(for: uploaded, root: root))
    }

    private func localPhoto(_ url: URL, size: CGSize) -> some View {
        LokalesFoto(url: url, side: thumbnailWidth == nil ? nil : max(size.width, size.height),
                    onUnreadable: { unreadableFile = url }) { image in
            imageLayers(Image(uiImage: image), size: size)
        } placeholder: { empty }
    }

    var body: some View {
        GeometryReader { geo in
            Group {
                if let file = uploadedFile {
                    localPhoto(file, size: geo.size)
                } else if case .uploaded(let uploaded) = asset,
                          uploaded.generatedSource != nil,
                          let resolvedFor = uploaded.resolvedFor {
                    unavailablePhotoPreview(key: "uploaded-\(uploaded.id)", resolvedFor: resolvedFor, size: geo.size)
                } else if let file = readable(asset?.displayImageURL(width: thumbnailWidth)) {
                    localPhoto(file, size: geo.size)
                } else if let url = asset?.displayImageURL(width: thumbnailWidth) {
                    RemoteImage(url: url) { phase in
                        if let image = phase.image {
                            imageLayers(image, size: geo.size).transition(.opacity)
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
                darkPlaceholder ? Stitch.scrim : ReiseStil.auswahl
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

/// Verkleinerte Fotos von der Platte, im Hintergrund geöffnet und im Speicher behalten.
/// Ein Foto in voller Größe während des Scrollens zu öffnen, lässt die Ansicht stocken.
enum FotoSpeicher {
    private static let bilder: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 120_000_000
        return cache
    }()
    private static let stufen = [256, 512, 1024, 2048, 4096]

    /// Die kleinste Stufe, in der ein Foto die Fläche auch im Zuschnitt scharf füllt; ohne Fläche die größte.
    static func pixel(side: CGFloat?, scale: CGFloat) -> Int {
        guard let side else { return stufen[stufen.count - 1] }
        let needed = Int((side * scale * 1.35).rounded(.up))
        return stufen.first { $0 >= needed } ?? stufen[stufen.count - 1]
    }

    /// Ein ersetztes Foto am selben Pfad bekommt durch das Änderungsdatum einen neuen Schlüssel.
    private static func stand(_ url: URL) -> String {
        let changed = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        return "\(url.path)|\(changed?.timeIntervalSince1970 ?? 0)"
    }

    static func schluessel(_ url: URL, pixel: Int) -> String { "\(stand(url))|\(pixel)" }

    /// Die passende Fassung, sonst irgendeine schon geöffnete als Übergang.
    static func vorhanden(_ url: URL, pixel: Int) -> UIImage? {
        let stand = stand(url)
        let passend = "\(stand)|\(pixel)" as NSString
        if let image = bilder.object(forKey: passend) { return image }
        return stufen.reversed().lazy.compactMap { bilder.object(forKey: "\(stand)|\($0)" as NSString) }.first
    }

    static func laden(_ url: URL, pixel: Int) async -> UIImage? {
        let key = schluessel(url, pixel: pixel) as NSString
        if let image = bilder.object(forKey: key) { return image }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
                  let small = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: pixel
                  ] as [CFString: Any] as CFDictionary) else { return nil }
            return UIImage(cgImage: small)
        }.value
        if let image, let bitmap = image.cgImage {
            bilder.setObject(image, forKey: key, cost: bitmap.bytesPerRow * bitmap.height)
        }
        return image
    }
}

/// Ein Foto von der Platte. Beim ersten Öffnen blendet es weich ein, danach steht es sofort da.
struct LokalesFoto<Content: View, Placeholder: View>: View {
    @Environment(\.displayScale) private var displayScale
    let url: URL
    /// Längste Kante der Fläche in Punkten; nil öffnet das Foto in voller Größe.
    var side: CGFloat?
    let onUnreadable: () -> Void
    @ViewBuilder var content: (UIImage) -> Content
    @ViewBuilder var placeholder: Placeholder
    @State private var loaded: (key: String, image: UIImage)?

    var body: some View {
        let pixel = FotoSpeicher.pixel(side: side, scale: displayScale)
        let key = FotoSpeicher.schluessel(url, pixel: pixel)
        let image = loaded.flatMap { $0.key == key ? $0.image : nil } ?? FotoSpeicher.vorhanden(url, pixel: pixel)
        ZStack {
            if let image { content(image).transition(.opacity) } else { placeholder }
        }
        .task(id: key) {
            // Vor dem ersten Layout ist die Fläche noch leer.
            if let side, side <= 0 { return }
            let visible = FotoSpeicher.vorhanden(url, pixel: pixel) != nil
            guard let image = await FotoSpeicher.laden(url, pixel: pixel) else {
                if !Task.isCancelled { onUnreadable() }
                return
            }
            guard !Task.isCancelled else { return }
            withAnimation(visible ? nil : .easeOut(duration: 0.2)) { loaded = (key, image) }
        }
    }
}

/// Füllt seine Fläche mit einem eigenen Reisefoto; ohne Datei bleibt der Ersatz stehen.
struct LokaleFotoflaeche<Placeholder: View>: View {
    let url: URL
    @ViewBuilder var placeholder: Placeholder
    var body: some View {
        GeometryReader { geo in
            LokalesFoto(url: url, side: max(geo.size.width, geo.size.height), onUnreadable: {}) { image in
                Image(uiImage: image).resizable().scaledToFill()
            } placeholder: { placeholder }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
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

    /// Schon geladene Bilder stehen beim Zurückscrollen sofort da.
    private var phase: AsyncImagePhase {
        if let loaded, loaded.url == url { return loaded.phase }
        return RemoteImageCache.images.object(forKey: url as NSURL).map { .success(Image(uiImage: $0)) } ?? .empty
    }

    var body: some View {
        // Nach einem Adresswechsel zeigt die Ansicht nicht das Bild der alten Adresse.
        content(phase)
            .task(id: url) {
                guard RemoteImageCache.images.object(forKey: url as NSURL) == nil else { return }
                let phase: AsyncImagePhase
                do {
                    let original = try await RemoteImageLoader.load(url)
                    let image = await original.byPreparingForDisplay() ?? original
                    RemoteImageCache.images.setObject(image, forKey: url as NSURL,
                                                      cost: Int(image.size.width * image.scale * image.size.height * image.scale * 4))
                    phase = .success(Image(uiImage: image))
                } catch { phase = .failure(error) }
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.25)) { loaded = (url, phase) }
            }
    }
}

private enum RemoteImageCache {
    static let images: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 80_000_000
        return cache
    }()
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
