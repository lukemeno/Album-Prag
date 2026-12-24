import SwiftUI
import AVFoundation
import AVKit
import PhotosUI
import UniformTypeIdentifiers
import UIKit
import CoreImage
import CoreLocation
import ImageIO

// MARK: - Plan

/// Ein Clip im Film: ein ausgewähltes Erinnerungsfoto oder ein lokal importiertes Video.
struct TripFilmClip: Identifiable, Sendable {
    enum Media: Sendable { case photo(URL), video(URL, duration: Double) }
    let id: String
    let media: Media
    let date: Date
    let caption: String
    let placeID: String?
    let latitude: Double?
    let longitude: Double?
}

/// Zeitleiste des Films. Reine Werte, damit sie ohne UI geplant und im Hintergrund gerendert werden kann.
struct TripFilmPlan: Sendable {
    enum Kind: Sendable {
        case opener
        /// Tageswechsel: Drehung der Miniatur, Reisetag und wandernder Punkt auf der Route von `from` nach `to` (Stopp-Index).
        case interlude(label: String, detail: String, from: Double, to: Double)
        case photo(URL)
        case video(URL)
        case outro
    }

    struct Segment: Sendable {
        var kind: Kind
        var start: Double
        var duration: Double
        /// So lange blendet das Segment über das vorherige hinweg.
        var overlapIn: Double
        var headline: String?
        var caption: String?
        var index: Int
    }

    var title: String
    var subtitle: String
    var closing: String
    var segments: [Segment]
    /// Stopps in Reihenfolge des ersten Auftretens, auf ein Quadrat 0…1 normiert. Leer, wenn es keine Route gibt.
    var route: [CGPoint]
    var stopTitles: [String?]
    var totalDuration: Double
}

enum TripFilmPlanner {
    struct Options: Sendable {
        var photoSeconds: Double
        var showPlaces: Bool
        var showCaptions: Bool
    }

    static let maxVideoSeconds = 6.0
    private static let matchRadius: CLLocationDistance = 300
    private static let clusterRadius: CLLocationDistance = 200

    static func make(clips: [TripFilmClip], places: [Place], calendar: TripCalendar, title: String, options: Options) -> TripFilmPlan {
        let sorted = clips.sorted { $0.date != $1.date ? $0.date < $1.date : $0.id < $1.id }
        let livePlaces = places.filter { !$0.deleted }
        let placesByID = Dictionary(livePlaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var stops: [(title: String?, lat: Double, lng: Double)] = []
        var keyed: [String: Int] = [:]
        func stop(_ key: String, _ title: String?, _ lat: Double, _ lng: Double) -> Int {
            if let index = keyed[key] { return index }
            stops.append((title, lat, lng))
            keyed[key] = stops.count - 1
            return stops.count - 1
        }

        func resolve(_ clip: TripFilmClip) -> (title: String?, stop: Int?) {
            var place = clip.placeID.flatMap { placesByID[$0] }
            let here = clip.latitude.flatMap { lat in clip.longitude.map { CLLocation(latitude: lat, longitude: $0) } }
            if place == nil, let here {
                place = livePlaces
                    .compactMap { candidate -> (Place, CLLocationDistance)? in
                        guard let c = candidate.coordinate else { return nil }
                        return (candidate, here.distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude)))
                    }
                    .filter { $0.1 <= matchRadius }
                    .min { $0.1 < $1.1 }?.0
            }
            if let place {
                let name = place.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let shown = name.isEmpty ? nil : name
                if let c = place.coordinate { return (shown, stop("p:" + place.id, shown, c.latitude, c.longitude)) }
                return (shown, nil)
            }
            guard let here, let lat = clip.latitude, let lng = clip.longitude else { return (nil, nil) }
            for (key, index) in keyed where key.hasPrefix("a:") {
                let existing = stops[index]
                if here.distance(from: CLLocation(latitude: existing.lat, longitude: existing.lng)) <= clusterRadius { return (nil, index) }
            }
            return (nil, stop("a:\(stops.count)", nil, lat, lng))
        }

        var segments: [TripFilmPlan.Segment] = []
        func append(_ kind: TripFilmPlan.Kind, _ duration: Double, headline: String? = nil, caption: String? = nil) {
            let overlap = segments.isEmpty ? 0 : (segments.count == 1 ? 1.0 : 0.5)
            let start = segments.last.map { $0.start + $0.duration - overlap } ?? 0
            segments.append(.init(kind: kind, start: start, duration: duration, overlapIn: overlap,
                                  headline: headline, caption: caption, index: segments.count))
        }

        var dayCount = 0
        var previousDay: TripDay?
        for clip in sorted {
            let day = calendar.day(from: clip.date)
            if day != previousDay { dayCount += 1; previousDay = day }
        }

        append(.opener, 3.8)
        var progress = 0.0
        var lastDay: TripDay?
        var dayIndex = 0
        for clip in sorted {
            let day = calendar.day(from: clip.date)
            let place = resolve(clip)
            if day != lastDay {
                dayIndex += 1
                lastDay = day
                if dayCount > 1 {
                    let target = place.stop.map(Double.init) ?? progress
                    append(.interlude(label: "Tag \(dayIndex)", detail: calendar.dayTitle(day), from: progress, to: target), 2.6)
                }
            }
            if let stop = place.stop { progress = Double(stop) }
            let headline = options.showPlaces ? place.title : nil
            let caption = options.showCaptions ? clip.caption.trimmingCharacters(in: .whitespacesAndNewlines) : ""
            switch clip.media {
            case .photo(let url):
                append(.photo(url), options.photoSeconds, headline: headline, caption: caption.isEmpty ? nil : caption)
            case .video(let url, let duration):
                append(.video(url), min(max(duration, 1.5), maxVideoSeconds), headline: headline, caption: caption.isEmpty ? nil : caption)
            }
        }
        append(.outro, 3.4)

        let usable = options.showPlaces ? stops : []
        let count = sorted.count
        var closing = count == 1 ? "1 Erinnerung" : "\(count) Erinnerungen"
        if options.showPlaces, !stops.isEmpty { closing += stops.count == 1 ? " · 1 Ort" : " · \(stops.count) Orte" }

        return TripFilmPlan(
            title: title,
            subtitle: dateRange(sorted.first?.date, sorted.last?.date),
            closing: closing,
            segments: segments,
            route: normalizedRoute(usable.map { ($0.lat, $0.lng) }),
            stopTitles: usable.map { $0.title },
            totalDuration: (segments.last.map { $0.start + $0.duration }) ?? 0)
    }

    static func normalizedRoute(_ coordinates: [(Double, Double)]) -> [CGPoint] {
        guard coordinates.count >= 2 else { return [] }
        let lats = coordinates.map(\.0), lngs = coordinates.map(\.1)
        guard let minLat = lats.min(), let maxLat = lats.max(), let minLng = lngs.min(), let maxLng = lngs.max() else { return [] }
        let midLat = (minLat + maxLat) / 2 * .pi / 180
        let width = (maxLng - minLng) * cos(midLat), height = maxLat - minLat
        let extent = max(width, height)
        guard extent > 1e-5 else { return [] }
        return coordinates.map { lat, lng in
            CGPoint(x: 0.5 + ((lng - minLng) * cos(midLat) - width / 2) / extent,
                    y: 0.5 + ((maxLat - lat) - height / 2) / extent)
        }
    }

    private static func dateRange(_ first: Date?, _ last: Date?) -> String {
        guard let first, let last else { return "" }
        let locale = Locale(identifier: "de_DE")
        let day = Date.FormatStyle().day().month(.wide).locale(locale)
        let full = Date.FormatStyle().day().month(.wide).year().locale(locale)
        if Calendar.current.isDate(first, inSameDayAs: last) { return first.formatted(full) }
        return "\(first.formatted(day)) – \(last.formatted(full))"
    }
}

// MARK: - Fehler

enum TripFilmError: LocalizedError {
    case noContent, unreadable, lowDiskSpace, writer(String)

    var errorDescription: String? {
        switch self {
        case .noContent: "Die ausgewählten Fotos sind auf diesem iPhone nicht mehr vorhanden. Öffne die Erinnerungen und lade sie neu."
        case .unreadable: "Diese Datei lässt sich nicht als Video lesen."
        case .lowDiskSpace: "Auf diesem iPhone ist zu wenig Speicher frei, um den Film zu erstellen. Gib Platz frei und versuche es erneut."
        case .writer(let detail): "Der Film konnte nicht geschrieben werden. \(detail)"
        }
    }
}

// MARK: - Ton

/// Was im Film zu hören ist.
enum TripFilmSound: String, CaseIterable, Identifiable, Sendable {
    case music, original, mixed, silent

    var id: String { rawValue }
    var title: String {
        switch self { case .music: "Musik"; case .original: "Originalton"; case .mixed: "Beides"; case .silent: "Stumm" }
    }
    var detail: String {
        switch self {
        case .music: "Dezente Instrumentalmusik, die auf diesem iPhone erzeugt wird."
        case .original: "Nur der Ton deiner Videoclips. Bei Fotos bleibt es still."
        case .mixed: "Musik und Originalton. Die Musik wird leiser, solange ein Clip zu hören ist."
        case .silent: "Der Film hat keinen Ton."
        }
    }
    var usesMusic: Bool { self == .music || self == .mixed }
    var usesOriginal: Bool { self == .original || self == .mixed }
}

/// Eigenständiger, dezenter Instrumental-Soundtrack. Wird vollständig auf dem Gerät synthetisiert (Pad, weiche Zupftöne, Bass,
/// Ping-Pong-Echo): keine Samples, keine Lizenzen, kein Netz. Gleicher Titel ergibt dieselbe Musik, andere Titel andere Tonart und Stimmung.
enum TripFilmSoundtrack {
    static let sampleRate = 44_100.0

    /// Stabiler Startwert aus dem Titel (FNV-1a), damit ein Film bei jedem Rendern gleich klingt.
    static func seed(for title: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in title.utf8 { hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3 }
        hash = (hash ^ (hash >> 30)) &* 0xbf58_476d_1ce4_e5b9
        hash = (hash ^ (hash >> 27)) &* 0x94d0_49bb_1331_11eb
        return hash ^ (hash >> 31)
    }

