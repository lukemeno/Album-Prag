import SwiftUI

struct MuseumPiece: Identifiable {
    let id: UUID
    let title: String
    let year: Int?
    let route: String
    let places: Int
    let memories: Int
    let world: TripWorld

    init(id: UUID, data: AlbumData) {
        self.id = id
        let trip = data.trip
        title = trip.title?.nilIfEmpty ?? trip.destination?.nilIfEmpty ?? "Reise"
        let calendar = TripCalendar(trip:trip)
        route = calendar.rangeLabel(wideMonth:true) ?? "Ohne Datum"
        if let day = trip.startDate, day <= calendar.today {
            year = Int(day.rawValue.prefix(4))
        } else { year = nil }
        places = data.places.filter { !$0.deleted && $0.visited }.count
        memories = data.tripMemories.filter { !$0.deleted }.count
        world = TripWorld(data:data, keepsake:true)
    }

    static func scan(folder: URL, ids: [UUID]) async -> [Self] {
        await Task.detached(priority:.userInitiated) {
            var pieces = [Self]()
            for id in ids {
                let file = folder.appendingPathComponent("Trips").appendingPathComponent(id.uuidString).appendingPathComponent("album.json")
                guard let bytes = try? Data(contentsOf:file), let data = try? JSONDecoder().decode(AlbumData.self,from:bytes) else { continue }
                pieces.append(MuseumPiece(id:id,data:data))
            }
            return pieces
        }.value
    }
}

struct TripMuseum: View {
    @Environment(TripLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var pieces: [MuseumPiece] = []
    @State private var loading = true
    @State private var year: Int?
    @State private var pictures = [UUID:UIImage]()
    @State private var card: UIImage?
    @State private var generating = false
    let select: (UUID) -> Void

    private var visible: [MuseumPiece] { pieces.filter { year == nil || year == $0.year } }
    private var years: [Int] { Set(pieces.compactMap(\.year)).sorted(by:>) }
    private var recap: MuseumPoster { MuseumPoster(year:year, pieces:visible, pictures:pictures) }

    var body: some View {
        NavigationStack {
            ScrollView {
                if loading { ProgressView("Welten zusammensetzen").padding() }
                else if pieces.isEmpty {
                    ContentUnavailableView("Noch keine Ausstellungsstücke",systemImage:"building.columns")
                } else {
                    VStack(alignment:.leading,spacing:22) {
                        if !years.isEmpty {
                            ScrollView(.horizontal,showsIndicators:false) {
                                HStack {
                                    FilterChip(title:"Alle Reisen",selected:year == nil) { year = nil }
                                    ForEach(years,id:\.self) { item in
                                        FilterChip(title:String(item),selected:year == item) { year = item }
                                    }
                                }
                            }
                        }
                        if let year {
                            Text("Euer \(String(year))").font(Stitch.Face.title(32))
                            recap.clipShape(RoundedRectangle(cornerRadius:28))
                            if let card {
                                let image = Image(uiImage:card)
                                ShareLink(item:image,preview:SharePreview("Reisejahr \(String(year))",image:image)) {
                                    Label("Jahresrückblick teilen",systemImage:"square.and.arrow.up")
                                }.buttonStyle(StitchButton(primary:true))
                            } else {
                                Button(generating ? "Karte entsteht …" : "Jahreskarte erstellen") { makeCard() }
                                    .buttonStyle(StitchButton(primary:true)).disabled(generating)
                                    .accessibilityIdentifier("museum-export")
                            }
                        }
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:145),spacing:12)],spacing:20) {
                            ForEach(visible) { piece in
                                Button { select(piece.id); dismiss() } label: {
                                    VStack(alignment:.leading,spacing:5) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius:24).fill(LinearGradient(colors:piece.world.skyline,startPoint:.top,endPoint:.bottom))
                                            if let image = pictures[piece.id] {
                                                Image(uiImage:image).resizable().scaledToFit()
                                                    .shadow(color:.indigo.opacity(0.18),radius:6,y:8)
                                            } else {
                                                Image(systemName:"cube.transparent").font(.title).foregroundStyle(.indigo)
                                            }
                                        }.aspectRatio(1,contentMode:.fit)
                                        Text(piece.title).font(Stitch.Face.headline).lineLimit(2)
                                        Text(piece.route).font(Stitch.Face.footnote).foregroundStyle(.secondary)
                                        Text("\(piece.places) besucht · \(piece.memories) Fotos").font(.caption2.weight(.medium))
                                    }.frame(maxWidth:.infinity,alignment:.leading)
                                }
                                .buttonStyle(JournalPress())
                                .task(id:piece.id) { await load(piece) }
                            }
                        }
                    }.padding(18)
                }
            }
            .background(PaperBackground())
            .navigationTitle("Reisemuseum")
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Schließen") { dismiss() } } }
            .task {
                let ids = library.entries.filter { $0.unavailableReason == nil }
                    .sorted { ($0.startDate?.rawValue ?? "") > ($1.startDate?.rawValue ?? "") }.map(\.id)
                pieces = await MuseumPiece.scan(folder:library.root,ids:ids)
                loading = false
            }
            .onChange(of:year) { _,_ in card = nil }
        }
    }

    private func load(_ piece: MuseumPiece) async {
        guard pictures[piece.id] == nil else { return }
        let frames = await AlbumWorldArtwork.images(piece.world,count:1)
        if !Task.isCancelled { pictures[piece.id] = frames.first }
    }

    private func makeCard() {
        let selection = year
        generating = true
        Task { @MainActor in
            defer { generating = false }
            for piece in visible.prefix(3) { await load(piece) }
            guard year == selection else { return }
            let renderer = ImageRenderer(content:recap.frame(width:360).environment(\.colorScheme,.light))
            renderer.scale = 3
            card = renderer.uiImage
        }
    }
}

private struct MuseumPoster: View {
    let year: Int?
    let pieces: [MuseumPiece]
    let pictures: [UUID:UIImage]

    var body: some View {
        VStack(spacing:8) {
            Text("ALBUM   /   \(String(year ?? 0))").tracking(3).font(.system(size:12,weight:.heavy))
            ZStack {
                ForEach(Array(pieces.prefix(3).enumerated().reversed()),id:\.element.id) { index,piece in
                    if let image = pictures[piece.id] {
                        Image(uiImage:image).resizable().scaledToFit()
                            .frame(width:index == 0 ? 216:128)
                            .shadow(color:.indigo.opacity(0.18),radius:8,y:10)
                            .offset(x:index == 0 ? 0 : (index == 1 ? -91:91), y:index == 0 ? 33:-64)
                    }
                }
            }.frame(height:268)
            Text(pieces.prefix(3).map(\.title).joined(separator:" · ")).font(.system(size:30,weight:.black,design:.rounded))
                .lineLimit(3).minimumScaleFactor(0.55).multilineTextAlignment(.center)
            let total = pieces.reduce(0) { $0 + $1.places }
            Text("\(pieces.count) \(pieces.count == 1 ? "Reise" : "Reisen")  ·  \(total) besucht  ·  \(pieces.reduce(0) { $0 + $1.memories }) Fotos")
                .font(.system(size:14,weight:.medium,design:.rounded))
        }
        .padding(.vertical,24).padding(.horizontal,15).frame(maxWidth:.infinity)
        .foregroundStyle(Stitch.midnight)
        .background(LinearGradient(colors:[TravelPrint.ivory,TravelPrint.apricot], startPoint:.top,endPoint:.bottom))
    }
}
