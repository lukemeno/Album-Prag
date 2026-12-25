import AVFoundation
import CoreLocation
import ImageIO
import UIKit

/// Was im Rückblick-Video zu sehen ist. Bewusst nur Stadt, Bilder und Ortsnamen:
/// keine Koordinaten, keine Namen von Mitreisenden, keine Bildunterschriften.
struct RecapVideoPlan: Equatable {
    struct Source: Equatable {
        let photo: TripMemoryPhoto
        let url: URL
    }

    struct Shot: Equatable {
        let imageURL: URL
        let placeName: String?
    }

    static let minimumPhotos = 3
    static let maximumPhotos = 7

    let city: String
    let shots: [Shot]

    /// Fotos, die sich auf diesem iPhone öffnen lassen, in Reisereihenfolge.
    static func usable(_ photos: [TripMemoryPhoto], calendar: TripCalendar, root: URL) -> [Source] {
        let recap = AlbumRecap(places: [], photos: photos, calendar: calendar)
        func readable(_ photos: [TripMemoryPhoto]) -> [Source] {
            photos.compactMap { photo in
                let original = TripMemoryStorage.localURL(for: photo, thumbnail: false, root: root)
                let small = TripMemoryStorage.localURL(for: photo, thumbnail: true, root: root)
                return [original, small].first(where: isImage).map { Source(photo: photo, url: $0) }
            }
        }
        let travel = readable(recap.days.flatMap(\.photos))
        // Bilder von außerhalb der Reisetage nur, wenn es sonst nicht reicht.
        return travel.count >= minimumPhotos ? travel : travel + readable(recap.otherPhotos)
    }

    /// Nil bei weniger als drei Fotos. Sind es viele, werden sie gleichmäßig über die Reise verteilt ausgewählt.
    init?(destination: String, sources: [Source], places: [Place], calendar: TripCalendar) {
        guard sources.count >= Self.minimumPhotos else { return nil }
        let count = min(sources.count, Self.maximumPhotos)
        shots = (0..<count).map { index in
            let source = sources[index * (sources.count - 1) / (count - 1)]
            return Shot(imageURL: source.url, placeName: Self.placeName(for: source.photo, places: places, calendar: calendar))
        }
        // „Tokyo, Japan“ wird zu „Tokyo“.
        let first = destination.split(separator: ",").first.map(String.init) ?? destination
        city = first.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Verknüpfter Ort, sonst der nächste besuchbare Ort desselben Tages in der Nähe (wie im Rückblick).
    /// Unterkünfte werden nie genannt, weil das Video das Album verlassen kann.
    static func placeName(for photo: TripMemoryPhoto, places: [Place], calendar: TripCalendar) -> String? {
        let named = places.filter { !$0.deleted && $0.category.localizedCaseInsensitiveCompare("Unterkunft") != .orderedSame }
        let match: Place?
        if let id = photo.placeID {
            match = named.first { $0.id == id }
        } else if let here = photo.coordinate {
            let day = calendar.day(from: photo.takenAt ?? photo.createdAt)
            func distance(_ place: Place) -> CLLocationDistance {
                guard let there = place.coordinate else { return .greatestFiniteMagnitude }
                return CLLocation(latitude: here.latitude, longitude: here.longitude)
                    .distance(from: CLLocation(latitude: there.latitude, longitude: there.longitude))
            }
            match = named
                .filter { $0.franked && $0.plannedDate == day && AlbumRecap.isNearby(photo, place: $0) }
                .min { distance($0) < distance($1) }
        } else {
            match = nil
        }
        guard let title = match?.title.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else { return nil }
        return title
    }

    private static func isImage(_ url: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return false }
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) != nil
    }
}

/// Schreibt das Hochkant-Video mit `AVAssetWriter`, vollständig auf dem Gerät und ohne Ton.
enum RecapVideoRenderer {
    static let width = 1080
    static let height = 1920
    static let framesPerSecond: Int32 = 30
    static let titleFrames = 75
    static let photoFrames = 315
    static let endFrames = 60
    /// 15 Sekunden.
    static let frameCount = titleFrames + photoFrames + endFrames
    private static let fadeFrames = 9
    private static var canvas: CGRect { CGRect(x: 0, y: 0, width: width, height: height) }

    struct Failure: Error {}

    private enum Slide {
        case title(UIImage, String)
        case photo(UIImage, backdrop: UIImage?, name: String?)
        case end
    }

