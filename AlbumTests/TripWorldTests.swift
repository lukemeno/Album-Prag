import XCTest
import AVFoundation
import UIKit
@testable import Album

@MainActor final class TripWorldTests: XCTestCase {
    func testRainSuggestionLeavesOtherDaysAndRejectedIdeasAlone() throws {
        let day = try XCTUnwrap(TripDay(rawValue:"2026-10-05"))
        let other = try XCTUnwrap(TripDay(rawValue:"2026-10-06"))
        let places = [Place(title:"Galerie", plannedDate:other), Place(title:"Theater", passedBy:["Alex"]),
                      Place(title:"Markthalle", visited:true), Place(title:"Stadtmuseum"), Place(title:"Park")]
        let suggestion = RainPlan.alternative(places:places,day:day,me:"Alex")
        XCTAssertEqual(suggestion?.title, "Stadtmuseum")
        XCTAssertNil(suggestion?.plannedDate)
    }

    func testShareQueueKeepsImagePrivateUntilSelection() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let inbox = ShareInbox(root:root.appendingPathComponent("Shared"))
        let store = AlbumStore(root:root.appendingPathComponent("Local"),shareInbox:inbox)
        let key = MagicImportTrip.key(for:store.data)
        try inbox.saveContext(ShareContext(tripKey:key,albumID:store.data.albumID))
        let item = ShareQueueItem(payload:MagicImportShareFiles.screenshotMarker,url:nil,tripKey:key)
        let sidecar = MagicImportSidecar(tripKey:key,url:nil,note:item.payload,createdAt:item.createdAt)
        try MagicImportShareFiles.write(image:Data([1,2]),sidecar:sidecar,id:item.id,inbox:inbox)
        try inbox.save(item)
        store.drainShareQueue()
        XCTAssertTrue(store.hasPendingScreenshot)
        XCTAssertTrue(store.collectionPosts.isEmpty)
        XCTAssertEqual(inbox.items().map(\.id), [item.id])
        try inbox.remove(item)
        MagicImportShareFiles.remove(id:item.id,inbox:inbox)
        store.drainShareQueue()
        XCTAssertFalse(store.hasPendingScreenshot)
    }

    func testReadsScreenshotOnDevice() async throws {
        let renderer = UIGraphicsImageRenderer(size:CGSize(width:420,height:160))
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x:0,y:0,width:420,height:160))
            ("Museum" as NSString).draw(at:CGPoint(x:38,y:36),withAttributes:[.font:UIFont.boldSystemFont(ofSize:60), .foregroundColor:UIColor.black])
        }
        let text = try await MagicImportOCR.recognize(XCTUnwrap(image.pngData()))
        XCTAssertTrue(text.localizedCaseInsensitiveContains("Museum"))
    }

    func testLiveStateExcludesLodgingAndDropsOldWalkAfterVisit() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let store = AlbumStore(root:folder, shareInbox:ShareInbox(root:folder), publishesShareContext:false)
        let day = store.tripCalendar.today
        store.data.trip.startDate = day
        store.data.trip.endDate = day
        store.data.places = [Place(title:"Hotel",category:"Unterkunft",franked:true,plannedDate:day,dayOrder:0),
                             Place(title:"Park",franked:true,plannedDate:day,dayOrder:1),
                             Place(title:"Galerie",franked:true,plannedDate:day,dayOrder:2)]
        let before = TripLive.content(store,meeting:"Brunnen",walking:"ca. 3 Min. zu Fuß · von hier").state
        XCTAssertEqual(before.headline,"Park")
        XCTAssertEqual(before.meeting,"Brunnen")
        XCTAssertEqual(before.walking,"ca. 3 Min. zu Fuß")
        store.data.places[1].visited = true
        let after = TripLive.content(store,previous:before).state
        XCTAssertEqual(after.headline,"Galerie")
        XCTAssertNil(after.walking)
        XCTAssertNil(after.meeting)
    }

    func testLandscapeAndTimeUseTripData() {
        var data = AlbumData()
        data.trip.destination = "Pragelato"
        data.trip.timeZoneIdentifier = "Asia/Tokyo"
        let now = Date(timeIntervalSince1970: 12 * 3600)
        let world = TripWorld(data: data, now: now)
        XCTAssertEqual(world.landscape, .city)
        XCTAssertTrue(world.night)
        XCTAssertEqual(world, TripWorld(data: data, now: now))
        data.trip.destination = "Reykjavík"
        XCTAssertEqual(TripWorld(data: data).landscape, .ice)
        XCTAssertFalse(TripWorld(data: data, now: now, keepsake: true).night)
    }

    func testOnlyChosenPlacesGuestsAndMemoriesShapeWorld() {
        var data = AlbumData()
        data.places = [
            Place(id:"a", title:"Hütte", deleted:true, visited:true),
            Place(id:"b", title:"Strand"),
            Place(id:"c", title:"Markt", approvals:["A","A"]),
            Place(id:"d", title:"Tor"),
            Place(id:"e", title:"Gipfel", deferred:true, approvals:["A"])
        ]
        data.tripMemories = [TripMemoryPhoto(placeID:"d",authorName:"A",width:20,height:30,sha256:"x",thumbnailSHA256:"y")]
        XCTAssertEqual(TripWorld(data:data).landscape, .city)
        let world = TripWorld(data:data, guestVotes:["b":3])
        XCTAssertEqual(world.landscape, .coast)
        XCTAssertEqual(world.spots.map(\.id), ["d","b","c"])
        XCTAssertEqual(world.spots.map(\.votes), [0,3,1])
    }

    func testMuseumReadsOnlyRequestedTripsAndDoesNotCountFutureTripAsPast() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let id = UUID()
        let folder = root.appendingPathComponent("Trips").appendingPathComponent(id.uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var data = AlbumData()
        data.trip.destination = "Lisboa"
        data.trip.startDate = TripDay(rawValue:"2099-01-01")
        data.places = [Place(title:"A",visited:true), Place(title:"B",deleted:true,visited:true)]
        try JSONEncoder().encode(data).write(to:folder.appendingPathComponent("album.json"))
        let pieces = await MuseumPiece.scan(folder:root, ids:[UUID(),id])
        XCTAssertEqual(pieces.map(\.id), [id])
        XCTAssertEqual(pieces.first?.places,1)
        XCTAssertNil(pieces.first?.year)
        XCTAssertEqual(pieces.first?.world.landscape, .lisbon)
    }

    func testWorldSnapshots() async throws {
        for (city,expected) in [("Prag", TripWorld.Landscape.prague), ("Lissabon", .lisbon), ("Paris", .paris),
                                ("Japan", .japan), ("Island", .ice), ("Mallorca", .coast), ("Tirol", .mountain), ("Hamburg", .city)] {
            var data = AlbumData()
            data.trip.destination = city
            data.places = [Place(title:"Markt",visited:true), Place(title:"Park", approvals:["A","B"])]
            let world = TripWorld(data:data, keepsake:true)
            XCTAssertEqual(world.landscape, expected)
            if expected.model != nil { XCTAssertNotNil(world.url) }
            let frames = await AlbumWorldArtwork.images(world,count:1)
            let frame = try XCTUnwrap(frames.first)
            XCTAssertGreaterThan(try XCTUnwrap(frame.pngData()).count, 12000)
            let attachment = XCTAttachment(image:frame)
            attachment.name = "world-" + city
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testWorldFromPlannedPlacesRendersDifferentFromEmptyDestination() async throws {
        var data = AlbumData()
        data.trip.destination = "Hamburg"
        let empty = TripWorld(data:data, keepsake:true)
        let day = try XCTUnwrap(TripDay(rawValue:"2026-10-04"))
        let sample = [("Hotel", "Unterkunft", 53.55, 9.97), ("Garten", "Park", 53.56, 9.99),
                      ("Speicher", "Museum", 53.545, 9.994), ("Hafen", "Aussicht", 53.543, 9.984),
                      ("Markt", "Shopping", 53.55, 10.01), ("Abendessen", "Restaurant", 53.555, 10.004)]
        data.places = sample.enumerated().map { index, item in
            Place(id:String(index),title:item.0,category:item.1,lat:item.2,lng:item.3,
                  franked:true,plannedDate:day,dayOrder:index)
        }
        let world = TripWorld(data:data, keepsake:true)
        XCTAssertEqual(world.landscape, .city)
        XCTAssertEqual(world.geography.route, data.places.map(\.id))
        let before = await AlbumWorldArtwork.images(empty,count:1)
        let after = await AlbumWorldArtwork.images(world,count:1)
        let image = try XCTUnwrap(after.first)
        XCTAssertNotEqual(try XCTUnwrap(before.first?.pngData()), try XCTUnwrap(image.pngData()))
        let attachment = XCTAttachment(image:image)
        attachment.name = "world-Hamburg-Route"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testFullHDExportAtClipLimitWithRotatedVideo() async throws {
        guard let source = ProcessInfo.processInfo.environment["ALBUM_PORTRAIT_VIDEO_QA"] else {
            throw XCTSkip("Für den Langtest das zweifarbige Testvideo aus REISEWELTEN.md angeben")
        }
        let video = URL(fileURLWithPath: source)
        let input = AVURLAsset(url:video)
        let videoTracks = try await input.loadTracks(withMediaType:.video)
        let transform = try await XCTUnwrap(videoTracks.first).load(.preferredTransform)
        XCTAssertEqual(abs(transform.b), 1, accuracy: 0.001)
        let seconds = try await input.load(.duration).seconds
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let photos = try ["imgPhotoOldTown", "imgPhotoCharlesBridge", "imgPhotoLetna"].map { name in
            let url = root.appendingPathComponent(name + ".jpg")
            try XCTUnwrap(UIImage(named:name)?.jpegData(compressionQuality:0.93)).write(to:url)
            return url
        }
        var data = AlbumData()
        data.trip.destination = "Prag"
        let start = Date(timeIntervalSince1970:1791108000)
        let clips = (0..<40).map { index in
            let media: TripFilmClip.Media = index % 8 == 0 ? .video(video,duration:seconds) : .photo(photos[index % 3])
            return TripFilmClip(id:String(index),media:media,date:start.addingTimeInterval(Double(index) * 3600),
                                caption:"Prag · \(index+1)",placeID:nil,latitude:50.08+Double(index % 3)/100,longitude:14.42)
        }
        let plan = TripFilmPlanner.make(clips:clips,places:[],calendar:TripCalendar(trip:data.trip),title:"Prag",
                                        options:.init(photoSeconds:1.6,showPlaces:true,showCaptions:true))
        let frames = await AlbumWorldArtwork.images(TripWorld(data:data,keepsake:true),count:48)
        let renderer = TripFilmRenderer(plan:plan,world:frames,high:true,sound:.mixed)
        let url = try await renderer.run { _, _ in }
        defer { try? FileManager.default.removeItem(at:url) }
        XCTAssertNil(renderer.audioIssue)
        let output = AVURLAsset(url:url)
        let tracks = try await output.loadTracks(withMediaType:.video)
        let size = try await XCTUnwrap(tracks.first).load(.naturalSize)
        XCTAssertEqual(size, CGSize(width:1080,height:1920))
        let audio = try await output.loadTracks(withMediaType:.audio)
        let range = try await XCTUnwrap(audio.first).load(.timeRange)
        XCTAssertEqual(range.end.seconds,plan.totalDuration,accuracy:0.12)
        let duration = try await output.load(.duration)
        XCTAssertEqual(duration.seconds,plan.totalDuration,accuracy:0.12)
        // The rotation tag moves the blue half to the top, the red half to the bottom.
        let reader = AVAssetImageGenerator(asset:output)
        reader.requestedTimeToleranceBefore = .zero
        reader.requestedTimeToleranceAfter = .zero
        let samples = plan.segments.filter { if case .video = $0.kind { return true }; return false }
        XCTAssertEqual(samples.count,5)
        for segment in samples {
            let time = CMTime(seconds:segment.start + segment.duration / 2, preferredTimescale:600)
            let frame = try await reader.image(at:time).image
            let bitmap = try XCTUnwrap(CGContext(data:nil,width:1,height:2,bitsPerComponent:8,bytesPerRow:4,
                                                 space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
            bitmap.interpolationQuality = .medium
            bitmap.draw(frame,in:CGRect(x:0,y:0,width:1,height:2))
            let bytes = try XCTUnwrap(bitmap.data).assumingMemoryBound(to:UInt8.self)
            XCTAssertGreaterThan(Int(bytes[2]) - Int(bytes[0]), 40, "Blau fehlt bei \(time.seconds) s")
            XCTAssertGreaterThan(Int(bytes[4]) - Int(bytes[6]), 40, "Rot fehlt bei \(time.seconds) s")
        }
        let attachment = XCTAttachment(contentsOfFile:url)
        attachment.name = "full-hd-40.mp4"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testFilmRendersPortraitVideoWithMovingWorldAndRoute() async throws {
        var data = AlbumData()
        data.trip.destination = "Prag"
        let frames = await AlbumWorldArtwork.images(TripWorld(data:data,keepsake:true),count:48)
        XCTAssertEqual(frames.count,48)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let media = [("imgPhotoCharlesBridge","Die Karlsbrücke",50.0865,14.4114),
                     ("imgPhotoOldTown","Der Altstädter Ring",50.0875,14.4213),
                     ("imgPhotoLetna","Über der Moldau",50.0958,14.4196)]
        let start = try XCTUnwrap(ISO8601DateFormatter().date(from:"2026-10-04T10:00:00Z"))
        let clips = try [2,1,0].map { i in
            let (name,caption,lat,lon) = media[i]
            let file = root.appendingPathComponent(name + ".jpg")
            try XCTUnwrap(UIImage(named:name)?.jpegData(compressionQuality:0.92)).write(to:file)
            return TripFilmClip(id:String(i),media:.photo(file),date:start.addingTimeInterval([0,15400,86400][i]),
                                caption:caption,placeID:nil,latitude:lat,longitude:lon)
        }
        let plan = TripFilmPlanner.make(clips:clips,places:[],calendar:TripCalendar(trip:data.trip),title:"Prag",
                                        options:.init(photoSeconds:2.2,showPlaces:true,showCaptions:true))
        XCTAssertEqual(plan.route.count,3)
        XCTAssertEqual(plan.segments.compactMap(\.caption),media.map { $0.1 })
        let renderer = TripFilmRenderer(plan:plan,world:frames,high:false)
        let url = try await renderer.run { _, _ in }
        defer { try? FileManager.default.removeItem(at:url) }
        let asset = AVURLAsset(url:url)
        let music = try await asset.loadTracks(withMediaType:.audio)
        XCTAssertEqual(music.count, 1)
        let tracks = try await asset.loadTracks(withMediaType:.video)
        let size = try await XCTUnwrap(tracks.first).load(.naturalSize)
        XCTAssertEqual(size, CGSize(width:720,height:1280))
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds,plan.totalDuration,accuracy:0.1)
        let attachment = XCTAttachment(contentsOfFile:url)
        attachment.name = "film-prag.mp4"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