    /// Schreibt den Soundtrack als 16-Bit-Stereo-CAF. Bricht bei Abbruch der Aufgabe mit CancellationError ab; der Aufrufer räumt die Datei auf.
    static func write(duration: Double, seed: UInt64, to url: URL) throws {
        let total = Int((duration * sampleRate).rounded())
        guard total > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 2, interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8192),
              let channels = buffer.floatChannelData else { throw TripFilmError.writer("Der Soundtrack ist leer.") }
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false], commonFormat: .pcmFormatFloat32, interleaved: false)
        let synth = Synth(seed: seed, duration: duration)
        var written = 0
        while written < total {
            try Task.checkCancellation()
            let count = min(8192, total - written)
            buffer.frameLength = AVAudioFrameCount(count)
            synth.render(from: written, count: count, left: channels[0], right: channels[1])
            try file.write(from: buffer)
            written += count
        }
    }

    /// Kurzer Hörtest als WAV im Speicher (16 Bit, Stereo), damit man die Musik vor dem Rendern anhören kann.
    static func previewWAV(seconds: Double, seed: UInt64) -> Data {
        let frames = max(1, Int((seconds * sampleRate).rounded()))
        var left = [Float](repeating: 0, count: frames), right = left
        left.withUnsafeMutableBufferPointer { l in
            right.withUnsafeMutableBufferPointer { r in
                Synth(seed: seed, duration: seconds).render(from: 0, count: frames, left: l.baseAddress!, right: r.baseAddress!)
            }
        }
        var data = Data()
        func put32(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        func put16(_ value: UInt16) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(frames * 4)
        data.append(contentsOf: Array("RIFF".utf8)); put32(36 + bytes)
        data.append(contentsOf: Array("WAVEfmt ".utf8)); put32(16); put16(1); put16(2)
        put32(UInt32(sampleRate)); put32(UInt32(sampleRate) * 4); put16(4); put16(16)
        data.append(contentsOf: Array("data".utf8)); put32(bytes)
        data.reserveCapacity(data.count + Int(bytes))
        for index in 0..<frames {
            put16(UInt16(bitPattern: Int16(max(-1, min(1, left[index])) * 32_767)))
            put16(UInt16(bitPattern: Int16(max(-1, min(1, right[index])) * 32_767)))
        }
        return data
    }

    /// Synthese in zeitlich fortlaufenden Blöcken. `render` muss mit aufsteigendem `from` aufgerufen werden (Echo und Filter tragen Zustand).
    final class Synth {
        private let beat = 60.0 / 72.0
        private let duration: Double
        private let fadeIn: Double
        private let fadeOut: Double
        private let padFrequencies: [[Double]]
        private let pluckFrequencies: [[Double]]
        private let bassFrequencies: [Double]
        private let seed: UInt64
        private let delayLength: Int
        private var delayLeft: [Float]
        private var delayRight: [Float]
        private var filterLeft: Float = 0
        private var filterRight: Float = 0

        private var step: Double { beat / 2 }
        private var chordLength: Double { beat * 8 }
        private static let patterns: [[Int]] = [
            [0, -1, 2, 1, -1, 3, 2, -1, 1, -1, 3, 2, 4, -1, 2, -1],
            [3, -1, 1, 2, -1, 0, 1, -1, 2, -1, 4, 3, 2, -1, 1, -1]]

        init(seed: UInt64, duration: Double) {
            self.seed = seed
            self.duration = max(duration, 0.01)
            fadeIn = min(1.6, self.duration * 0.3)
            fadeOut = min(3.0, self.duration * 0.4)
            let minor = (seed >> 8) % 2 == 1
            let tonics: [Double] = minor ? [45, 47, 50, 52] : [48, 50, 53, 55]
            let tonic = tonics[Int((seed >> 16) % 4)]
            let chords: [[Double]] = minor
                ? [[0, 3, 7, 10], [-4, 0, 3, 7], [3, 7, 10, 14], [-2, 2, 5, 7]]
                : [[0, 4, 7, 11], [-3, 0, 4, 7], [-7, -3, 0, 4], [-5, -1, 2, 4]]
            let roots: [Double] = minor ? [0, -4, 3, -2] : [0, -3, -7, -5]
            func frequency(_ midi: Double) -> Double { 440 * pow(2, (midi - 69) / 12) }
            padFrequencies = chords.map { $0.map { frequency(tonic + 12 + $0) } }
            pluckFrequencies = chords.map { chord in
                chord.map { frequency(tonic + 24 + $0) } + [frequency(tonic + 36 + chord[0]), frequency(tonic + 36 + chord[1])]
            }
            bassFrequencies = roots.map { frequency(tonic - 12 + $0) }
            delayLength = Int(beat * 0.75 * TripFilmSoundtrack.sampleRate)
            delayLeft = [Float](repeating: 0, count: delayLength)
            delayRight = delayLeft
        }

        @inline(__always) private func phase(_ frequency: Double, _ t: Double) -> Float {
            Float((frequency * t).truncatingRemainder(dividingBy: 1)) * 6.2831855
        }

        @inline(__always) private func smooth(_ x: Float) -> Float {
            let c = min(max(x, 0), 1)
            return c * c * (3 - 2 * c)
        }

        private func random(_ k: Int) -> Float {
            var z = seed &+ UInt64(truncatingIfNeeded: k) &* 0x9e37_79b9_7f4a_7c15
            z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
            z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
            return Float((z ^ (z >> 31)) % 10_000) / 10_000
        }

        func render(from start: Int, count: Int, left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>) {
            let crossfade = 1.2
            for n in 0..<count {
                let frame = start + n
                let t = Double(frame) / TripFilmSoundtrack.sampleRate
                let chord = Int(t / chordLength)

                var padL: Float = 0, padR: Float = 0
                for c in max(0, chord - 1)...(chord + 1) {
                    let s = Double(c) * chordLength, e = s + chordLength
                    let env = smooth(Float((t - (s - crossfade / 2)) / crossfade)) * (1 - smooth(Float((t - (e - crossfade / 2)) / crossfade)))
                    if env < 0.0005 { continue }
                    for f in padFrequencies[c % 4] {
                        let a = phase(f * 1.0011, t), b = phase(f * 0.9989, t)
                        let x = sin(a) + 0.2 * sin(2 * a), y = sin(b) + 0.2 * sin(2 * b)
                        padL += env * (0.8 * x + 0.35 * y)
                        padR += env * (0.8 * y + 0.35 * x)
                    }
                }
                let shimmer = 1 + 0.06 * sin(Float(t) * 1.07)
                padL *= 0.034 * shimmer
                padR *= 0.034 * shimmer

                var bass: Float = 0
                let chordStart = Double(chord) * chordLength
                let bassEnv = smooth(Float((t - chordStart) / 0.5)) * (1 - smooth(Float((t - (chordStart + chordLength - 0.6)) / 0.6)))
                let bp = phase(bassFrequencies[chord % 4], t)
                bass = bassEnv * 0.085 * (sin(bp) + 0.35 * sin(2 * bp))

                var pluckL: Float = 0, pluckR: Float = 0
                let current = Int(t / step)
                let intro = smooth(Float((t - 2.5) / 4.0))
                if intro > 0 {
                    for k in max(0, current - 3)...current {
                        let age = t - Double(k) * step
                        let c = Int(Double(k) * step / chordLength)
                        let slot = Self.patterns[c % 2][k % 16]
                        if slot < 0 { continue }
                        let p = phase(pluckFrequencies[c % 4][slot], age)
                        let a = Float(age)
                        let body = (1 - exp(-a / 0.006)) * exp(-a / 0.33)
                        let tone = sin(p) + 0.35 * sin(2 * p) * exp(-a / 0.15) + 0.12 * sin(3 * p) * exp(-a / 0.08)
                        let value = intro * body * tone * (0.55 + 0.45 * random(k)) * 0.07
                        let pan: Float = k % 2 == 0 ? -0.4 : 0.4
                        pluckL += value * (pan > 0 ? 1 - pan : 1)
                        pluckR += value * (pan < 0 ? 1 + pan : 1)
                    }
                }

                let slot = frame % delayLength
                let echoL = delayLeft[slot], echoR = delayRight[slot]
                delayLeft[slot] = pluckL + echoR * 0.42
                delayRight[slot] = pluckR + echoL * 0.42

                var outL = padL + bass + pluckL + echoL * 0.3
                var outR = padR + bass + pluckR + echoR * 0.3
                filterLeft += 0.4 * (outL - filterLeft)
                filterRight += 0.4 * (outR - filterRight)
                outL = filterLeft
                outR = filterRight

                let master = smooth(Float(t / fadeIn)) * smooth(Float((duration - t) / fadeOut)) * Self.masterGain
                left[n] = tanh(outL * master)
                right[n] = tanh(outR * master)
            }
        }

        static let masterGain: Float = 1.0
    }
}

/// Ton eines Videoclips im Film: wann er läuft und wie er ein- und ausgeblendet wird (passend zur Überblendung des Bildes).
struct TripFilmClipAudio: Equatable, Sendable {
    let url: URL
    let start: Double
    let duration: Double
    let fadeIn: Double
    let fadeOut: Double
}

enum TripFilmAudioPlan {
    struct Ramp: Equatable {
        var start: Double
        var end: Double
        var from: Float
        var to: Float
    }

    /// Lautstärke der Musik, wenn sie allein läuft, als Unterlage unter Originalton und beim Absenken.
    static let musicSolo: Float = 1.0
    static let musicBed: Float = 0.62
    static let musicDucked: Float = 0.14

    static func clips(in plan: TripFilmPlan) -> [TripFilmClipAudio] {
        let segments = plan.segments
        return segments.enumerated().compactMap { offset, segment in
            guard case .video(let url) = segment.kind, segment.duration > 0.1 else { return nil }
            let outgoing = offset + 1 < segments.count ? segments[offset + 1].overlapIn : 0.4
            return TripFilmClipAudio(url: url, start: segment.start, duration: segment.duration,
                                     fadeIn: min(max(segment.overlapIn, 0.08), segment.duration / 2),
                                     fadeOut: min(max(outgoing, 0.08), segment.duration / 2))
        }
    }