    /// Sanfter Zoom um höchstens acht Prozent. Bei „Bewegung reduzieren“ bleibt das Bild stehen.
    static func zoomScale(_ progress: Double, zoom: Bool) -> CGFloat {
        zoom ? 1 + 0.08 * CGFloat(min(max(progress, 0), 1)) : 1
    }

    /// Neuer Zielpfad im temporären Ordner. Das Video vom letzten Mal wird dabei gelöscht.
    static func newOutputURL(city: String) throws -> URL {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("recap-video", isDirectory: true)
        try? FileManager.default.removeItem(at: base)
        // Eigener Unterordner: ein gerade abgebrochener Durchlauf kann so nie die neue Datei löschen.
        let folder = base.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let unsafe = CharacterSet(charactersIn: "/\\:").union(.controlCharacters)
        let name = city.components(separatedBy: unsafe).joined(separator: " ")
        return folder.appendingPathComponent("Rückblick \(name.prefix(40)).mp4")
    }

    static func render(_ plan: RecapVideoPlan, to url: URL, zoom: Bool,
                       progress: @escaping @MainActor @Sendable (Double) -> Void = { _ in }) async throws {
        try Task.checkCancellation()
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000]
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let attributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attributes)
        guard writer.canAdd(input) else { throw Failure() }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? Failure() }
        writer.startSession(atSourceTime: .zero)

        var finished = false
        defer {
            if !finished {
                if writer.status == .writing { writer.cancelWriting() }
                try? FileManager.default.removeItem(at: url)
            }
        }

        let count = plan.shots.count
        // Abschnitte: Titel, die Fotos, Schluss.
        let bounds: [Int] = [0] + (0...count).map { titleFrames + photoFrames * $0 / count } + [frameCount]
        var index = 0
        var previous: Slide?
        var current = try slide(0, plan: plan)

        for frame in 0..<frameCount {
            if frame == bounds[index + 1] {
                index += 1
                previous = current
                current = try slide(index, plan: plan)
            }
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing else { throw writer.error ?? Failure() }
                try await Task.sleep(for: .milliseconds(10))
            }
            try Task.checkCancellation()
            try autoreleasepool {
                guard let pool = adaptor.pixelBufferPool else { throw writer.error ?? Failure() }
                let local = frame - bounds[index]
                let length = bounds[index + 1] - bounds[index]
                let position = Double(local) / Double(length)
                let buffer = try pixelBuffer(pool) { context in
                    if local < fadeFrames, let previous {
                        draw(previous, at: 1, zoom: zoom, in: context)
                        context.saveGState()
                        context.setAlpha(CGFloat(local + 1) / CGFloat(fadeFrames + 1))
                        context.beginTransparencyLayer(auxiliaryInfo: nil)
                        draw(current, at: position, zoom: zoom, in: context)
                        context.endTransparencyLayer()
                        context.restoreGState()
                    } else {
                        draw(current, at: position, zoom: zoom, in: context)
                    }
                }
                let time = CMTime(value: CMTimeValue(frame), timescale: framesPerSecond)
                guard adaptor.append(buffer, withPresentationTime: time) else { throw writer.error ?? Failure() }
            }
            if frame % 6 == 0 { await progress(Double(frame) / Double(frameCount)) }
        }

        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frameCount), timescale: framesPerSecond))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure() }
        try Task.checkCancellation()
        finished = true
        await progress(1)
    }

    // MARK: Bilder

    private static func slide(_ index: Int, plan: RecapVideoPlan) throws -> Slide {
        if index == 0 { return .title(try load(plan.shots[0].imageURL), plan.city) }
        guard index <= plan.shots.count else { return .end }
        let shot = plan.shots[index - 1]
        let image = try load(shot.imageURL)
        // Quer- und quadratische Fotos bleiben ganz sichtbar, dahinter liegt dasselbe Bild weich und dunkel.
        let wide = image.size.width / image.size.height > 0.8
        return .photo(image, backdrop: wide ? softened(image) : nil, name: shot.placeName)
    }

    /// Verkleinert beim Laden, damit auch große Originale wenig Speicher brauchen. Metadaten gehen nicht mit ins Video.
    private static func load(_ url: URL) throws -> UIImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2_400
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              image.width > 0, image.height > 0 else { throw Failure() }
        return UIImage(cgImage: image)
    }

    /// Weichzeichnen ohne Filter: stark verkleinern und in zwei Schritten wieder vergrößern.
    private static func softened(_ image: UIImage) -> UIImage {
        resized(resized(image, to: CGSize(width: 36, height: 64)), to: CGSize(width: 270, height: 480))
    }

    private static func resized(_ image: UIImage, to size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.interpolationQuality = .high
            image.draw(in: filling(image.size, CGRect(origin: .zero, size: size), scale: 1))
        }
    }

    // MARK: Zeichnen

    private static func pixelBuffer(_ pool: CVPixelBufferPool, paint: (CGContext) -> Void) throws -> CVPixelBuffer {
        var created: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &created)
        guard let buffer = created else { throw Failure() }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let bitmap = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmap) else { throw Failure() }
        // UIKit zeichnet von oben nach unten.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        context.interpolationQuality = .medium
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }
        paint(context)
        return buffer
    }

    private static func draw(_ slide: Slide, at progress: Double, zoom: Bool, in context: CGContext) {
        let scale = zoomScale(progress, zoom: zoom)
        let ink = UIColor(red: 23 / 255, green: 23 / 255, blue: 29 / 255, alpha: 1)
        context.setFillColor(ink.cgColor)
        context.fill(canvas)
        switch slide {
        case .title(let image, let city):
            image.draw(in: filling(image.size, canvas, scale: scale))
            shade(0.45, canvas, in: context)
            let longest = city.split(separator: " ").map(String.init).max { $0.count < $1.count } ?? city
            var size: CGFloat = 170
            while size > 60, (longest as NSString).size(withAttributes: [.font: serif(size)]).width > 920 { size -= 6 }
            text(city, font: serif(size), middle: canvas.midY, maxHeight: 900)
        case .photo(let image, let backdrop, let name):
            if let backdrop {
                backdrop.draw(in: canvas)
                shade(0.4, canvas, in: context)
                let fit = min(canvas.width / image.size.width, canvas.height / image.size.height) * scale
                let size = CGSize(width: image.size.width * fit, height: image.size.height * fit)
                image.draw(in: CGRect(x: canvas.midX - size.width / 2, y: canvas.midY - size.height / 2,
                                      width: size.width, height: size.height))
            } else {
                image.draw(in: filling(image.size, canvas, scale: scale))
            }
            if let name { label(name, in: context) }
        case .end:
            text("Gemacht mit Album", font: serif(88), middle: canvas.midY, maxHeight: 400)
        }
    }

    private static func filling(_ image: CGSize, _ target: CGRect, scale: CGFloat) -> CGRect {
        let fill = max(target.width / image.width, target.height / image.height) * scale
        let size = CGSize(width: image.width * fill, height: image.height * fill)
        return CGRect(x: target.midX - size.width / 2, y: target.midY - size.height / 2,
                      width: size.width, height: size.height)
    }

    private static func shade(_ opacity: CGFloat, _ rect: CGRect, in context: CGContext) {
        context.setFillColor(UIColor.black.withAlphaComponent(opacity).cgColor)
        context.fill(rect)
    }

    private static func serif(_ size: CGFloat) -> UIFont {
        UIFont(name: "TimesNewRomanPSMT", size: size) ?? .systemFont(ofSize: size)
    }

    private static func attributes(_ font: UIFont, lineBreak: NSLineBreakMode = .byWordWrapping) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = lineBreak
        return [.font: font, .foregroundColor: UIColor.white, .paragraphStyle: paragraph]
    }

    private static func text(_ string: String, font: UIFont, middle: CGFloat, maxHeight: CGFloat) {
        let value = NSAttributedString(string: string, attributes: attributes(font))
        let width: CGFloat = 920
        let needed = value.boundingRect(with: CGSize(width: width, height: maxHeight),
                                        options: .usesLineFragmentOrigin, context: nil).height
        let height = min(ceil(needed), maxHeight)
        value.draw(with: CGRect(x: (canvas.width - width) / 2, y: middle - height / 2, width: width, height: height),
                   options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
    }

    /// Ortsname auf dunkler Fläche, hoch genug über der unteren Leiste von Video-Apps.
    private static func label(_ name: String, in context: CGContext) {
        let font = serif(64)
        let value = NSAttributedString(string: name, attributes: attributes(font, lineBreak: .byTruncatingTail))
        let textWidth = min(ceil(value.size().width) + 2, 860)
        let box = CGRect(x: (canvas.width - textWidth) / 2 - 40, y: canvas.height - 420,
                         width: textWidth + 80, height: ceil(font.lineHeight) + 36)
        context.setFillColor(UIColor.black.withAlphaComponent(0.62).cgColor)
        context.addPath(UIBezierPath(roundedRect: box, cornerRadius: 32).cgPath)
        context.fillPath()
        value.draw(in: box.insetBy(dx: 40, dy: 18))
    }
}
