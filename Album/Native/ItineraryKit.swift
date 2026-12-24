import SwiftUI
import MapKit

enum GuideStyle {
    static let canvas = Stitch.paper
    static let surface = Stitch.card
    static let ink = Stitch.ink
    static let muted = Stitch.inkSoft
    static let accent = TravelPrint.vermilion
    static let tint = Stitch.dynamic(light: (255, 237, 191), dark: (79, 56, 38))
    static let sun = Stitch.sun
    static let night = Stitch.midnight
    static let ocean = Stitch.dynamic(light: (13, 106, 92), dark: (129, 230, 202))
    static let rule = Stitch.line
    static func count(_ n:Int) -> String { "\(n) " + (n == 1 ? "Ort" : "Orte") }
    static func arrival(_ stop: PlanStop) -> String {
        guard let minute = stop.arrivalMinute, minute >= 0 else { return stop.slot.capitalized }
        let rounded = (minute + 2) / 5 * 5
        guard rounded < 24 * 60 else { return "Nach Mitternacht" }
        return String(format: "ca. %02d:%02d Uhr", rounded / 60, rounded % 60)
    }
    static func minutes(_ n:Int) -> String {
        if n < 60 { return "\(max(1,n)) Min." }
        let rest = n % 60
        return "\(n / 60) Std." + (rest == 0 ? "" : " \(rest) Min.")
    }
}

struct GuideDay: Identifiable {
    let date: TripDay
    let stops: [PlanStop]
    var id: TripDay { date }
    var located: [PlanStop] { stops.filter { $0.place.coordinate != nil } }
    func walk(to index:Int) -> Int? {
        guard index > 0, index < stops.count,
              let a = stops[index-1].place.coordinate, let b = stops[index].place.coordinate else { return nil }
        return max(1, DayPlanGenerator.walkingMinutes(DayPlanGenerator.distance(a,b)))
    }
    var walkingMinutes: Int? {
        guard stops.count > 1 else { return nil }
        let times = stops.indices.compactMap { walk(to:$0) }
        return times.count == stops.count-1 ? times.reduce(0,+) : nil
    }
}

struct GuideBackdrop: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let c = scheme == .dark ? [Color(red:0.28,green:0.19,blue:0.13),GuideStyle.canvas]
                                 : [TravelPrint.apricot.opacity(0.72),GuideStyle.canvas]
        GuideStyle.canvas.overlay(alignment:.top) {
            LinearGradient(colors:c, startPoint:.top, endPoint:.bottom).frame(height:235)
        }.ignoresSafeArea()
    }
}

/// Two prints from the trip, or its illustrated cover when no photos are available.
struct GuideHero: View {
    let title: String
    let caption: String
    let places: [Place]
    let map: (() -> Void)?
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        HStack(spacing:4) {
            VStack(alignment:.leading,spacing:6) {
                Text(title)
                    .font(TravelPrint.title(40))
                    .tracking(-1.15).lineLimit(type.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.72)
                    .foregroundStyle(GuideStyle.ink).fixedSize(horizontal:false,vertical:true)
                    .accessibilityAddTraits(.isHeader)
                if !caption.isEmpty {
                    Text(caption).font(.system(.subheadline,weight:.medium))
                        .foregroundStyle(GuideStyle.muted).fixedSize(horizontal:false,vertical:true)
                }
                if let map {
                    Button(action:map) {
                        Label("Karte", systemImage:"map.fill")
                            .font(.system(.subheadline,weight:.bold))
                            .foregroundStyle(GuideStyle.ink)
                            .padding(.horizontal,15).padding(.vertical,9)
                            .background(GuideStyle.surface,in:Capsule())
                            .frame(minHeight:44).contentShape(Rectangle())
                    }.buttonStyle(JournalPress()).accessibilityIdentifier("guide-map")
                }
            }
            .frame(maxWidth:.infinity,alignment:.leading)
            if !type.isAccessibilitySize {
                Group {
                    let photos = places.filter { $0.displayImage != nil }.prefix(2)
                    if let first = photos.first {
                        ZStack {
                            if let second = photos.dropFirst().first {
                                printPhoto(second).rotationEffect(.degrees(-11)).offset(x:-21,y:-6)
                            }
                            printPhoto(first).rotationEffect(.degrees(9)).offset(x:13,y:4)
                        }
                        .id(photos.map(\.id)).transition(.opacity)
                        .animation(reduced ? nil : Stitch.Motion.press, value:photos.map(\.id))
                    } else {
                        JournalCover(seed: store.data.trip.destination?.nilIfEmpty ?? store.tripName)
                            .frame(width: 96, height: 120)
                            .modifier(GuidePrintBorder())
                            .rotationEffect(.degrees(8))
                    }
                }
                .frame(width:138,height:142)
                .accessibilityHidden(true).allowsHitTesting(false)
                .scrollTransition(.interactive,axis:.vertical) { [reduced] content,phase in
                    content.rotationEffect(.degrees(reduced ? 0 : phase.value * 5))
                        .offset(y:reduced ? 0 : -phase.value * 18)
                }
            }
        }
        .padding(.horizontal,20).padding(.vertical,8)
    }

    private func printPhoto(_ p:Place) -> some View {
        AlbumPhoto(asset:p.displayImage,root:store.root,thumbnailWidth:340)
            .frame(width: 96, height: 106)
            .modifier(GuidePrintBorder())
    }
}