    /// Absenkung der Musik unter Clips mit Ton. Nahe Clips werden zu einer Absenkung zusammengefasst, damit die Rampen sich nie überlappen.
    /// Eine Rampe der Länge 0 ist ein Sprung (Clip beginnt bei 0).
    static func duckingRamps(spans: [ClosedRange<Double>], total: Double, bed: Float, duck: Float,
                             lead: Double = 0.35, tail: Double = 0.7) -> [Ramp] {
        var merged: [ClosedRange<Double>] = []
        for span in spans.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            let lower = max(0, span.lowerBound), upper = min(total, span.upperBound)
            guard upper > lower else { continue }
            if let last = merged.last, lower - last.upperBound < lead + tail + 0.1 {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, upper)
            } else {
                merged.append(lower...upper)
            }
        }
        var ramps: [Ramp] = []
        for span in merged {
            let downStart = max(0, span.lowerBound - lead)
            ramps.append(Ramp(start: span.lowerBound - downStart < 0.01 ? span.lowerBound : downStart, end: span.lowerBound, from: bed, to: duck))
            if span.upperBound < total - 0.01 {
                ramps.append(Ramp(start: span.upperBound, end: min(total, span.upperBound + tail), from: duck, to: bed))
            }
        }
        return ramps
    }

    struct Mix {
        let composition: AVMutableComposition
        let audioMix: AVAudioMix
        let usedOriginal: Bool
        let usedMusic: Bool
        let skippedClips: Int
    }

    private static func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 44_100) }

    /// Setzt Musik und den Ton der Videoclips auf eine Zeitleiste. Überlappende Clips liegen auf getrennten Spuren, damit sich
    /// ihre Ein- und Ausblendungen überkreuzen können. Clips ohne Tonspur oder mit unlesbarem Ton werden übersprungen.
    /// nil, wenn am Ende gar nichts zu hören wäre.
    static func buildMix(plan: TripFilmPlan, sound: TripFilmSound, musicURL: URL?) async -> Mix? {
        let composition = AVMutableComposition()
        var parameters: [AVMutableAudioMixInputParameters] = []
        var spans: [ClosedRange<Double>] = []
        var skipped = 0

        if sound.usesOriginal {
            var lanes: [(track: AVMutableCompositionTrack, parameters: AVMutableAudioMixInputParameters, end: Double)] = []
            for clip in clips(in: plan) {
                let asset = AVURLAsset(url: clip.url)
                guard let source = try? await asset.loadTracks(withMediaType: .audio).first,
                      let range = try? await source.load(.timeRange),
                      range.duration.seconds.isFinite, range.duration.seconds >= 0.05 else { continue }
                let length = min(clip.duration, range.duration.seconds)
                var lane = lanes.firstIndex { $0.end <= clip.start + 0.001 }
                if lane == nil, let track = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    lanes.append((track, AVMutableAudioMixInputParameters(track: track), 0))
                    lane = lanes.count - 1
                }
                guard let lane else { skipped += 1; continue }
                do {
                    try lanes[lane].track.insertTimeRange(CMTimeRange(start: range.start, duration: time(length)), of: source, at: time(clip.start))
                } catch { skipped += 1; continue }
                let fadeIn = min(clip.fadeIn, length / 2), fadeOut = min(clip.fadeOut, length / 2)
                let end = clip.start + length
                lanes[lane].parameters.setVolumeRamp(fromStartVolume: 0, toEndVolume: 1, timeRange: CMTimeRange(start: time(clip.start), duration: time(fadeIn)))
                lanes[lane].parameters.setVolumeRamp(fromStartVolume: 1, toEndVolume: 0, timeRange: CMTimeRange(start: time(end - fadeOut), duration: time(fadeOut)))
                lanes[lane].end = end
                spans.append(clip.start...end)
            }
            parameters = lanes.filter { $0.end > 0 }.map(\.parameters)
        }
        let usedOriginal = !spans.isEmpty

        var usedMusic = false
        if sound.usesMusic, let musicURL {
            let asset = AVURLAsset(url: musicURL)
            if let source = try? await asset.loadTracks(withMediaType: .audio).first,
               let range = try? await source.load(.timeRange),
               range.duration.seconds.isFinite, range.duration.seconds > 0.05,
               let track = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
               (try? track.insertTimeRange(CMTimeRange(start: range.start, duration: time(min(plan.totalDuration, range.duration.seconds))), of: source, at: .zero)) != nil {
                let params = AVMutableAudioMixInputParameters(track: track)
                let bed = usedOriginal ? musicBed : musicSolo
                var ramps = usedOriginal ? duckingRamps(spans: spans, total: plan.totalDuration, bed: bed, duck: musicDucked) : []
                var initial = bed
                if let first = ramps.first, first.end - first.start < 0.01, first.start < 0.01 { initial = first.to; ramps.removeFirst() }
                params.setVolume(initial, at: .zero)
                for ramp in ramps {
                    if ramp.end - ramp.start < 0.01 { params.setVolume(ramp.to, at: time(ramp.start)) }
                    else { params.setVolumeRamp(fromStartVolume: ramp.from, toEndVolume: ramp.to, timeRange: CMTimeRange(start: time(ramp.start), duration: time(ramp.end - ramp.start))) }
                }
                parameters.append(params)
                usedMusic = true
            }
        }
        guard usedOriginal || usedMusic else { return nil }
        let mix = AVMutableAudioMix()
        mix.inputParameters = parameters
        return Mix(composition: composition, audioMix: mix, usedOriginal: usedOriginal, usedMusic: usedMusic, skippedClips: skipped)
    }
}

/// Liest die fertige Tonmischung und reicht sie Stück für Stück an den Writer weiter. Wird aus der Bildschleife gespeist,
/// damit Bild und Ton nie gegeneinander blockieren und ein Abbruch sofort greift.
final class TripFilmAudioFeed {
    let input: AVAssetWriterInput
    private let reader: AVAssetReader
    private let output: AVAssetReaderAudioMixOutput
    private var pending: CMSampleBuffer?
    private(set) var isFinished = false
    private(set) var failure: String?

    private init(reader: AVAssetReader, output: AVAssetReaderAudioMixOutput, input: AVAssetWriterInput) {
        self.reader = reader
        self.output = output
        self.input = input
    }

    deinit { reader.cancelReading() }

    /// nil, wenn sich die Mischung nicht lesen lässt. Der Reader läuft bei Rückgabe bereits.
    static func make(mix: TripFilmAudioPlan.Mix, duration: Double) async -> TripFilmAudioFeed? {
        guard let tracks = try? await mix.composition.loadTracks(withMediaType: .audio), !tracks.isEmpty,
              let reader = try? AVAssetReader(asset: mix.composition) else { return nil }
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: TripFilmSoundtrack.sampleRate, AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
        output.audioMix = mix.audioMix
        output.alwaysCopiesSampleData = false
        reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: duration, preferredTimescale: 44_100))
        guard reader.canAdd(output) else { return nil }
        reader.add(output)
        guard reader.startReading() else { return nil }
        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: TripFilmSoundtrack.sampleRate, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000])
        input.expectsMediaDataInRealTime = false
        return TripFilmAudioFeed(reader: reader, output: output, input: input)
    }

    /// Schreibt Ton bis höchstens `seconds`, solange der Writer Daten annimmt.
    func pump(upTo seconds: Double) {
        while !isFinished, input.isReadyForMoreMediaData {
            let sample = pending ?? output.copyNextSampleBuffer()
            guard let sample else {
                if reader.status == .failed { failure = reader.error?.localizedDescription ?? "Der Ton ließ sich nicht lesen." }
                input.markAsFinished()
                isFinished = true
                return
            }
            if CMSampleBufferGetPresentationTimeStamp(sample).seconds > seconds { pending = sample; return }
            pending = nil
            if !input.append(sample) { isFinished = true; return }
        }
    }

    func cancel() { reader.cancelReading(); isFinished = true }
}

// MARK: - Rendering

/// Zeichnet den Film Bild für Bild mit Core Graphics und schreibt ihn mit AVAssetWriter als MP4.
/// Läuft komplett auf dem Gerät. Videoclips werden mit AVAssetReader Bild für Bild gelesen. Der Ton (Musik, Originalton oder beides)
/// wird aus einer Zeitleiste gemischt und als AAC neben das Bild geschrieben.
final class TripFilmRenderer: @unchecked Sendable {
    private let plan: TripFilmPlan
    private let sound: TripFilmSound
    /// Was tatsächlich im Film landete; nach `run` lesbar. Kann von der Wahl abweichen, etwa wenn kein Clip Ton hatte.
    private(set) var deliveredSound = TripFilmSound.silent
    /// Gesetzt, wenn der Film weniger Ton hat als gewählt. Der Film selbst ist dann trotzdem fertig.
    private(set) var audioIssue: String?
    private let world: [UIImage]
    private let width: Int
    private let height: Int
    private let bitrate: Int
    private let fps: Int32 = 30
    private let unit: CGFloat
    private let canvas = CGSize(width: 1080, height: 1920)

    private struct Photo { let image: UIImage; let backdrop: UIImage }
    private var photos: [URL: Photo] = [:]
    private var videos: [Int: FilmVideoSource] = [:]
    private var videoBackdrops: [Int: UIImage] = [:]
    private var evicted = -1

    private static let midnight = UIColor(red: 18 / 255, green: 34 / 255, blue: 51 / 255, alpha: 1)
    private static let deep = UIColor(red: 8 / 255, green: 21 / 255, blue: 37 / 255, alpha: 1)
    private static let sun = UIColor(red: 255 / 255, green: 215 / 255, blue: 91 / 255, alpha: 1)
    private static let signal = UIColor(red: 234 / 255, green: 69 / 255, blue: 37 / 255, alpha: 1)
    private static let paper = UIColor(red: 251 / 255, green: 248 / 255, blue: 239 / 255, alpha: 1)

    init(plan: TripFilmPlan, world: [UIImage], high: Bool, sound: TripFilmSound = .music) {
        self.plan = plan
        self.sound = sound
        self.world = world
        width = high ? 1080 : 720
        height = high ? 1920 : 1280
        bitrate = high ? 9_000_000 : 4_500_000
        unit = CGFloat(width) / 1080
    }

