import SwiftUI
import MapKit

let names = ["Fahrkarten","Nachtzug","Riso-Atlas","Papiertheater","Scrapbook","Aquarell","Lichtwechsel","Liniennetz","Reisepass","Sternenkarte"]
let hints = ["Zieh die Fahrkarte von der Lochreihe aus nach rechts. Links bleibt der nummerierte Beleg zurück.", "Zieh die 6 auf der Anzeigetafel nach unten. Die obere Hälfte kippt zuerst.", "Zieh das pinke Band vom ersten zum zweiten Halt.", "Zieh das zweite Eintrittsbillett nach links. Die nächste Station kommt ins Bild.", "Zieh das Foto nach oben auf den Zettel mit der 6. Der blaue Kreis zeigt das Ziel.", "Zieh den blauen Tropfen vom ersten zum zweiten Halt. Die Tuschezeichnung bleibt trocken.", "Zieh die Glaslinse über den Bogen. Von 9 bis 18 Uhr wandert das Licht über das Motiv.", "Zieh den weißen Kern auf der roten Strecke nach rechts. An der Kehre fährt er auf der gelben Spur zurück.", "Fasse die rechte obere Papierecke und zieh sie nach links. Der Ledereinband bleibt fest.", "Dreh den Messingring über die Zahlenskala. Jeder Tag verbindet drei andere Sterne."]
func asset(_ i:Int)->String { String(format:"%02d",i+1) }
extension Color {
    init(rgb:Int) { self.init(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255) }
}
@main struct Gallery: App {
    @State private var trip = Destination.prague
    @State private var choosing = false
    @State private var path = [Int]()
    @State private var originals = false
    @State private var didLaunch = false
    var body: some Scene {
        WindowGroup {
            NavigationStack(path:$path) {
                VStack(spacing: 0) {
                    Picker("Kollektion", selection: $originals) {
                        Text("Edition II").tag(false)
                        Text("Originale").tag(true)
                    }
                    .pickerStyle(.segmented).padding(.horizontal).padding(.vertical, 8)
                    ScrollView {
                    if originals {
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:22) {
                        ForEach(0..<10) { i in
                            NavigationLink(value:i) {
                                VStack(alignment:.leading) {
                                    Group {
                                        switch trip.artwork {
                                        case .prague: Image(asset(i)+"-tile.jpeg").resizable().scaledToFit()
                                        case .coast: Image("Coast.png").resizable().scaledToFit()
                                        case .map: Image(systemName:"map").font(.largeTitle).frame(maxWidth:.infinity).frame(height:100).background(.thinMaterial)
                                        }
                                    }.clipShape(.rect(cornerRadius:13))
                                    Text(asset(i)+"  "+names[i]).font(.subheadline.bold()).minimumScaleFactor(0.65).lineLimit(1)
                                }
                            }.buttonStyle(.plain).accessibilityIdentifier("study-"+asset(i))
                        }
                    }.padding()
                    } else {
                        EditionGrid(trip: trip)
                    }
                    }.id(originals)
                }.navigationTitle(trip.title)
                .toolbar { Button { choosing = true } label: { Label("Reiseziel", systemImage:"globe.europe.africa") }.accessibilityIdentifier("destination") }
                .sheet(isPresented:$choosing) { DestinationPicker(trip:$trip) }
                .navigationDestination(for:Int.self) { i in
                    if let edition = Edition(rawValue: i - names.count) {
                        EditionView(edition: edition, trip: trip)
                    } else {
                        Study(i:i,trip:trip).id(i)
                    }
                }
                .onAppear {
                    guard !didLaunch else { return }
                    didLaunch = true
                    if let n = Int(ProcessInfo.processInfo.environment["STUDY"] ?? ""),
                       (0..<(names.count + Edition.allCases.count)).contains(n) {
                        originals = names.indices.contains(n)
                        path = [n]
                    }
                }
            }
        }
    }
}