private struct GuidePrintBorder: ViewModifier {
    func body(content: Content) -> some View {
        content.clipShape(RoundedRectangle(cornerRadius: 9))
            .padding(4).padding(.bottom, 5)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .shadow(color: GuideStyle.night.opacity(0.19), radius: 8, y: 5)
    }
}

struct GuideDates: View {
    let days: [GuideDay]
    let calendar: TripCalendar
    let includeAll: Bool
    @Binding var selection: TripDay?
    @Namespace private var focus
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @ScaledMetric(relativeTo:.body) private var width: CGFloat = 48

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:6) {
                    if includeAll { tile(nil) }
                    ForEach(days) { day in tile(day) }
                }
                .padding(.horizontal,20).padding(.vertical,10)
            }
            .onChange(of:selection,initial:true) { old, current in
                let id = current?.rawValue ?? "all"
                withAnimation(reduced || old == current ? nil : Stitch.Motion.press) {
                    reader.scrollTo(id,anchor:.center)
                }
            }
        }
        .sensoryFeedback(.selection,trigger:selection)
    }

    private func tile(_ section:GuideDay?) -> some View {
        let date = section?.date
        let active = selection == date
        let today = date == calendar.todayInTrip && date != nil
        let key = date?.rawValue ?? "all"
        return Button {
            withAnimation(reduced ? Stitch.Motion.reducedFade : Stitch.Motion.press) { selection = date }
        } label: {
            VStack(spacing:3) {
                if let date {
                    Text(calendar.weekday(date)).font(.system(.caption,weight:.semibold))
                    Text(String(date.dayOfMonth)).font(.system(.title3,weight:.bold)).monospacedDigit()
                } else {
                    Image(systemName:"square.grid.2x2.fill").font(.body)
                    Text("Alle").font(.system(.caption,weight:.bold))
                }
            }
            .containerRelativeFrame(.horizontal) { available, _ in
                let count = CGFloat(max(1, days.count + (includeAll ? 1 : 0)))
                let fitted = (min(620,available) - 40 - 6 * (count - 1)) / count
                return max(45, width, min(76, fitted))
            }
            .padding(.top,8).padding(.bottom,13)
            .frame(minHeight: max(62, width * 1.3))
            .foregroundStyle(active ? GuideStyle.night : today ? GuideStyle.accent : GuideStyle.ink)
            .background {
                if active && !reduced {
                    RoundedRectangle(cornerRadius:19,style:.continuous)
                        .fill(GuideStyle.sun)
                        .matchedGeometryEffect(id:"date",in:focus)
                } else {
                    RoundedRectangle(cornerRadius:19,style:.continuous)
                        .fill(active ? GuideStyle.sun : GuideStyle.surface.opacity(0.74))
                }
            }
            .overlay(alignment:.bottom) {
                if let section, !section.stops.isEmpty {
                    Capsule().fill(active ? GuideStyle.night : GuideStyle.accent)
                        .frame(width:differentiate ? 9 : 4,height:4).padding(.bottom,6)
                }
            }
            .overlay {
                if today && !active { RoundedRectangle(cornerRadius:19).strokeBorder(GuideStyle.accent.opacity(0.6)) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
        .accessibilityLabel(date.map(calendar.dayTitle) ?? "Alle Tage")
        .accessibilityValue(section.map { (today ? "Heute, " : "") + GuideStyle.count($0.stops.count) } ?? "")
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("guide-day-\(key)").id(key)
    }
}

struct GuidePhoto: View {
    let place:Place
    let root:URL
    var side: CGFloat = 72
    var body: some View {
        ZStack {
            if let image = place.displayImage {
                AlbumPhoto(asset:image,root:root,thumbnailWidth:240)
            } else {
                let ground = place.category == "Idee" ? GuideStyle.sun : place.mat
                LinearGradient(colors:[ground,ground.opacity(0.62)],startPoint:.topLeading,endPoint:.bottomTrailing)
                Circle().fill(.white.opacity(0.35)).frame(width:side*0.68).offset(x:side*0.32,y:-side*0.25)
                Image(systemName:place.symbol).font(.system(size:side*0.33,weight:.semibold))
                    .foregroundStyle(GuideStyle.night)
            }
        }
        .frame(width:side,height:side)
        .clipShape(RoundedRectangle(cornerRadius:side*0.24,style:.continuous))
        .accessibilityHidden(true)
    }
}

struct GuideHeading: View {
    let section:GuideDay
    let calendar:TripCalendar
    var body: some View {
        VStack(alignment:.leading,spacing:4) {
            Text(calendar.dayTitle(section.date))
                .font(Stitch.Face.section).tracking(-0.4)
                .foregroundStyle(GuideStyle.ink).accessibilityAddTraits(.isHeader)
            if !section.stops.isEmpty {
                let walking = section.walkingMinutes.map { "  ·  ca. \(GuideStyle.minutes($0)) zu Fuß" } ?? ""
                Text(GuideStyle.count(section.stops.count) + walking)
                    .font(.system(.subheadline,weight:.medium))
                    .foregroundStyle(GuideStyle.muted)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

/// A single connected line keeps walking estimates between the places they refer to.
struct GuideRoute: View {
    let section:GuideDay
    let open:(Place)->Void
    var visit:((Place)->Void)?
    @Environment(AlbumStore.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    private var next:String? { visit == nil ? nil : section.stops.first { !$0.place.visited }?.id }

    var body: some View {
        let stops = section.stops
        VStack(spacing:0) {
            ForEach(Array(stops.enumerated()),id:\.element.id) { index,stop in
                let last = index == stops.count-1
                HStack(alignment:.top,spacing:10) {
                    marker(index:index,visited:stop.place.visited,active:next == stop.id)
                    VStack(alignment:.leading,spacing:0) {
                        row(index,stop)
                        if !last { leg(section.walk(to:index+1)) }
                    }
                }
                .background(alignment:.leading) {
                    if !last {
                        Rectangle().fill(GuideStyle.accent.opacity(0.20))
                            .frame(width:2).padding(.leading,13).padding(.top,30).padding(.bottom,-12)
                    }
                }
            }
        }
        .padding(.horizontal,14).padding(.vertical,16)
        .background(GuideStyle.surface,in:RoundedRectangle(cornerRadius:26,style:.continuous))
    }

    private func marker(index:Int,visited:Bool,active:Bool) -> some View {
        Group {
            if visited { Image(systemName:"checkmark").font(.system(size:12,weight:.bold)) }
            else { Text("\(index+1)").font(.system(size:14,weight:.bold)).minimumScaleFactor(0.55) }
        }
        .frame(width:28,height:28)
        .foregroundStyle(visited ? GuideStyle.surface : active ? GuideStyle.night : GuideStyle.accent)
        .background(visited ? GuideStyle.ocean : active ? GuideStyle.sun : GuideStyle.tint,in:Circle())
        .padding(.top,2).accessibilityHidden(true)
    }

    @ViewBuilder private func row(_ index:Int,_ stop:PlanStop) -> some View {
        let p = stop.place
        Button { open(p) } label: {
            HStack(alignment:.top,spacing:10) {
                VStack(alignment:.leading,spacing:4) {
                    let prefix = (next == p.id ? "Als Nächstes · " : "") + GuideStyle.arrival(stop)
                    Text(prefix).font(.system(.caption,weight:.bold))
                        .foregroundStyle(GuideStyle.accent)
                    Text(p.title).font(.system(.headline,weight:.bold))
                        .tracking(-0.2).foregroundStyle(GuideStyle.ink)
                        .fixedSize(horizontal:false,vertical:true)
                    let length = GuideStyle.minutes(DayPlanGenerator.visitMinutes(p))
                    Text([p.category == "Idee" ? "" : p.category, "ca. \(length)"].filter{ !$0.isEmpty }.joined(separator:" · "))
                        .font(.footnote).foregroundStyle(GuideStyle.muted)
                        .fixedSize(horizontal:false,vertical:true)
                }
                .frame(maxWidth:.infinity,alignment:.leading)
                if !type.isAccessibilitySize { GuidePhoto(place:p,root:store.root) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(JournalPress())
        .accessibilityLabel("\(index+1). \(p.title), \(GuideStyle.arrival(stop)), \(p.category), ca. \(GuideStyle.minutes(DayPlanGenerator.visitMinutes(p)))" + (p.visited ? ", besucht" : ""))
        .accessibilityHint(visit == nil ? "Details und Tag ändern" : "Ortsdetails öffnen")
        .accessibilityIdentifier("guide-stop-\(p.id)")
        if let note = stop.note {
            Label(note,systemImage:"clock.badge.exclamationmark")
                .font(.footnote.weight(.medium)).foregroundStyle(Stitch.warning)
                .fixedSize(horizontal:false,vertical:true).padding(.top,8)
        }
        if let visit {
            ViewThatFits(in:.horizontal) {
                HStack(spacing:18) { visitButtons(p,visit:visit) }.fixedSize()
                VStack(alignment:.leading,spacing:0) { visitButtons(p,visit:visit) }
            }
        }
    }

    @ViewBuilder private func visitButtons(_ p:Place,visit:@escaping (Place)->Void) -> some View {
        if p.coordinate != nil {
            Button { openWalkingRoute(to:p) } label: { action("Route","arrow.triangle.turn.up.right.diamond") }
                .accessibilityIdentifier("native-stop-route")
        }
        if p.franked && !p.visited {
            Button { visit(p) } label: { action("Besucht","checkmark.circle") }
                .accessibilityIdentifier("native-stop-visited")
        }
        if p.visited {
            Label("Besucht",systemImage:"checkmark.circle.fill")
                .font(.footnote.bold()).foregroundStyle(GuideStyle.ocean)
        }
    }

    private func action(_ title:String,_ symbol:String) -> some View {
        Label(title,systemImage:symbol)
            .foregroundStyle(GuideStyle.accent).font(.system(.footnote,weight:.bold))
            .frame(minHeight:44).contentShape(Rectangle())
    }

    private func leg(_ minutes:Int?) -> some View {
        HStack(spacing:7) {
            if let minutes {
                Label("ca. \(GuideStyle.minutes(minutes)) zu Fuß",systemImage:"figure.walk")
                    .font(.system(.caption,weight:.medium)).foregroundStyle(GuideStyle.muted)
            }
            Rectangle().fill(GuideStyle.rule).frame(height:1)
        }
        .padding(.top,visit == nil ? 12 : 0).padding(.bottom,15)
        .accessibilityElement(children:.combine)
    }
}

struct GuideAction: View {
    let title:String
    let icon:String
    let action:()->Void
    @Environment(\.isEnabled) private var enabled
    var body:some View {
        Button(action:action) {
            Label(title,systemImage:icon)
                .font(.system(.headline,weight:.bold))
                .frame(maxWidth:.infinity,minHeight:52)
                .foregroundStyle(.white)
                .padding(.horizontal,16)
                .background(GuideStyle.night,in:Capsule())
                .contentShape(Capsule())
                .opacity(enabled ? 1:0.5)
        }.buttonStyle(JournalPress())
    }
}

struct GuideBlank: View {
    let symbol:String
    let title:String
    let detail:String
    var body:some View {
        HStack(alignment:.top,spacing:14) {
            Image(systemName:symbol).font(.title3.weight(.semibold))
                .frame(width:46,height:46).foregroundStyle(GuideStyle.accent).background(GuideStyle.tint,in:Circle())
            VStack(alignment:.leading,spacing:5) {
                Text(title).font(.system(.headline,weight:.bold)).foregroundStyle(GuideStyle.ink)
                Text(detail).font(.subheadline).foregroundStyle(GuideStyle.muted).fixedSize(horizontal:false,vertical:true)
            }
            .frame(maxWidth:.infinity,alignment:.leading)
        }.padding(18).background(GuideStyle.surface,in:RoundedRectangle(cornerRadius:24))
    }
}

/// Straight segments show the order only. Actual directions still open in Maps.
struct GuideMapView: View {
    let sections:[GuideDay]
    let calendar:TripCalendar
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var date:TripDay?
    @State private var selection:String?
    @State private var camera:MapCameraPosition = .automatic

    init(days:[GuideDay], calendar:TripCalendar, initial:TripDay?, selected:String? = nil) {
        let sections = days.filter { !$0.located.isEmpty }
        self.sections = sections
        self.calendar = calendar
        _date = State(initialValue:sections.first(where: { $0.date == initial })?.date ?? sections.first?.date)
        _selection = State(initialValue:selected)
    }

    private var current:GuideDay? { sections.first { $0.date == date } }
    private var places:[PlanStop] { current?.located ?? [] }
    private var index:Int { places.firstIndex { $0.id == selection } ?? 0 }

    var body:some View {
        NavigationStack {
            VStack(spacing:0) {
                if sections.count > 1 {
                    GuideDates(days:sections,calendar:calendar,includeAll:false,selection:$date)
                        .fixedSize(horizontal:false, vertical:true)
                }
                Map(position:$camera,interactionModes:[.pan,.zoom]) {
                    ForEach(Array((current?.stops ?? []).enumerated()),id:\.element.id) { n,stop in
                        if let point = stop.place.coordinate {
                            if n > 0, let previous = current?.stops[n-1].place.coordinate {
                                MapPolyline(coordinates:[previous,point])
                                    .stroke(GuideStyle.night,style:StrokeStyle(lineWidth:3,lineCap:.round,dash:[4,6]))
                            }
                            Annotation(stop.place.title,coordinate:point) {
                                Button { focus(stop) } label: {
                                    Text("\(n+1)").font(.system(.headline,weight:.heavy))
                                        .frame(width:34,height:34)
                                        .foregroundStyle(currentID == stop.id ? GuideStyle.night : Color.white)
                                        .background(currentID == stop.id ? GuideStyle.sun : GuideStyle.night,in:Circle())
                                        .overlay(Circle().strokeBorder(.white,lineWidth:2))
                                        .shadow(color:.black.opacity(0.19),radius:3,y:2)
                                        .frame(width:44,height:44)
                                }
                                .accessibilityLabel("\(n+1). \(stop.place.title)")
                                .accessibilityAddTraits(currentID == stop.id ? .isSelected : [])
                            }.annotationTitles(.hidden)
                        }
                    }
                }
                .mapStyle(.standard(elevation:.flat,emphasis:.muted,pointsOfInterest:.excludingAll))
                .mapControls { MapCompass() }
                .onChange(of:date,initial:true) { old,new in
                    if old != new { selection = nil }
                    camera = .automatic
                    if places.count == 1, let point = places.first?.place.coordinate {
                        camera = .region(.init(center:point,latitudinalMeters:1200,longitudinalMeters:1200))
                    }
                }
                if !places.isEmpty {
                    let stop = places[index]
                    HStack(spacing:12) {
                        GuidePhoto(place:stop.place,root:store.root,side:56)
                        VStack(alignment:.leading,spacing:4) {
                            Text(GuideStyle.arrival(stop)).font(.caption.bold()).foregroundStyle(GuideStyle.accent)
                            Text(stop.place.title).font(.system(.headline,weight:.bold))
                                .foregroundStyle(GuideStyle.ink).fixedSize(horizontal:false,vertical:true)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                        if places.count > 1 {
                            HStack(spacing:0) {
                                step(-1)
                                step(1)
                            }
                        }
                    }
                    .padding(.horizontal,16).padding(.top,16)
                    if places.count > 1 {
                        Text("Die Linie zeigt die Reihenfolge der Stopps.")
                            .font(.caption).foregroundStyle(GuideStyle.muted).padding(.vertical,10)
                    }
                }
            }
            .background(GuideStyle.canvas)
            .navigationTitle(date.map(calendar.dayTitle) ?? "Route")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.confirmationAction) {
                Button("Fertig") { dismiss() }.accessibilityIdentifier("guide-map-close")
            } }
        }.tint(GuideStyle.accent)
    }

    private var currentID:String? { selection ?? places.first?.id }

    private func step(_ delta:Int) -> some View {
        let target = index + delta
        return Button {
            if places.indices.contains(target) { focus(places[target]) }
        } label: {
            Image(systemName:delta == 1 ? "chevron.right" : "chevron.left").font(.headline)
                .frame(width:44,height:44).contentShape(Rectangle())
        }
        .disabled(!places.indices.contains(target))
        .accessibilityLabel(delta == 1 ? "Nächster Ort" : "Vorheriger Ort")
    }

    private func focus(_ stop:PlanStop) {
        guard stop.place.coordinate != nil else { return }
        withAnimation(reduced ? nil : Stitch.Motion.panel) {
            selection = stop.id
            camera = .automatic
        }
    }
}