    func run(progress: @escaping @Sendable (Double, CGImage?) -> Void) async throws -> URL {
        let files = FileManager.default
        let work = files.temporaryDirectory.appendingPathComponent("TripFilmWork-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: work) }
        let url = files.temporaryDirectory.appendingPathComponent("Reisefilm-\(UUID().uuidString).mp4")
        let feed = try await prepareAudio(in: work)
        try Task.checkCancellation()
        var opened: AVAssetWriter?
        do {
            let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
            opened = writer
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
                AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bitrate, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
            input.expectsMediaDataInRealTime = false
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
            guard writer.canAdd(input) else { throw TripFilmError.writer("") }
            writer.add(input)
            if let feed {
                guard writer.canAdd(feed.input) else { throw TripFilmError.writer("Der Ton konnte nicht hinzugefügt werden.") }
                writer.add(feed.input)
            }
            guard writer.startWriting() else { throw TripFilmError.writer(writer.error?.localizedDescription ?? "") }
            writer.startSession(atSourceTime: .zero)

            let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
            let frameCount = max(1, Int(ceil(plan.totalDuration * Double(fps))))
            var nextSegment = 0
            for frame in 0..<frameCount {
                try Task.checkCancellation()
                let now = Double(frame) / Double(fps)
                // Open decoders only when the clip enters the crossfade.
                while nextSegment < plan.segments.count, plan.segments[nextSegment].start <= now {
                    let segment = plan.segments[nextSegment]
                    if case .video(let url) = segment.kind {
                        videos[nextSegment] = await FilmVideoSource.open(url: url, maxSeconds: segment.duration + 0.2)
                    }
                    nextSegment += 1
                }
                while !input.isReadyForMoreMediaData {
                    try Task.checkCancellation()
                    if writer.status == .failed { throw TripFilmError.writer(writer.error?.localizedDescription ?? "") }
                    // Der Writer wartet mit dem Bild oft auf den Ton; also hier weiter Ton nachliefern.
                    feed?.pump(upTo: now + 1.5)
                    try await Task.sleep(nanoseconds: 4_000_000)
                }
                guard let pool = adaptor.pixelBufferPool else { throw TripFilmError.writer("") }
                var buffer: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
                guard let buffer else { throw TripFilmError.writer("") }
                var snapshot: CGImage?
                CVPixelBufferLockBaseAddress(buffer, [])
                if let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
                                           bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
                                           bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                    context.interpolationQuality = .high
                    context.translateBy(x: 0, y: CGFloat(height))
                    context.scaleBy(x: unit, y: -unit)
                    autoreleasepool {
                        UIGraphicsPushContext(context)
                        drawFrame(context, time: now)
                        UIGraphicsPopContext()
                        if frame % 10 == 0 || frame == 45 { snapshot = Self.thumbnail(of: context.makeImage()) }
                    }
                }
                CVPixelBufferUnlockBaseAddress(buffer, [])
                guard adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps)) else {
                    throw TripFilmError.writer(writer.error?.localizedDescription ?? "")
                }
                feed?.pump(upTo: now + 1.5)
                if snapshot != nil || frame == frameCount - 1 { progress(Double(frame + 1) / Double(frameCount), snapshot) }
            }
            input.markAsFinished()
            if let feed {
                while !feed.isFinished {
                    try Task.checkCancellation()
                    feed.pump(upTo: .infinity)
                    if feed.isFinished { break }
                    if writer.status == .failed { throw TripFilmError.writer(writer.error?.localizedDescription ?? "") }
                    try await Task.sleep(nanoseconds: 4_000_000)
                }
                if let failure = feed.failure { audioIssue = "Der Ton ist unterbrochen worden und endet früher. \(failure)" }
            }
            await writer.finishWriting()
            videos.values.forEach { $0.close() }
            guard writer.status == .completed else { throw TripFilmError.writer(writer.error?.localizedDescription ?? "") }
            return url
        } catch {
            videos.values.forEach { $0.close() }
            feed?.cancel()
            if opened?.status == .writing { opened?.cancelWriting() }
            try? files.removeItem(at: url)
            throw error
        }
    }

    /// Erzeugt die Musik, mischt sie mit dem Originalton der Clips und öffnet den Reader. nil heißt: Der Film wird stumm.
    /// Wirft nur bei Abbruch; alles andere wird als `audioIssue` gemeldet, damit ein Tonproblem keinen Film kostet.
    private func prepareAudio(in work: URL) async throws -> TripFilmAudioFeed? {
        deliveredSound = .silent
        audioIssue = nil
        guard sound != .silent, plan.totalDuration > 0.2 else { return nil }
        var musicURL: URL?
        if sound.usesMusic {
            let file = work.appendingPathComponent("soundtrack.caf")
            do {
                try TripFilmSoundtrack.write(duration: plan.totalDuration, seed: TripFilmSoundtrack.seed(for: plan.title), to: file)
                musicURL = file
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                audioIssue = "Die Musik konnte nicht erzeugt werden."
            }
        }
        try Task.checkCancellation()
        guard let mix = await TripFilmAudioPlan.buildMix(plan: plan, sound: sound, musicURL: musicURL),
              let feed = await TripFilmAudioFeed.make(mix: mix, duration: plan.totalDuration) else {
            if audioIssue == nil {
                audioIssue = sound == .original ? "Keiner der Clips hat Ton, den man übernehmen könnte. Der Film ist stumm." : "Der Ton konnte nicht erzeugt werden. Der Film ist stumm."
            }
            return nil
        }
        deliveredSound = mix.usedMusic && mix.usedOriginal ? .mixed : (mix.usedMusic ? .music : .original)
        if mix.skippedClips > 0 { audioIssue = mix.skippedClips == 1 ? "Der Ton eines Clips ließ sich nicht übernehmen." : "Der Ton von \(mix.skippedClips) Clips ließ sich nicht übernehmen." }
        return feed
    }

    /// Kopiert verkleinert, solange der Pixelpuffer noch gesperrt ist (CGContext.makeImage teilt sonst den Speicher).
    private static func thumbnail(of image: CGImage?) -> CGImage? {
        guard let image, let context = CGContext(data: nil, width: 270, height: 480, bitsPerComponent: 8, bytesPerRow: 0,
                                                 space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 270, height: 480))
        return context.makeImage()
    }

    // MARK: Bild zusammensetzen

    private func ease(_ x: Double) -> CGFloat {
        let t = min(max(x, 0), 1)
        return CGFloat(t * t * (3 - 2 * t))
    }

    private func drawFrame(_ ctx: CGContext, time: Double) {
        Self.midnight.setFill()
        UIRectFillUsingBlendMode(CGRect(origin: .zero, size: canvas), .normal)
        let segments = plan.segments
        let active = segments.indices.filter { segments[$0].start <= time && time < segments[$0].start + segments[$0].duration }
        evict(before: active.first ?? 0)

        for index in active {
            let segment = segments[index]
            let local = time - segment.start
            var alpha: CGFloat = 1
            var zoom: CGFloat = 1
            if index > 0, local < segment.overlapIn {
                let p = ease(local / segment.overlapIn)
                alpha = p
                // Aus der Miniatur heraus in die erste Szene: kräftige Fahrt nach vorn, danach nur ein sanfter Zoom.
                zoom = 1 + (index == 1 ? 0.35 : 0.05) * (1 - p)
            }
            if index + 1 < segments.count, segments[index + 1].overlapIn > 0, time > segments[index + 1].start {
                let p = ease((time - segments[index + 1].start) / segments[index + 1].overlapIn)
                zoom = 1 + (index == 0 ? 0.5 : 0.05) * p
            }
            ctx.saveGState()
            ctx.setAlpha(alpha)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            ctx.scaleBy(x: zoom, y: zoom)
            ctx.translateBy(x: -canvas.width / 2, y: -canvas.height / 2)
            draw(segment, index: index, local: local)
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }
    }

    private func evict(before index: Int) {
        guard index - 1 > evicted else { return }
        for old in max(evicted + 1, 0)..<index {
            switch plan.segments[old].kind {
            case .photo(let url): photos[url] = nil
            case .video: videos[old]?.close(); videos[old] = nil; videoBackdrops[old] = nil
            default: break
            }
        }
        evicted = index - 1
    }

    private func draw(_ segment: TripFilmPlan.Segment, index: Int, local: Double) {
        switch segment.kind {
        case .opener: drawOpener(local: local, duration: segment.duration)
        case .interlude(let label, let detail, let from, let to): drawInterlude(label: label, detail: detail, from: from, to: to, segment: segment, local: local)
        case .photo(let url): drawPhoto(url: url, segment: segment, local: local)
        case .video: drawVideo(segment: segment, index: index, local: local)
        case .outro: drawOutro(local: local)
        }
    }

    // MARK: Segmente

    private func drawOpener(local: Double, duration: Double) {
        drawWorld(t: local, rate: 2.5, offset: 0, dim: 0.08)
        let a = ease((local - 0.4) / 0.8)
        if world.isEmpty, plan.route.count >= 2 {
            drawRoute(in: CGRect(x: 110, y: 330, width: 860, height: 760), from: 0, to: Double(plan.route.count - 1),
                      progress: Double(ease(local / (duration * 0.75))) * Double(plan.route.count - 1), card: false)
        }
        let slide = (1 - a) * 30
        if !plan.subtitle.isEmpty {
            drawText(plan.subtitle, font: Self.sans(40, .medium), color: Self.sun, x: 90, width: 900, top: 1510 + slide, alpha: a)
        }
        drawText(plan.title, font: Self.serif(plan.title.count > 22 ? 84 : 112), color: .white, x: 90, width: 900, bottom: 1480 + slide, alpha: a)
    }

    private func drawInterlude(label: String, detail: String, from: Double, to: Double, segment: TripFilmPlan.Segment, local: Double) {
        drawWorld(t: local, rate: 2, offset: Double(segment.index) * 3, dim: 0.24)
        let a = ease((local - 0.25) / 0.6)
        let hasRoute = plan.route.count >= 2
        let top: CGFloat = hasRoute ? 330 : 760
        drawText(label.uppercased(), font: Self.sans(40, .semibold), color: Self.sun, x: 90, width: 900, top: top + (1 - a) * 24, alpha: a, kern: 6)
        drawText(detail, font: Self.serif(84), color: .white, x: 90, width: 900, top: top + 70 + (1 - a) * 24, alpha: a)
        if hasRoute {
            let p = from + (to - from) * Double(ease(local / (segment.duration * 0.75)))
            drawRoute(in: CGRect(x: 90, y: 1070, width: 900, height: 680), from: from, to: to, progress: p, card: true)
        }
    }

    private func drawOutro(local: Double) {
        drawWorld(t: local, rate: 3, offset: 6, dim: 0.5)
        let a = ease((local - 0.5) / 0.8)
        drawText(plan.title, font: Self.serif(plan.title.count > 22 ? 84 : 104), color: .white, x: 90, width: 900, top: 760 + (1 - a) * 24, alpha: a)
        drawText(plan.closing, font: Self.sans(42, .medium), color: Self.sun, x: 90, width: 900, top: 1010 + (1 - a) * 24, alpha: a)
        drawText("Gemacht mit Album", font: Self.sans(32, .regular), color: UIColor.white.withAlphaComponent(0.7), x: 90, width: 900, top: 1700, alpha: a)
    }

    private func drawPhoto(url: URL, segment: TripFilmPlan.Segment, local: Double) {
        guard let photo = loadPhoto(url) else { drawMissing(); return }
        drawMedia(photo.image, backdrop: photo.backdrop, progress: local / segment.duration, direction: segment.index)
        drawLowerThird(segment, local: local)
    }

    private func drawVideo(segment: TripFilmPlan.Segment, index: Int, local: Double) {
        guard let frame = videos[index]?.frame(at: local) else { drawMissing(); return }
        if videoBackdrops[index] == nil { videoBackdrops[index] = Self.backdrop(of: frame) }
        drawMedia(UIImage(cgImage: frame), backdrop: videoBackdrops[index], progress: local / segment.duration, direction: index, kenBurns: false)
        drawLowerThird(segment, local: local)
    }

    private func drawMissing() {
        Self.deep.setFill()
        UIRectFillUsingBlendMode(CGRect(origin: .zero, size: canvas), .normal)
        drawText("Bild nicht verfügbar", font: Self.sans(40, .medium), color: UIColor.white.withAlphaComponent(0.6), x: 90, width: 900, top: 900, alpha: 1)
    }

    /// Hochformate füllen das Bild mit langsamer Kamerafahrt, Querformate stehen als Abzug vor einer weichen Kopie ihrer selbst.
    private func drawMedia(_ image: UIImage, backdrop: UIImage?, progress: Double, direction: Int, kenBurns: Bool = true) {
        let aspect = image.size.width / max(image.size.height, 1)
        let q = CGFloat(direction % 2 == 0 ? progress : 1 - progress)
        let move = kenBurns ? q : 0.5
        if aspect <= 0.8 {
            let cover = max(canvas.width / image.size.width, canvas.height / image.size.height)
            let scale = cover * (1 + 0.10 * move)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let pan = (size.width - canvas.width) * (CGFloat(direction % 3) - 1) * 0.25 * (kenBurns ? 1 : 0)
            image.draw(in: CGRect(x: (canvas.width - size.width) / 2 + pan, y: (canvas.height - size.height) / 2, width: size.width, height: size.height))
        } else {
            if let backdrop {
                let cover = max(canvas.width / backdrop.size.width, canvas.height / backdrop.size.height) * 1.1
                let size = CGSize(width: backdrop.size.width * cover, height: backdrop.size.height * cover)
                backdrop.draw(in: CGRect(x: (canvas.width - size.width) / 2, y: (canvas.height - size.height) / 2, width: size.width, height: size.height))
                Self.deep.withAlphaComponent(0.38).setFill()
                UIRectFillUsingBlendMode(CGRect(origin: .zero, size: canvas), .normal)
            }
            var cardWidth: CGFloat = 940
            if cardWidth / aspect > 1240 { cardWidth = 1240 * aspect }
            let scale = 1 + 0.05 * move
            let size = CGSize(width: cardWidth * scale, height: cardWidth / aspect * scale)
            let rect = CGRect(x: (canvas.width - size.width) / 2, y: 820 - size.height / 2, width: size.width, height: size.height)
            Self.paper.setFill()
            UIBezierPath(roundedRect: rect.insetBy(dx: -14, dy: -14), cornerRadius: 30).fill()
            UIGraphicsGetCurrentContext()?.saveGState()
            UIBezierPath(roundedRect: rect, cornerRadius: 18).addClip()
            image.draw(in: rect)
            UIGraphicsGetCurrentContext()?.restoreGState()
        }
    }

    private func drawLowerThird(_ segment: TripFilmPlan.Segment, local: Double) {
        guard segment.headline != nil || segment.caption != nil else { return }
        let a = ease((local - 0.3) / 0.5)
        drawGradient(rect: CGRect(x: 0, y: 1100, width: 1080, height: 820), from: UIColor.black.withAlphaComponent(0), to: UIColor.black.withAlphaComponent(0.72))
        var bottom: CGFloat = 1790 + (1 - a) * 20
        if let caption = segment.caption {
            bottom = drawText(caption, font: Self.sans(40, .regular), color: UIColor.white.withAlphaComponent(0.92), x: 80, width: 920, bottom: bottom, alpha: a, align: .left) - 14
        }
        if let headline = segment.headline {
            drawText(headline, font: Self.serif(68), color: .white, x: 80, width: 920, bottom: bottom, alpha: a, align: .left)
        }
    }

    // MARK: Miniatur und Route

    private func drawWorld(t: Double, rate: Double, offset: Double, dim: CGFloat) {
        drawGradient(rect: CGRect(origin: .zero, size: canvas), from: Self.midnight, to: Self.deep)
        guard !world.isEmpty else { return }
        let position = (t * rate + offset) * Double(world.count) / 12
        let base = Int(floor(position))
        let fraction = position - floor(position)
        let first = world[((base % world.count) + world.count) % world.count]
        let second = world[(((base + 1) % world.count) + world.count) % world.count]
        let zoom = (dim < 0.15 ? 1.0 : dim < 0.4 ? 0.62 : 0.95) + CGFloat(t) * 0.02
        drawWorldFrame(first, alpha: 1, zoom: zoom, center: dim < 0.4 ? 780 : 900)
        if fraction > 0.001 { drawWorldFrame(second, alpha: CGFloat(fraction), zoom: zoom, center: dim < 0.4 ? 780 : 900) }
        Self.deep.withAlphaComponent(dim).setFill()
        UIRectFillUsingBlendMode(CGRect(origin: .zero, size: canvas), .normal)
    }

    private func drawWorldFrame(_ image: UIImage, alpha: CGFloat, zoom: CGFloat, center: CGFloat) {
        let aspect = image.size.width / max(image.size.height, 1)
        let size: CGSize
        if aspect <= canvas.width / canvas.height * 1.2 {
            let cover = max(canvas.width / image.size.width, canvas.height / image.size.height)
            size = CGSize(width: image.size.width * cover, height: image.size.height * cover)
        } else {
            size = CGSize(width: canvas.width, height: canvas.width / aspect)
        }
        image.draw(in: CGRect(x: (canvas.width - size.width * zoom) / 2, y: center - size.height * zoom / 2, width: size.width * zoom, height: size.height * zoom),
                   blendMode: .normal, alpha: alpha)
    }

    /// Zeichnet die Route; Punkte von `from` bis `progress` sind bereits gefahren, der Marker steht bei `progress`.
    private func drawRoute(in rect: CGRect, from: Double, to: Double, progress: Double, card: Bool) {
        let points = plan.route
        guard points.count >= 2, let ctx = UIGraphicsGetCurrentContext() else { return }
        if card {
            UIColor.white.withAlphaComponent(0.10).setFill()
            UIBezierPath(roundedRect: rect, cornerRadius: 44).fill()
            UIColor.white.withAlphaComponent(0.22).setStroke()
            let outline = UIBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerRadius: 44)
            outline.lineWidth = 2
            outline.stroke()
        }
        let inner = rect.insetBy(dx: 110, dy: card ? 130 : 90)
        let side = min(inner.width, inner.height)
        let origin = CGPoint(x: inner.midX - side / 2, y: inner.midY - side / 2 - (card ? 20 : 0))
        func map(_ p: CGPoint) -> CGPoint { CGPoint(x: origin.x + p.x * side, y: origin.y + p.y * side) }
        let mapped = points.map(map)

        let full = UIBezierPath()
        full.move(to: mapped[0])
        mapped.dropFirst().forEach { full.addLine(to: $0) }
        full.lineWidth = 6
        full.lineCapStyle = .round
        full.lineJoinStyle = .round
        full.setLineDash([2, 18], count: 2, phase: 0)
        UIColor.white.withAlphaComponent(0.40).setStroke()
        full.stroke()

        let clamped = min(max(progress, 0), Double(points.count - 1))
        let whole = Int(floor(clamped))
        let travelled = UIBezierPath()
        travelled.move(to: mapped[0])
        for index in 1...max(1, whole) where index <= whole { travelled.addLine(to: mapped[index]) }
        var marker = mapped[whole]
        if whole < mapped.count - 1 {
            let f = CGFloat(clamped - Double(whole))
            marker = CGPoint(x: mapped[whole].x + (mapped[whole + 1].x - mapped[whole].x) * f,
                             y: mapped[whole].y + (mapped[whole + 1].y - mapped[whole].y) * f)
            travelled.addLine(to: marker)
        }
        travelled.lineWidth = 10
        travelled.lineCapStyle = .round
        travelled.lineJoinStyle = .round
        Self.sun.setStroke()
        travelled.stroke()

        for (index, point) in mapped.enumerated() {
            let reached = Double(index) <= clamped + 0.001
            (reached ? Self.sun : UIColor.white.withAlphaComponent(0.55)).setFill()
            let radius: CGFloat = reached ? 15 : 10
            UIBezierPath(ovalIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)).fill()
        }
        ctx.saveGState()
        UIColor.white.setFill()
        UIBezierPath(ovalIn: CGRect(x: marker.x - 30, y: marker.y - 30, width: 60, height: 60)).fill()
        Self.signal.setFill()
        UIBezierPath(ovalIn: CGRect(x: marker.x - 22, y: marker.y - 22, width: 44, height: 44)).fill()
        ctx.restoreGState()

        let nearest = min(max(Int(clamped.rounded()), 0), plan.stopTitles.count - 1)
        if card, nearest >= 0, let title = plan.stopTitles[nearest] {
            drawText(title, font: Self.serif(46), color: .white, x: rect.minX + 40, width: rect.width - 80, top: rect.maxY - 100, alpha: 1)
        }
    }

    // MARK: Text und Bilder

    private static func serif(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: .semibold)
        return UIFont(descriptor: base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor, size: size)
    }

    private static func sans(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont { .systemFont(ofSize: size, weight: weight) }

    /// Zeichnet Text und gibt den oberen Rand der belegten Fläche zurück. `bottom` verankert unten, `top` oben.
    @discardableResult
    private func drawText(_ text: String, font: UIFont, color: UIColor, x: CGFloat, width: CGFloat, top: CGFloat? = nil, bottom: CGFloat? = nil,
                          alpha: CGFloat, align: NSTextAlignment = .center, kern: CGFloat = 0) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = .byWordWrapping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: color.withAlphaComponent(color.cgColor.alpha * alpha), .paragraphStyle: style, .kern: kern]
        let string = text as NSString
        let bounds = string.boundingRect(with: CGSize(width: width, height: 900), options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
        let height = ceil(bounds.height)
        let originY = bottom.map { $0 - height } ?? top ?? 0
        string.draw(with: CGRect(x: x, y: originY, width: width, height: height), options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
        return originY
    }

    private func drawGradient(rect: CGRect, from: UIColor, to: UIColor) {
        guard let ctx = UIGraphicsGetCurrentContext(),
              let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [from.cgColor, to.cgColor] as CFArray, locations: [0, 1]) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(gradient, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
        ctx.restoreGState()
    }

    private func loadPhoto(_ url: URL) -> Photo? {
        if let cached = photos[url] { return cached }
        guard let image = TripFilmImages.load(url, maxPixel: 2_200) else { return nil }
        let photo = Photo(image: image, backdrop: image.cgImage.flatMap(Self.backdrop(of:)) ?? image)
        photos[url] = photo
        return photo
    }

    private static let blurContext = CIContext(options: [.cacheIntermediates: false])

    private static func backdrop(of image: CGImage) -> UIImage? {
        let scale = 240.0 / CGFloat(max(image.width, image.height))
        let source = CIImage(cgImage: image).transformed(by: CGAffineTransform(scaleX:scale,y:scale))
        let blurred = source.clampedToExtent().applyingGaussianBlur(sigma: 7).cropped(to:source.extent)
        guard let output = blurContext.createCGImage(blurred, from:source.extent) else { return nil }
        return UIImage(cgImage:output)
    }
}

