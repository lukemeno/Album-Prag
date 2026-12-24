import XCTest
import AVFoundation
import UIKit
@testable import Album

/// Echte Tonprüfung des Reisefilms: Der Film wird wirklich gerendert und der Ton danach aus der MP4 zurückgelesen.
/// Fehlerarten, die hier abgedeckt sind: stumme Datei trotz Tonwunsch, Ton außerhalb des Clipfensters, Musik, die nicht unter den
/// Originalton absinkt, Clip ohne Tonspur, Absenkungsrampen, die sich überlappen, Abbruch mit liegengebliebenen Tempdateien.
final class TripFilmAudioTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("TripFilmAudioTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    // MARK: Soundtrack

    func testSoundtrackIsDeterministicQuietAndFadesInAndOut() async throws {
        let url = root.appendingPathComponent("music.caf")
        try TripFilmSoundtrack.write(duration: 6, seed: TripFilmSoundtrack.seed(for: "Prag"), to: url)
        let all = try await levels(of: url, windows: [0...6, 0...0.05, 5.95...6, 1.2...4.8])
        XCTAssertEqual(all.duration, 6, accuracy: 0.05)
        XCTAssertEqual(all.trackCount, 1)
        XCTAssertGreaterThan(all.rms[0], 0.01, "Musik ist praktisch stumm")
        XCTAssertLessThan(all.rms[0], 0.15, "Musik ist nicht mehr dezent")
        XCTAssertLessThan(all.peak, 0.7, "Musik übersteuert")
        XCTAssertLessThan(all.rms[1], 0.003, "Kein Einblenden am Anfang")
        XCTAssertLessThan(all.rms[2], 0.003, "Kein Ausblenden am Ende")
        XCTAssertGreaterThan(all.rms[3], 0.01)

        let a = TripFilmSoundtrack.previewWAV(seconds: 1, seed: 5)
        XCTAssertEqual(a, TripFilmSoundtrack.previewWAV(seconds: 1, seed: 5), "Gleicher Startwert muss gleiche Musik ergeben")
        // Compare different tonics. The low bits only vary the later melody.
        XCTAssertNotEqual(a, TripFilmSoundtrack.previewWAV(seconds: 1, seed: 5 | (1 << 16)))
        XCTAssertEqual(a.count, 44 + 44_100 * 4)
        XCTAssertEqual(String(decoding: a.prefix(4), as: UTF8.self), "RIFF")
    }

    // MARK: Zeitleiste (rein)

    func testClipWindowsFollowTheCrossfadesOfThePlan() {
        let plan = makePlan(video: URL(fileURLWithPath: "/clip.mov"))
        let clips = TripFilmAudioPlan.clips(in: plan)
        XCTAssertEqual(clips.count, 1)
        XCTAssertEqual(clips[0].start, 2.0, accuracy: 1e-9)
        XCTAssertEqual(clips[0].duration, 2.0, accuracy: 1e-9)
        XCTAssertEqual(clips[0].fadeIn, 0.5, accuracy: 1e-9, "Einblenden folgt der Bildüberblendung")
        XCTAssertEqual(clips[0].fadeOut, 0.5, accuracy: 1e-9, "Ausblenden folgt der Überblendung in den Abspann")
    }

    func testDuckingRampsMergeNearbyClipsAndNeverOverlap() {
        let ramps = TripFilmAudioPlan.duckingRamps(spans: [10.3...14.3, 5.3...8.3, 8.8...9.4], total: 30, bed: 0.6, duck: 0.1)
        // 5.3…9.4 ist eine Absenkung (Lücke 0,5 s), 10.3…14.3 liegt nur 0,9 s dahinter und wird mit eingeschlossen.
        XCTAssertEqual(ramps.count, 2)
        XCTAssertEqual(ramps[0].to, 0.1)
        XCTAssertEqual(ramps[0].end, 5.3, accuracy: 1e-9)
        XCTAssertEqual(ramps[1].from, 0.1)
        XCTAssertEqual(ramps[1].start, 14.3, accuracy: 1e-9)
        for pair in zip(ramps, ramps.dropFirst()) { XCTAssertLessThanOrEqual(pair.0.end, pair.1.start) }

        let apart = TripFilmAudioPlan.duckingRamps(spans: [2...3, 10...11], total: 30, bed: 0.6, duck: 0.1)
        XCTAssertEqual(apart.count, 4)
        for pair in zip(apart, apart.dropFirst()) { XCTAssertLessThanOrEqual(pair.0.end, pair.1.start) }

        let atStart = TripFilmAudioPlan.duckingRamps(spans: [0...2], total: 30, bed: 0.6, duck: 0.1)
        XCTAssertEqual(atStart.first?.start, 0)
        XCTAssertEqual(atStart.first?.end, 0, "Ein Clip bei 0 senkt die Musik sofort ab")
        XCTAssertTrue(TripFilmAudioPlan.duckingRamps(spans: [], total: 30, bed: 0.6, duck: 0.1).isEmpty)
        XCTAssertEqual(TripFilmAudioPlan.duckingRamps(spans: [28...40], total: 30, bed: 0.6, duck: 0.1).count, 1, "Kein Anheben nach dem Ende des Films")
    }

    // MARK: Gerenderter Film

    func testPhotoOnlyFilmGetsRealMusic() async throws {
        let plan = makePlan(video: nil)
        let renderer = TripFilmRenderer(plan: plan, world: [], high: false, sound: .music)
        let url = try await renderer.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await levels(of: url, windows: [1.0...2.0, 3.0...3.5])
        XCTAssertEqual(result.trackCount, 1, "Ein Fotofilm mit Musik braucht eine Tonspur")
        XCTAssertEqual(result.duration, plan.totalDuration, accuracy: 0.15)
        XCTAssertGreaterThan(result.rms[0], 0.01, "Tonspur ist stumm")
        XCTAssertEqual(renderer.deliveredSound, .music)
        XCTAssertNil(renderer.audioIssue)
        let video = try await AVURLAsset(url: url).loadTracks(withMediaType: .video)
        XCTAssertEqual(video.count, 1)
    }

    func testOldInitializerRendersWithMusicByDefault() async throws {
        let renderer = TripFilmRenderer(plan: makePlan(video: nil), world: [], high: false)
        let url = try await renderer.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: url) }
        let tracks = try await AVURLAsset(url: url).loadTracks(withMediaType: .audio)
        XCTAssertEqual(tracks.count, 1)
        XCTAssertEqual(renderer.deliveredSound, .music)
    }

    func testOriginalSoundPlaysOnlyInsideItsClipAndMixedAddsDuckedMusic() async throws {
        let clip = root.appendingPathComponent("tone.mov")
        try await makeToneVideo(at: clip, seconds: 2.5, tone: 440)
        let plan = makePlan(video: clip)
        // Fenster: Foto-Zeit (nur Musik), Clip-Zeit (Ton 440 Hz mit Amplitude 0,4, also RMS ≈ 0,28).
        let windows: [ClosedRange<Double>] = [0.9...1.9, 2.6...3.4]

        let original = TripFilmRenderer(plan: plan, world: [], high: false, sound: .original)
        let originalURL = try await original.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: originalURL) }
        let o = try await levels(of: originalURL, windows: windows)
        XCTAssertEqual(o.trackCount, 1)
        XCTAssertEqual(original.deliveredSound, .original)
        XCTAssertLessThan(o.rms[0], 0.003, "Originalton läuft außerhalb des Clips")
        XCTAssertEqual(o.rms[1], 0.28, accuracy: 0.05, "Originalton fehlt oder ist verzerrt")

        let mixed = TripFilmRenderer(plan: plan, world: [], high: false, sound: .mixed)
        let mixedURL = try await mixed.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: mixedURL) }
        let m = try await levels(of: mixedURL, windows: windows)
        XCTAssertEqual(mixed.deliveredSound, .mixed)
        XCTAssertGreaterThan(m.rms[0], 0.01, "Musik fehlt vor dem Clip")
        XCTAssertEqual(m.rms[1], o.rms[1], accuracy: 0.03, "Musik wird unter dem Originalton nicht abgesenkt")
        XCTAssertLessThan(m.peak, 0.95)
    }

    func testClipWithoutAudioTrackNeitherFailsNorGetsInventedSound() async throws {
        let clip = root.appendingPathComponent("silent.mov")
        try await makeToneVideo(at: clip, seconds: 2.5, tone: nil)
        let plan = makePlan(video: clip)

        let original = TripFilmRenderer(plan: plan, world: [], high: false, sound: .original)
        let originalURL = try await original.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: originalURL) }
        let none = try await AVURLAsset(url: originalURL).loadTracks(withMediaType: .audio)
        XCTAssertTrue(none.isEmpty, "Ohne Originalton darf keine Tonspur entstehen")
        XCTAssertEqual(original.deliveredSound, .silent)
        XCTAssertNotNil(original.audioIssue, "Der Film ist stumm, das muss gemeldet werden")
        let video = try await AVURLAsset(url: originalURL).loadTracks(withMediaType: .video)
        XCTAssertEqual(video.count, 1)

        let mixed = TripFilmRenderer(plan: plan, world: [], high: false, sound: .mixed)
        let mixedURL = try await mixed.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: mixedURL) }
        let result = try await levels(of: mixedURL, windows: [1.0...2.0])
        XCTAssertEqual(mixed.deliveredSound, .music, "Beides ohne Originalton fällt auf Musik zurück")
        XCTAssertGreaterThan(result.rms[0], 0.01)
        XCTAssertNil(mixed.audioIssue)

        let off = TripFilmRenderer(plan: plan, world: [], high: false, sound: .silent)
        let offURL = try await off.run { _, _ in }
        defer { try? FileManager.default.removeItem(at: offURL) }
        let silentTracks = try await AVURLAsset(url: offURL).loadTracks(withMediaType: .audio)
        XCTAssertTrue(silentTracks.isEmpty)
        XCTAssertNil(off.audioIssue)
    }

    func testCancelledRenderLeavesNoTemporaryFiles() async throws {
        func leftovers() -> Set<String> {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? []
            return Set(names.filter { $0.hasPrefix("TripFilmWork-") || $0.hasPrefix("Reisefilm-") })
        }
        let before = leftovers()
        let renderer = TripFilmRenderer(plan: makePlan(video: nil), world: [], high: false, sound: .music)
        let task = Task { try await renderer.run { _, _ in } }
        try await Task.sleep(nanoseconds: 150_000_000)
        task.cancel()
        do {
            let url = try await task.value
            try? FileManager.default.removeItem(at: url)
            XCTFail("Der Film hätte abgebrochen werden müssen")
        } catch is CancellationError {
        }
        XCTAssertEqual(leftovers().subtracting(before), [], "Tempdateien blieben nach dem Abbruch liegen")
    }

    // MARK: Hilfen

    /// Opener 1,5 s, Foto 2 s (1 s Überblendung), optional Video 2 s (0,5 s), Abspann 1,5 s (0,5 s). Gesamt 5 s.
    private func makePlan(video: URL?) -> TripFilmPlan {
        var segments: [TripFilmPlan.Segment] = []
        func add(_ kind: TripFilmPlan.Kind, _ duration: Double) {
            let overlap = segments.isEmpty ? 0 : (segments.count == 1 ? 1.0 : 0.5)
            let start = segments.last.map { $0.start + $0.duration - overlap } ?? 0
            segments.append(.init(kind: kind, start: start, duration: duration, overlapIn: overlap, headline: nil, caption: nil, index: segments.count))
        }
        add(.opener, 1.5)
        add(.photo(photo()), 2)
        if let video { add(.video(video), 2) }
        add(.outro, 1.5)
        return TripFilmPlan(title: "Prag", subtitle: "", closing: "", segments: segments, route: [], stopTitles: [],
                            totalDuration: segments.last.map { $0.start + $0.duration } ?? 0)
    }

    private func photo() -> URL {
        let url = root.appendingPathComponent("photo.jpg")
        if !FileManager.default.fileExists(atPath: url.path) {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800)).image { context in
                UIColor.systemTeal.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
            }
            try? image.jpegData(compressionQuality: 0.8)?.write(to: url)
        }
        return url
    }

    /// RMS je Fenster (Sekunden), Spitzenwert, Gesamtdauer und Anzahl der Tonspuren, gelesen aus der fertigen Datei.
    private func levels(of url: URL, windows: [ClosedRange<Double>]) async throws -> (rms: [Double], peak: Double, duration: Double, trackCount: Int) {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        guard let track = tracks.first else { return (windows.map { _ in 0 }, 0, duration, 0) }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false, AVNumberOfChannelsKey: 2, AVSampleRateKey: 44_100])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var sums = windows.map { _ in 0.0 }, counts = windows.map { _ in 0.0 }
        var peak = 0.0, frame = 0.0
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let length = CMBlockBufferGetDataLength(block)
            var data = [Int16](repeating: 0, count: length / 2)
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: &data)
            for index in stride(from: 0, to: data.count - 1, by: 2) {
                let t = frame / 44_100
                frame += 1
                let value = Double(data[index]) / 32_768
                peak = max(peak, abs(value))
                for (i, window) in windows.enumerated() where window.contains(t) { sums[i] += value * value; counts[i] += 1 }
            }
        }
        return (zip(sums, counts).map { $1 > 0 ? ($0 / $1).squareRoot() : 0 }, peak, duration, tracks.count)
    }

    /// Kleines Quicktime-Video mit Dauerton (Mono, AAC) oder ohne Tonspur.
    private func makeToneVideo(at url: URL, seconds: Double, tone: Double?) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 240])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 320, kCVPixelBufferHeightKey as String: 240])
        writer.add(video)
        var audio: AVAssetWriterInput?
        var chunks: [CMSampleBuffer] = []
        if let tone {
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1])
            writer.add(input)
            audio = input
            let source = root.appendingPathComponent("\(UUID().uuidString).caf")
            let format = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100, channels: 1, interleaved: false))
            let total = Int(seconds * 44_100)
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total)))
            buffer.frameLength = AVAudioFrameCount(total)
            for i in 0..<total { buffer.floatChannelData![0][i] = Float(0.4 * sin(2 * Double.pi * tone * Double(i) / 44_100)) }
            let file = try AVAudioFile(forWriting: source, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false],
                                     commonFormat: .pcmFormatFloat32, interleaved: false)
            try file.write(from: buffer)
            let asset = AVURLAsset(url: source)
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: try await asset.loadTracks(withMediaType: .audio)[0], outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
            reader.add(output)
            XCTAssertTrue(reader.startReading())
            while let sample = output.copyNextSampleBuffer() { chunks.append(sample) }
        }
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        func feed(upTo seconds: Double) {
            while let audio, audio.isReadyForMoreMediaData, let first = chunks.first,
                  CMSampleBufferGetPresentationTimeStamp(first).seconds <= seconds {
                audio.append(first)
                chunks.removeFirst()
            }
        }
        for frame in 0..<Int(seconds * 30) {
            while !video.isReadyForMoreMediaData { feed(upTo: Double(frame) / 30 + 1); try await Task.sleep(nanoseconds: 1_000_000) }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, try XCTUnwrap(adaptor.pixelBufferPool), &buffer)
            adaptor.append(try XCTUnwrap(buffer), withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30))
            feed(upTo: Double(frame) / 30 + 1)
        }
        video.markAsFinished()
        while !chunks.isEmpty { feed(upTo: .infinity); try await Task.sleep(nanoseconds: 1_000_000) }
        audio?.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed, writer.error?.localizedDescription ?? "")
    }
}