struct Study: View {
    let i:Int
    let trip: Destination
    var stops: [String] { trip.sights.map(\.name) }
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.dismiss) var dismiss
    @State var day=1
    @State var stop=0
    @State var done=Set<Int>()
    @State var route=false
    @State var original=false
    @GestureState var lightDrag=CGSize.zero
    @GestureState var printDrag: CGPoint?
    @State var fraction=0.0
    @State var assigned:Int?
    @Namespace var ns
    var dark:Bool { [1,9].contains(i) }
    var bg:Color { Color(rgb:[0xf6efda,0x0b1626,0xfff9f0,0xf6e6cd,0xe7d2ac,0xfffcf4,0xffeed1,0xffffff,0xfaf0d9,0x10182f][i]) }
    var ink:Color {Color(rgb:[0x174742,0xffd697,0x232080,0x473025,0x34281a,0x243546,0x512617,0x161511,0x581e32,0xffe6ae][i])}
    var accent:Color { Color(rgb:[0xb13422,0xffb348,0xe32277,0x146356,0x163c87,0x246ca0,0xb63418,0xe32d15,0x653c77,0xf8cb71][i]) }
    var font:Font.Design { [2,7].contains(i) ? .default : i==1 ? .monospaced : .serif }
    var motion:Animation { reduce ? .easeOut(duration:0.14) : .spring(duration:0.48,bounce:0.2) }
    var places:[Int] { (0..<3).map{(day + trip.sights.count - 1 + $0) % trip.sights.count} }
    func select(_ d:Int) {withAnimation(motion){day=(d+6)%6;stop=0;fraction=0.0}}
    var body: some View {
        VStack(spacing:0){
            HStack {
                Button {dismiss()} label:{Image(systemName:"square.grid.2x2").frame(width:44,height:44)}.accessibilityLabel("Galerie")
                Spacer()
                Text(names[i]).font(.system(.headline,design:font))
                Spacer()
                Button {original=true} label:{Image(systemName:"photo").frame(width:44,height:44)}.accessibilityLabel("Vorlage")
            }.padding(.horizontal,12)
            Group {
                Group {
                    switch i {
                    case 0,3,8: ScrollView { paperScene }
                    case 1,6,9: lightScene
                    default: printScene
                    }
                }
                .frame(maxWidth:.infinity)
                .padding(.bottom,2)
            }.scrollIndicators(.hidden)
        }.buttonStyle(.plain).foregroundStyle(ink).background(bg.ignoresSafeArea()).toolbar(.hidden,for:.navigationBar)
        .preferredColorScheme(dark ? .dark : .light)
        .sensoryFeedback(.selection,trigger:day).sensoryFeedback(.selection,trigger:stop).sensoryFeedback(.impact(weight:.medium),trigger:done)
        .sheet(isPresented:$original){VStack { if trip.artwork == .prague { Image(asset(i)+".jpeg").resizable().scaledToFit() } else { city(230) }; Text(hints[i]).font(.headline).multilineTextAlignment(.center).padding(); Button("Fertig"){original=false}.padding() }.presentationDragIndicator(.visible)}
        .sheet(isPresented:$route){
            GalleryMap(trip: trip, places: places, stop: $stop, bg: bg, ink: ink, accent: accent) {
                if i == 6 { fraction = [0,2.0/9,6.0/9][$0] }
            }
        }
    }
}

struct GalleryMap: View {
    let trip: Destination
    let places: [Int]
    @Binding var stop: Int
    let bg: Color
    let ink: Color
    let accent: Color
    var onSelect: (Int) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let coords = places.map { trip.sights[$0].coordinate }
        let stops = trip.sights.map(\.name)
        Map {
                MapPolyline(coordinates:coords).stroke(accent,lineWidth:4)
                ForEach(0..<3){n in
                    Annotation(stops[places[n]],coordinate:coords[n]){
                        Button { stop = n; onSelect(n) } label:{Text("\(n+1)").bold().padding(10).background(stop==n ? accent:ink,in:Circle()).foregroundStyle(bg)}
                            .accessibilityLabel(stops[places[n]])
                            .accessibilityIdentifier("route-stop-\(n)")
                    }
                }
        }.safeAreaInset(edge:.bottom){Button("Zurück · "+stops[places[stop]]){dismiss()}.buttonStyle(.borderedProminent).padding()}.presentationDragIndicator(.visible)
    }
}