enum TripFilmImages {
    /// Lädt verkleinert und mit korrekter Ausrichtung; nil, wenn die Datei fehlt oder kein Bild ist.
    static func load(_ url: URL, maxPixel: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

/// Liest ein Video Bild für Bild und gibt zu einer Zeit das jeweils letzte Bild zurück. Wendet die Drehung des Clips an.
final class FilmVideoSource: @unchecked Sendable {
    private let reader: AVAssetReader
    private let output: AVAssetReaderVideoCompositionOutput
    private var current: CGImage?
    private var upcoming: (time: Double, image: CGImage)?
    private var started = false
    private static let context = CIContext()

    private init(reader: AVAssetReader, output: AVAssetReaderVideoCompositionOutput) {
        self.reader = reader
        self.output = output
    }

    /// nil, wenn die Datei kein lesbares Video ist.
    static func open(url: URL, maxSeconds: Double) async -> FilmVideoSource? {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first,
              let transform = try? await track.load(.preferredTransform),
              let natural = try? await track.load(.naturalSize),
              let duration = try? await asset.load(.duration) else { return nil }
        let rect = CGRect(origin: .zero, size: natural).applying(transform)
        let composition = AVMutableVideoComposition()
        composition.renderSize = CGSize(width: abs(rect.width), height: abs(rect.height))
        composition.frameDuration = CMTime(value: 1, timescale: 30)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        // A rotation tag can rotate around (0, 0) without translating back into the canvas.
        layer.setTransform(transform.concatenating(CGAffineTransform(translationX: -rect.minX, y: -rect.minY)), at: .zero)
        instruction.layerInstructions = [layer]
        composition.instructions = [instruction]
        guard let reader = try? AVAssetReader(asset: asset) else { return nil }
        reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: min(maxSeconds, max(duration.seconds, 0.1)), preferredTimescale: 600))
        let output = AVAssetReaderVideoCompositionOutput(videoTracks: [track], videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        output.videoComposition = composition
        guard reader.canAdd(output) else { return nil }
        reader.add(output)
        guard reader.startReading() else { return nil }
        return FilmVideoSource(reader: reader, output: output)
    }

    func frame(at time: Double) -> CGImage? {
        if !started { started = true; advance() }
        while let next = upcoming, next.time <= time {
            current = next.image
            advance()
        }
        return current ?? upcoming?.image
    }

    func close() { reader.cancelReading() }

    private func advance() {
        guard reader.status == .reading, let sample = output.copyNextSampleBuffer(),
              let buffer = CMSampleBufferGetImageBuffer(sample),
              let image = Self.context.createCGImage(CIImage(cvPixelBuffer: buffer), from: CGRect(x: 0, y: 0, width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer))) else {
            upcoming = nil
            return
        }
        upcoming = (CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample)), image)
    }
}

// MARK: - Dateien für Import und Teilen

/// Kopiert ein aus der Mediathek gewähltes Video in den temporären Ordner dieser App. Die Mediathek bleibt unberührt.
struct FilmMovieFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie, exporting: { SentTransferredFile($0.url) }, importing: { received in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("TripFilmImport", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let target = folder.appendingPathComponent("\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: target)
            return FilmMovieFile(url: target)
        })
    }
}

struct FilmShareFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .mpeg4Movie) { SentTransferredFile($0.url) }
    }
}

// MARK: - Zustand

struct ImportedFilmVideo: Identifiable {
    let id = UUID().uuidString
    let url: URL
    let duration: Double
    let date: Date?
    let thumbnail: UIImage?
    /// Hat der Clip eine Tonspur, die sich übernehmen lässt?
    var hasAudio = false
    var included = true
}

/// Wiedergabe mit Ton auch bei stummgeschaltetem iPhone (Film ansehen, Musik probehören).
enum TripFilmPlayback {
    static func activate() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setActive(true)
    }

    static func deactivate() { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
}

/// Meldet das Ende des Probehörens.
final class FilmPreviewDelegate: NSObject, AVAudioPlayerDelegate {
    private let onEnd: @Sendable () -> Void
    init(onEnd: @escaping @Sendable () -> Void) { self.onEnd = onEnd }
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { onEnd() }
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) { onEnd() }
}

@MainActor @Observable final class TripFilmModel {
    static let maxClips = 40
    static let maxVideos = 5

    enum Phase { case selecting, rendering, finished(URL), failed(String) }

    enum Quality: String, CaseIterable, Identifiable {
        case fast, high
        var id: String { rawValue }
        var title: String { self == .fast ? "Schnell (720p)" : "Hoch (1080p)" }
    }

    enum Pace: String, CaseIterable, Identifiable {
        case calm, normal, quick
        var id: String { rawValue }
        var title: String { switch self { case .calm: "Ruhig"; case .normal: "Normal"; case .quick: "Zügig" } }
        var seconds: Double { switch self { case .calm: 4.0; case .normal: 3.0; case .quick: 2.2 } }
    }

    var phase = Phase.selecting
    var selectedPhotoIDs = Set<String>()
    var videos: [ImportedFilmVideo] = []
    var showPlaces = true
    var showCaptions = true
    var useMiniature = true
    var quality = Quality.fast
    var pace = Pace.normal
    var sound = TripFilmSound.music
    var isPreviewing = false
    var progress = 0.0
    var stage = ""
    var previewFrame: UIImage?
    var poster: UIImage?
    var importing = false
    var message: String?
    var player: AVPlayer?

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var run = UUID()
    @ObservationIgnored private var outputURL: URL?
    @ObservationIgnored private var previewPlayer: AVAudioPlayer?
    @ObservationIgnored private var previewDelegate: FilmPreviewDelegate?
    @ObservationIgnored private var previewTask: Task<Void, Never>?

    var isRendering: Bool { if case .rendering = phase { true } else { false } }
    var includedVideos: [ImportedFilmVideo] { videos.filter(\.included) }
    var hasOriginalAudio: Bool { includedVideos.contains(where: \.hasAudio) }
    /// Originalton gibt es nur, wenn mindestens ein eingebundener Clip eine Tonspur hat.
    var availableSounds: [TripFilmSound] { hasOriginalAudio ? TripFilmSound.allCases : [.music, .silent] }
    var selectedCount: Int { selectedPhotoIDs.count + includedVideos.count }

    func estimatedSeconds(store: AlbumStore) -> Int {
        let calendar = store.tripCalendar
        let days = Set(store.tripMemories.filter { selectedPhotoIDs.contains($0.id) }.map { calendar.day(from: $0.takenAt ?? $0.createdAt) }).count
        let clips = Double(selectedPhotoIDs.count) * pace.seconds + includedVideos.reduce(0) { $0 + min($1.duration, TripFilmPlanner.maxVideoSeconds) }
        let overhead = 7.2 + (days > 1 ? Double(days) * 2.1 : 0) - 0.5 * Double(selectedCount)
        return max(0, Int((clips + overhead).rounded()))
    }

    func toggle(_ id: String) {
        if selectedPhotoIDs.contains(id) { selectedPhotoIDs.remove(id); return }
        guard selectedCount < Self.maxClips else { message = "Ein Film hat höchstens \(Self.maxClips) Clips."; return }
        selectedPhotoIDs.insert(id)
    }

    func setAll(_ photos: [TripMemoryPhoto], selected: Bool) {
        if !selected { photos.forEach { selectedPhotoIDs.remove($0.id) }; return }
        for photo in photos where !selectedPhotoIDs.contains(photo.id) {
            guard selectedCount < Self.maxClips else { message = "Ein Film hat höchstens \(Self.maxClips) Clips."; return }
            selectedPhotoIDs.insert(photo.id)
        }
    }

    func importVideo(_ item: PhotosPickerItem) async {
        guard videos.count < Self.maxVideos else { message = "Es sind höchstens \(Self.maxVideos) Videoclips möglich."; return }
        guard selectedCount < Self.maxClips else { message = "Ein Film hat höchstens \(Self.maxClips) Clips."; return }
        importing = true
        defer { importing = false }
        var copied: URL?
        do {
            guard let movie = try await item.loadTransferable(type: FilmMovieFile.self) else { throw TripFilmError.unreadable }
            copied = movie.url
            let asset = AVURLAsset(url: movie.url)
            let duration = try await asset.load(.duration).seconds
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard duration.isFinite, duration > 0.2, !tracks.isEmpty else { throw TripFilmError.unreadable }
            let hasAudio = ((try? await asset.loadTracks(withMediaType: .audio)) ?? []).isEmpty == false
            var date: Date?
            if let metadata = try? await asset.load(.creationDate) { date = try? await metadata.load(.dateValue) }
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 480, height: 480)
            let thumbnail = (try? await generator.image(at: .zero).image).map(UIImage.init(cgImage:))
            videos.append(ImportedFilmVideo(url: movie.url, duration: duration, date: date, thumbnail: thumbnail, hasAudio: hasAudio))
            normalizeSound()
        } catch {
            if let copied { try? FileManager.default.removeItem(at: copied) }
            message = (error as? TripFilmError)?.errorDescription ?? "Das Video konnte nicht geladen werden: \(error.localizedDescription)"
        }
    }

    func remove(_ video: ImportedFilmVideo) {
        videos.removeAll { $0.id == video.id }
        try? FileManager.default.removeItem(at: video.url)
        normalizeSound()
    }

    /// Ohne Clip mit Ton gibt es keinen Originalton: dann bleibt nur Musik (oder Stumm).
    func normalizeSound() {
        if !availableSounds.contains(sound) { sound = .music }
    }

    func togglePreview(store: AlbumStore) {
        if isPreviewing { stopPreview(); return }
        isPreviewing = true
        let seed = TripFilmSoundtrack.seed(for: Self.title(of: store))
        previewTask = Task { [weak self] in
            let data = await Task.detached(priority: .userInitiated) { TripFilmSoundtrack.previewWAV(seconds: 12, seed: seed) }.value
            guard let self, self.isPreviewing, !Task.isCancelled else { return }
            do {
                TripFilmPlayback.activate()
                let player = try AVAudioPlayer(data: data)
                let delegate = FilmPreviewDelegate { [weak self] in Task { @MainActor in self?.stopPreview() } }
                player.delegate = delegate
                guard player.play() else { throw TripFilmError.writer("") }
                self.previewPlayer = player
                self.previewDelegate = delegate
            } catch {
                self.stopPreview()
                self.message = "Die Musik lässt sich gerade nicht abspielen."
            }
        }
    }

    func stopPreview() {
        previewTask?.cancel()
        previewTask = nil
        previewPlayer?.stop()
        previewPlayer = nil
        previewDelegate = nil
        isPreviewing = false
    }

    func start(store: AlbumStore) {
        guard case .selecting = phase, selectedCount > 0 else { return }
        stopPreview()
        message = nil
        let collected = collectClips(store)
        guard !collected.clips.isEmpty else { phase = .failed(TripFilmError.noContent.localizedDescription); return }
        if let free = Self.freeBytes(), free < 400_000_000 { phase = .failed(TripFilmError.lowDiskSpace.localizedDescription); return }

        phase = .rendering
        progress = 0
        stage = useMiniature ? "Miniatur wird vorbereitet …" : "Film wird geschnitten …"
        previewFrame = nil
        poster = nil
        let id = UUID()
        run = id
        let options = TripFilmPlanner.Options(photoSeconds: pace.seconds, showPlaces: showPlaces, showCaptions: showCaptions)
        let title = Self.title(of: store)
        let high = quality == .high
        let chosenSound = sound
        let skipped = collected.skipped

        task = Task { [weak self] in
            let frames = self?.useMiniature == true ? await AlbumWorldArtwork.frames(for: store) : []
            guard let self, self.run == id, !Task.isCancelled else { return }
            self.stage = "Film wird gerendert …"
            let plan = TripFilmPlanner.make(clips: collected.clips, places: store.data.places, calendar: store.tripCalendar, title: title, options: options)
            let renderer = TripFilmRenderer(plan: plan, world: frames, high: high, sound: chosenSound)
            let work = Task.detached(priority: .userInitiated) {
                try await renderer.run { fraction, frame in
                    Task { @MainActor in self.update(fraction, frame: frame, run: id) }
                }
            }
            do {
                let url = try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
                guard self.run == id, !Task.isCancelled else { try? FileManager.default.removeItem(at: url); return }
                self.outputURL = url
                let player = AVPlayer(url: url)
                self.player = player
                self.phase = .finished(url)
                var notes: [String] = []
                if skipped > 0 { notes.append(skipped == 1 ? "1 Foto war auf diesem iPhone nicht verfügbar und fehlt im Film." : "\(skipped) Fotos waren auf diesem iPhone nicht verfügbar und fehlen im Film.") }
                if let issue = renderer.audioIssue { notes.append(issue) }
                self.message = notes.isEmpty ? nil : notes.joined(separator: " ")
                TripFilmPlayback.activate()
                player.play()
            } catch is CancellationError {
                if self.run == id { self.phase = .selecting }
            } catch {
                if self.run == id { self.phase = .failed((error as? TripFilmError)?.errorDescription ?? error.localizedDescription) }
            }
        }
    }

    private func update(_ fraction: Double, frame: CGImage?, run id: UUID) {
        guard run == id, isRendering else { return }
        progress = fraction
        stage = "Film wird gerendert – \(Int(fraction * 100)) %"
        if let frame {
            let image = UIImage(cgImage: frame)
            previewFrame = image
            if poster == nil, fraction > 0.1 { poster = image }
        }
    }

    func cancel() {
        stopPreview()
        task?.cancel()
        task = nil
        run = UUID()
        if isRendering { phase = .selecting }
        progress = 0
    }

    func backToSelection() {
        player?.pause()
        player = nil
        TripFilmPlayback.deactivate()
        removeOutput()
        phase = .selecting
        message = nil
    }

    /// Beim Schließen: Rechnung beenden, Film und importierte Videokopien aus dem temporären Ordner löschen.
    func cleanup() {
        stopPreview()
        task?.cancel()
        task = nil
        run = UUID()
        player?.pause()
        player = nil
        TripFilmPlayback.deactivate()
        removeOutput()
        videos.forEach { try? FileManager.default.removeItem(at: $0.url) }
        videos = []
    }

    private func removeOutput() {
        if let outputURL { try? FileManager.default.removeItem(at: outputURL) }
        outputURL = nil
    }

    private func collectClips(_ store: AlbumStore) -> (clips: [TripFilmClip], skipped: Int) {
        var clips: [TripFilmClip] = []
        var skipped = 0
        for photo in store.tripMemories where selectedPhotoIDs.contains(photo.id) {
            let url = store.tripMemoryURL(for: photo)
            guard FileManager.default.fileExists(atPath: url.path) else { skipped += 1; continue }
            clips.append(TripFilmClip(id: photo.id, media: .photo(url), date: photo.takenAt ?? photo.createdAt,
                                      caption: photo.caption, placeID: photo.placeID,
                                      latitude: photo.coordinate?.latitude, longitude: photo.coordinate?.longitude))
        }
        let fallback = clips.map(\.date).max() ?? Date()
        for video in includedVideos where FileManager.default.fileExists(atPath: video.url.path) {
            clips.append(TripFilmClip(id: video.id, media: .video(video.url, duration: video.duration), date: video.date ?? fallback,
                                      caption: "", placeID: nil, latitude: nil, longitude: nil))
        }
        return (clips, skipped)
    }

    private static func title(of store: AlbumStore) -> String {
        [store.data.trip.title, store.data.trip.destination]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? "Unsere Reise"
    }

    private static func freeBytes() -> Int64? {
        let values = try? FileManager.default.temporaryDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage
    }
}

// MARK: - Ansicht

/// Reisefilm als Sheet: Auswahl von Hand, Rechnen auf dem Gerät, Vorschau und Teilen.
struct TripFilmView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var model = TripFilmModel()
    @State private var videoItems: [PhotosPickerItem] = []

    var body: some View {
        NavigationStack {
            Group {
                switch model.phase {
                case .selecting: selection
                case .rendering: rendering
                case .finished(let url): finished(url)
                case .failed(let message): failed(message)
                }
            }
            .background(Stitch.paper.ignoresSafeArea())
            .navigationTitle("Reisefilm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen") { model.cleanup(); dismiss() }
                        .disabled(model.isRendering)
                }
            }
        }
        .interactiveDismissDisabled(model.isRendering)
        .onDisappear { model.cleanup() }
        .onChange(of: model.hasOriginalAudio) { _, _ in model.normalizeSound() }
        .onChange(of: model.sound) { _, sound in if !sound.usesMusic { model.stopPreview() } }
        .onChange(of: videoItems) { _, items in
            guard !items.isEmpty else { return }
            videoItems = []
            Task { for item in items { await model.importVideo(item) } }
        }
        .alert("Hinweis", isPresented: Binding(get: { model.message != nil && !isFinished }, set: { if !$0 { model.message = nil } })) {
            Button("OK", role: .cancel) { model.message = nil }
        } message: { Text(model.message ?? "") }
    }

    private var isFinished: Bool { if case .finished = model.phase { true } else { false } }

    // MARK: Auswahl

    private var memoryGroups: [(day: TripDay, title: String, photos: [TripMemoryPhoto])] {
        let calendar = store.tripCalendar
        let grouped = Dictionary(grouping: store.tripMemories) { calendar.day(from: $0.takenAt ?? $0.createdAt) }
        return grouped.keys.sorted().map { day in
            (day, calendar.dayTitle(day), grouped[day, default: []].sorted { ($0.takenAt ?? $0.createdAt) < ($1.takenAt ?? $1.createdAt) })
        }
    }

    private var selection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.l) {
                intro
                memoriesSection
                videosSection
                optionsSection
            }
            .padding(.horizontal, Stitch.Space.page)
            .padding(.vertical, Stitch.Space.m)
        }
        .safeAreaInset(edge: .bottom) { createBar }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Dein Reisefilm")
                .font(Stitch.Face.title(30)).foregroundStyle(Stitch.ink)
            Text("Aus deinen Erinnerungen entsteht ein kurzer Film mit der Miniatur, deiner Route und den Orten. Er wird auf diesem iPhone gerechnet.")
                .font(Stitch.Face.body).foregroundStyle(Stitch.inkSoft)
            Label("Es kommt nur hinein, was du unten antippst. Nichts wird hochgeladen, bis du den Film selbst teilst. Fotos von Mitreisenden sind markiert – frag sie, bevor du den Film weitergibst.", systemImage: "lock.fill")
                .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                .padding(Stitch.Space.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Stitch.selection, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
        }
    }

    @ViewBuilder private var memoriesSection: some View {
        let groups = memoryGroups
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            Text("Fotos aus den Erinnerungen").font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
            if groups.isEmpty {
                VStack(spacing: Stitch.Space.s) {
                    Image(systemName: "photo.on.rectangle.angled").font(.system(size: 34)).foregroundStyle(Stitch.inkSoft)
                    Text("Noch keine Erinnerungsfotos").font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
                    Text("Füge im Reiter Erinnerungen Fotos hinzu oder importiere unten ein Video von diesem iPhone.")
                        .font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(Stitch.Space.l)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                .accessibilityElement(children: .combine)
            } else {
                ForEach(groups, id: \.day) { group in
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        HStack {
                            Text(group.title).font(Stitch.Face.subheadline.weight(.semibold)).foregroundStyle(Stitch.ink)
                            Spacer()
                            let all = group.photos.allSatisfy { model.selectedPhotoIDs.contains($0.id) }
                            Button(all ? "Keine" : "Alle") { model.setAll(group.photos, selected: !all) }
                                .buttonStyle(TextActionButton())
                                .accessibilityLabel(all ? "Keine Fotos von \(group.title)" : "Alle Fotos von \(group.title)")
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                            ForEach(group.photos) { photo in thumbnail(photo) }
                        }
                    }
                }
            }
        }
    }

    private func thumbnail(_ photo: TripMemoryPhoto) -> some View {
        let selected = model.selectedPhotoIDs.contains(photo.id)
        let foreign = !photo.authorName.isEmpty && photo.authorName != store.me
        return Button { model.toggle(photo.id) } label: {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { FilmThumb(url: store.tripMemoryURL(for: photo, thumbnail: true)) }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3).symbolRenderingMode(.palette)
                        .foregroundStyle(selected ? Color.white : Color.white.opacity(0.9), selected ? Stitch.actionFill : Color.black.opacity(0.25))
                        .padding(6)
                }
                .overlay(alignment: .bottomLeading) {
                    if foreign {
                        Text(photo.authorName).font(Stitch.Face.caption).foregroundStyle(.white).lineLimit(1)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.black.opacity(0.55), in: Capsule()).padding(5)
                    }
                }
                .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(selected ? Stitch.actionFill : .clear, lineWidth: 3) }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(photo.caption.isEmpty ? "Foto" : "Foto: \(photo.caption)")
        .accessibilityValue((selected ? "Ausgewählt" : "Nicht ausgewählt") + (foreign ? ", von \(photo.authorName)" : ""))
        .accessibilityAddTraits(selected ? AccessibilityTraits([.isButton, .isSelected]) : .isButton)
    }

    private var videosSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text("Eigene Videoclips").font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
            Text("Aus deiner Mediathek, bis zu \(TripFilmModel.maxVideos) Clips mit je höchstens \(Int(TripFilmPlanner.maxVideoSeconds)) Sekunden. Ihren Originalton kannst du unter Gestaltung zuschalten.")
                .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            ForEach(model.videos) { video in
                HStack(spacing: Stitch.Space.s) {
                    Group {
                        if let thumbnail = video.thumbnail { Image(uiImage: thumbnail).resizable().scaledToFill() } else { Stitch.selection }
                    }
                    .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(video.date?.formatted(.dateTime.day().month().year().locale(Locale(identifier: "de_DE"))) ?? "Ohne Datum")
                            .font(Stitch.Face.subheadline.weight(.semibold)).foregroundStyle(Stitch.ink)
                        Text("\(Int(video.duration.rounded())) s" + (video.duration > TripFilmPlanner.maxVideoSeconds ? " · wird gekürzt" : "") + (video.hasAudio ? "" : " · ohne Ton"))
                            .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                    }
                    Spacer()
                    Toggle("Im Film", isOn: Binding(get: { video.included }, set: { value in
                        if let index = model.videos.firstIndex(where: { $0.id == video.id }) { model.videos[index].included = value }
                    })).labelsHidden()
                    Button { model.remove(video) } label: { Image(systemName: "trash") }
                        .buttonStyle(HeaderIconButton()).accessibilityLabel("Video entfernen")
                }
                .padding(Stitch.Space.s)
                .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            }
            let importing = model.importing
            PhotosPicker(selection: $videoItems, maxSelectionCount: max(1, TripFilmModel.maxVideos - model.videos.count), matching: .videos) {
                HStack {
                    if importing { ProgressView() } else { Image(systemName: "video.badge.plus") }
                    Text(importing ? "Video wird geladen …" : "Video hinzufügen")
                }
            }
            .buttonStyle(StitchButton())
            .disabled(model.importing || model.videos.count >= TripFilmModel.maxVideos)
        }
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            Text("Gestaltung").font(Stitch.Face.headline).foregroundStyle(Stitch.ink)
            VStack(spacing: 0) {
                Toggle("Miniatur als Auftakt und Übergang", isOn: $model.useMiniature)
                Divider()
                Toggle("Orte und Route zeigen", isOn: $model.showPlaces)
                Divider()
                Toggle("Bildunterschriften zeigen", isOn: $model.showCaptions)
                Divider()
                Picker("Tempo", selection: $model.pace) { ForEach(TripFilmModel.Pace.allCases) { Text($0.title).tag($0) } }
                Divider()
                Picker("Qualität", selection: $model.quality) { ForEach(TripFilmModel.Quality.allCases) { Text($0.title).tag($0) } }
                Divider()
                Picker("Ton", selection: $model.sound) { ForEach(model.availableSounds) { Text($0.title).tag($0) } }
                    .accessibilityIdentifier("film-sound-picker")
                Divider()
                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                    Text(model.sound.detail).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                    if model.sound.usesMusic {
                        Button { model.togglePreview(store: store) } label: {
                            Label(model.isPreviewing ? "Probehören beenden" : "Musik probehören", systemImage: model.isPreviewing ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(TextActionButton())
                        .accessibilityIdentifier("film-music-preview")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Stitch.Space.xs)
            }
            .font(Stitch.Face.body).tint(Stitch.actionFill)
            .padding(.horizontal, Stitch.Space.m).padding(.vertical, Stitch.Space.xs)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        }
    }

    private var createBar: some View {
        VStack(spacing: Stitch.Space.xs) {
            if model.selectedCount == 0 {
                Text("Wähle mindestens ein Foto oder Video aus.").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            } else {
                let seconds = model.estimatedSeconds(store: store)
                Text("\(model.selectedCount) Clips · ca. \(seconds / 60):\(String(format: "%02d", seconds % 60)) Minuten")
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            }
            Button { model.start(store: store) } label: { Label("Film erstellen", systemImage: "film") }
                .buttonStyle(StitchButton(primary: true))
                .disabled(model.selectedCount == 0)
        }
        .padding(.horizontal, Stitch.Space.page).padding(.vertical, Stitch.Space.s)
        .background(.ultraThinMaterial)
    }

    // MARK: Rechnen

    private var rendering: some View {
        VStack(spacing: Stitch.Space.l) {
            Spacer(minLength: 0)
            Group {
                if let frame = model.previewFrame {
                    Image(uiImage: frame).resizable().scaledToFit()
                } else {
                    ZStack { Stitch.selection; ProgressView() }.aspectRatio(9 / 16, contentMode: .fit)
                }
            }
            .frame(maxHeight: 420)
            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
            .stitchElevation(.object)
            .accessibilityHidden(true)
            VStack(spacing: Stitch.Space.xs) {
                ProgressView(value: model.progress)
                Text(model.stage).font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                Text("Lass die App geöffnet, bis der Film fertig ist.").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            }
            .accessibilityElement(children: .combine)
            Button(role: .cancel) { model.cancel() } label: { Text("Abbrechen") }
                .buttonStyle(StitchButton())
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Stitch.Space.page)
    }

    // MARK: Ergebnis

    private func finished(_ url: URL) -> some View {
        ScrollView {
            VStack(spacing: Stitch.Space.m) {
                if let player = model.player {
                    VideoPlayer(player: player)
                        .aspectRatio(9 / 16, contentMode: .fit)
                        .frame(maxHeight: 520)
                        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                        .stitchElevation(.object)
                }
                if let message = model.message {
                    Label(message, systemImage: "info.circle").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                }
                ShareLink(item: FilmShareFile(url: url),
                          preview: SharePreview("Reisefilm", image: model.poster.map { Image(uiImage: $0) } ?? Image(systemName: "film"))) {
                    Label("Film teilen oder sichern", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(StitchButton(primary: true))
                Button {
                    TripFilmPlayback.activate()
                    model.player?.seek(to: .zero)
                    model.player?.play()
                } label: { Label("Nochmal ansehen", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(StitchButton())
                Button("Auswahl ändern") { model.backToSelection() }
                    .buttonStyle(TextActionButton())
                Text("Der Film liegt nur vorübergehend auf diesem iPhone. Sichere oder teile ihn jetzt; beim Schließen wird er gelöscht.")
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).multilineTextAlignment(.center)
            }
            .padding(.horizontal, Stitch.Space.page).padding(.vertical, Stitch.Space.m)
        }
    }

    private func failed(_ message: String) -> some View {
        VStack(spacing: Stitch.Space.m) {
            Spacer(minLength: 0)
            Image(systemName: "exclamationmark.triangle").font(.system(size: 38)).foregroundStyle(Stitch.warning)
            Text("Der Film konnte nicht erstellt werden").font(Stitch.Face.headline).foregroundStyle(Stitch.ink).multilineTextAlignment(.center)
            Text(message).font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft).multilineTextAlignment(.center)
            Button { model.backToSelection() } label: { Text("Zurück zur Auswahl") }
                .buttonStyle(StitchButton(primary: true))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Stitch.Space.page)
        .accessibilityElement(children: .contain)
    }
}

/// Vorschaubild der Auswahl, lädt klein im Hintergrund.
private struct FilmThumb: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else { Stitch.selection.overlay { Image(systemName: "photo").foregroundStyle(Stitch.inkSoft) } }
        }
        .task(id: url) {
            image = await Task.detached(priority: .utility) { TripFilmImages.load(url, maxPixel: 320) }.value
        }
    }
}
