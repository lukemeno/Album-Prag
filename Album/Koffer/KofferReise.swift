import SwiftUI

/// Der offene Koffer: im Deckel Name und Unterlagen, unten je Tag ein Packwürfel, davor die losen Ideen.
struct KofferReise: View {
    @Environment(AlbumStore.self) private var store
    @Environment(TripLibrary.self) private var library
    @Environment(\.kofferfarbe) private var farbe
    @Environment(\.tripClock) private var clock
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var sheet: NativeSheet?
    /// 0 zu, 1 offen. Gehört der Reise, damit ein Tabwechsel den Koffer nicht neu öffnet.
    @Binding var offen: Double
    let onAssistant: (String?) -> Void
    let onNativeShare: () -> Void
    let onHome: () -> Void
    let openIdeas: (String?) -> Void
    /// Tag und Rahmen des Würfels, aus dem er sich öffnet.
    let openDay: (TripDay, CGRect) -> Void
    @State private var removalRequest: TripLibraryEntry?
    @State private var zuege: [TripDay: Double] = [:]
    @State private var rahmen: [TripDay: CGRect] = [:]
    @State private var klappt = false

    private var calendar: TripCalendar { clock?.calendar ?? store.tripCalendar }
    private var minute: Int { clock?.minute ?? 0 }
    private var heute: TripDay? { calendar.todayInTrip }
    private var deckelhoehe: CGFloat { type.isAccessibilitySize ? 320 : 206 }

    private var naechster: PlanStop? {
        heute.flatMap { day in store.stops(for: day, calendar: calendar).first { !$0.place.visited } }
    }

    var body: some View {
        ScrollViewReader { rolle in
            ScrollView {
                VStack(spacing: 0) {
                    koffer
                        .padding(.horizontal, 18)
                    if offen > 0.5 {
                        VStack(spacing: Stitch.Space.l) {
                            draussen
                            seitenfach
                            if store.isShared { syncLine }
                        }
                        .padding(.top, Stitch.Space.l)
                        .padding(.horizontal, Stitch.Space.page)
                        .transition(.opacity)
                    }
                }
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
                .padding(.bottom, Stitch.Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onAppear {
                oeffnen()
                if let heute, calendar.days.firstIndex(of: heute) ?? 0 > 3 { rolle.scrollTo(heute, anchor: .center) }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { kopf }
        .safeAreaInset(edge: .bottom, spacing: 0) { ersterSchritt }
        .background { Leinen(laub: true).ignoresSafeArea() }
        .tripRemoval(request: $removalRequest)
    }

    // MARK: Kopf

    private var kopf: some View {
        HStack(spacing: Stitch.Space.xs) {
            Button(action: schliessen) {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(HeaderIconButton())
            .accessibilityLabel("Deine Reisen")
            .accessibilityHint("Klappt den Koffer zu")
            .accessibilityIdentifier("trip-back-library")
            Spacer(minLength: 0)
            Button { sheet = .sharing } label: {
                StudioPeople().frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mitreisende und Einladung")
            .accessibilityIdentifier("trip-people")
            menue
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, 4)
        .opacity(0.3 + 0.7 * offen)
    }

    private var menue: some View {
        Menu {
            Button("Reise bearbeiten", systemImage: "pencil") { sheet = .editTrip(focusDates: false) }
                .accessibilityIdentifier("trip-edit")
            if let id = library.activeID {
                Menu("Kofferfarbe", systemImage: "paintpalette") {
                    ForEach(Kofferfarbe.allCases) { wahl in
                        Button { library.setKofferfarbe(wahl, for: id) } label: {
                            if wahl == farbe { Label(wahl.name, systemImage: "checkmark") } else { Text(wahl.name) }
                        }
                    }
                }
                .accessibilityIdentifier("trip-color")
            }
            Button(store.isShared ? "Reise löschen oder verlassen" : "Reise löschen", systemImage: "trash", role: .destructive) {
                removalRequest = library.entries.first { $0.id == library.activeID }
            }
            .accessibilityIdentifier("trip-delete")
#if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["ALBUM_QA_NATIVE_SHARE"] == "1" {
                Button("QA Share", systemImage: "square.and.arrow.up", action: onNativeShare)
                    .accessibilityIdentifier("qa-native-share")
            }
#endif
        } label: { HeaderIconLabel(symbol: "ellipsis") }
            .accessibilityLabel("Mehr")
            .accessibilityIdentifier("trip-more-menu")
    }

    // MARK: Koffer

    private var koffer: some View {
        VStack(spacing: 0) {
            Klappe(offen: offen) { deckel } aussen: { Kofferaussen(farbe: farbe) }
                .frame(height: deckelhoehe)
                .zIndex(2)
                .simultaneousGesture(zuklappen)
            scharnier
            unterteil
                .mask(alignment: .top) { Rectangle().padding(.bottom, -40).frame(maxHeight: offen < 0.35 ? deckelhoehe + 44 : .infinity, alignment: .top) }
        }
        .offset(y: (1 - offen) * -deckelhoehe * 0.55)
    }

    private var scharnier: some View {
        HStack {
            ForEach(0..<2, id: \.self) { index in
                if index == 1 { Spacer() }
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.87, green: 0.79, blue: 0.62), Color(red: 0.6, green: 0.5, blue: 0.33)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 46, height: 12)
            }
        }
        .padding(.horizontal, 64)
        .frame(height: 8)
        .zIndex(3)
        .opacity(offen)
        .accessibilityHidden(true)
    }

    private var deckel: some View {
        let form = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return ZStack {
            Schale(form: form, farbe: farbe)
            Stoff(form: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Stitch.shadow.opacity(0.18), lineWidth: 1.5).blur(radius: 1) }
                .padding(9)
            VStack(spacing: 0) {
                Button { sheet = .editTrip(focusDates: calendar.trip.startDate == nil) } label: {
                    Lederanhaenger(titel: store.tripName, unterzeile: ReiseStil.zeitraum(store.data.trip) ?? "Noch ohne Datum")
                }
                .buttonStyle(.plain)
                .rotationEffect(.degrees(-1.2))
                .accessibilityLabel("\(store.tripName), \(ReiseStil.zeitraum(store.data.trip) ?? "noch ohne Datum")")
                .accessibilityHint("Name und Zeitraum ändern")
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("trip-tag")
                .padding(.top, 20)
                .padding(.horizontal, 26)
                Spacer(minLength: 6)
                fach
            }
            .padding(9)
        }
        .wurf(10)
    }

    /// Fach im Deckel: unterwegs der nächste Halt, sonst die Unterlagen.
    private var fach: some View {
        let karten = calendar.days.first.map { TodayWalletCard.ordered(for: heute ?? $0, trip: store.data.trip, documents: store.data.documents) } ?? []
        return ZStack(alignment: .bottom) {
            if let naechster {
                naechsterZettel(naechster)
                    .padding(.horizontal, 12).padding(.bottom, 14)
            } else if !karten.isEmpty {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(karten.prefix(type.isAccessibilitySize ? 1 : 3).enumerated()), id: \.offset) { index, karte in
                        Fachzettel(titel: karte.kurztitel, art: karte.kurzart)
                            .rotationEffect(.degrees([-1.2, 0.8, -0.6][index % 3]))
                    }
                }
                .padding(.horizontal, 20)
            }
            tasche(leer: naechster == nil && karten.isEmpty)
        }
        .frame(maxWidth: .infinity)
    }

    private func tasche(leer: Bool) -> some View {
        Button { sheet = .documents } label: {
            ZStack {
                Stoff(form: UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22, style: .continuous), farbe: Stitch.selection)
                    .overlay(alignment: .top) {
                        VStack(spacing: 3) {
                            Rectangle().fill(.white.opacity(0.28)).frame(height: 1)
                            Rectangle().fill(.clear).frame(height: 1)
                                .overlay { Linie().stroke(Stitch.ink.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [4, 3.4])) }
                        }
                        .padding(.top, 1)
                    }
                    .shadow(color: Stitch.shadow.opacity(0.22), radius: 3, y: -2)
                Text(leer ? "Hier liegen später eure Unterlagen" : "Unterlagen")
                    .font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                    .padding(.top, 4)
            }
            .frame(height: naechster == nil ? 44 : 34)
            .contentShape(Rectangle().inset(by: -5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Unterlagen")
        .accessibilityHint("Zimmer, Tickets und Bordkarten")
        .accessibilityIdentifier("native-group-documents")
    }

    private func naechsterZettel(_ stop: PlanStop) -> some View {
        Button { if let heute { oeffneTag(heute) } } label: {
            HStack(spacing: 8) {
                GegenstandBild(gegenstand: store.gegenstand(for: stop.place), groesse: 56)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Reisezeit.wann(stop, jetzt: minute))
                        .font(Stitch.Face.footnote.weight(.semibold)).foregroundStyle(Stitch.action)
                    Text(stop.place.title).font(Stitch.Face.place(20, relativeTo: .title3)).lineLimit(type.isAccessibilitySize ? 3 : 1)
                    Text(Reisezeit.zeitUndWeg(stop)).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).lineLimit(2)
                }
                .foregroundStyle(Stitch.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 8).padding(.trailing, 12).padding(.top, 6).padding(.bottom, 26)
            .background { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Stitch.card) }
            .wurf(3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Als Nächstes: \(stop.place.title), \(Reisezeit.wann(stop, jetzt: minute)), \(Reisezeit.zeitUndWeg(stop))")
        .accessibilityHint("Öffnet den heutigen Tag")
        .accessibilityIdentifier("native-next-stop")
    }

    private var unterteil: some View {
        let form = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let sachen = store.gegenstaende
        let eng = calendar.days.count > 7
        return VStack(spacing: eng ? 8 : 10) {
            if calendar.isValidRange {
                ForEach(calendar.days) { day in
                    wuerfel(day, sachen: sachen, eng: eng).id(day)
                }
            } else {
                ohneDatum(sachen)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                Schale(form: form, farbe: farbe)
                Stoff(form: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Stitch.shadow.opacity(0.2), lineWidth: 2).blur(radius: 1.5) }
                    .padding(9)
            }
            .background(alignment: .bottom) {
                StoffBild.griff.resizable().scaledToFit().frame(width: 104)
                    .rotationEffect(.degrees(180)).offset(y: 24)
            }
            .wurf(12)
        }
        .padding(.bottom, 24)
    }

    private func wuerfel(_ day: TripDay, sachen: [String: Gegenstand], eng: Bool) -> some View {
        let orte = store.plan(for: day)
        let istHeute = day == heute
        return Button { oeffneTag(day) } label: {
            Packwuerfel(heute: istHeute, weit: zuege[day] ?? 0) {
                Group {
                    if type.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(calendar.dayTitle(day)).font(Stitch.Face.headline)
                                .foregroundStyle(istHeute ? Stitch.action : Stitch.ink)
                            Text(orte.isEmpty ? "Noch frei" : orte.map(\.title).joined(separator: ", "))
                                .font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 12)
                    } else {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(calendar.weekday(day).prefix(2)).font(Stitch.Face.place(20, relativeTo: .title3))
                                Text(istHeute ? "Heute" : calendar.shortDate(day)).font(Stitch.Face.footnote.weight(istHeute ? .semibold : .regular))
                                    .lineLimit(1).fixedSize()
                            }
                            .foregroundStyle(istHeute ? Stitch.action : Stitch.ink)
                            .frame(minWidth: 48, alignment: .leading)
                            if orte.isEmpty {
                                Text("noch frei").font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Fachinhalt(orte: orte, sachen: sachen, naechster: istHeute ? naechster?.id : nil, hoehe: eng ? 48 : 60)
                            }
                        }
                        .frame(height: eng ? 50 : 64)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(Reissverschlusszug(weit: Binding(get: { zuege[day] ?? 0 }, set: { zuege[day] = $0 }),
                                     breite: rahmen[day]?.width ?? 300, auf: { oeffneTag(day) }))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rahmen[day] = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(istHeute ? "Heute, " : "")\(calendar.dayTitle(day)), \(orte.isEmpty ? "noch frei" : orte.count == 1 ? "1 Ort" : "\(orte.count) Orte")")
        .accessibilityValue(orte.map(\.title).joined(separator: ", "))
        .accessibilityHint("Öffnet den Tag")
        .accessibilityIdentifier("koffer-tag-\(day.rawValue)")
    }

    private func ohneDatum(_ sachen: [String: Gegenstand]) -> some View {
        let orte = store.franked
        return VStack(spacing: Stitch.Space.m) {
            if !orte.isEmpty {
                Packwuerfel {
                    Fachinhalt(orte: orte, sachen: sachen, naechster: nil, hoehe: 60).frame(height: 64).padding(.horizontal, 16).padding(.bottom, 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Schon dabei: " + orte.map(\.title).joined(separator: ", "))
            }
            VStack(spacing: 4) {
                Text("Wann geht es los?").font(Stitch.Face.section).foregroundStyle(Stitch.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Mit einem Zeitraum bekommt jeder Tag seinen Packwürfel.")
                    .font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .fixedSize(horizontal: false, vertical: true)
            Button("Zeitraum festlegen", systemImage: "calendar") { sheet = .editTrip(focusDates: true) }
                .buttonStyle(StitchButton())
                .accessibilityIdentifier("native-set-dates")
        }
        .padding(.horizontal, 12).padding(.vertical, 20)
    }

    // MARK: Vor dem Koffer

    @ViewBuilder private var draussen: some View {
        let offene = store.inbox
        if !offene.isEmpty {
            let sachen = store.gegenstaende
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Button { openIdeas(nil) } label: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Noch draußen").font(Stitch.Face.section)
                        Spacer()
                        Text(offene.count == 1 ? "1 Idee" : "\(offene.count) Ideen").font(Stitch.Face.subheadline).foregroundStyle(Stitch.inkSoft)
                        Image(systemName: "chevron.right").font(.system(size: 13)).foregroundStyle(Stitch.inkSoft)
                    }
                    .foregroundStyle(Stitch.ink)
                    .frame(minHeight: Stitch.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(offene.count == 1 ? "Eine Idee liegt noch draußen" : "\(offene.count) Ideen liegen noch draußen")
                .accessibilityHint("Entscheiden, was mitkommt")
                .accessibilityIdentifier("trip-open-ideas")
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(offene.prefix(12)) { place in
                            Button { openIdeas(place.id) } label: {
                                VStack(spacing: 0) {
                                    GegenstandBild(gegenstand: sachen[place.id] ?? .zettel, groesse: 88)
                                        .rotationEffect(.degrees(place.id.stableTilt * 9))
                                    Text(place.title).font(Stitch.Face.footnote)
                                        .lineLimit(2).multilineTextAlignment(.center)
                                        .foregroundStyle(Stitch.ink)
                                }
                                .frame(width: type.isAccessibilitySize ? 160 : 100, alignment: .top)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(place.title)
                            .accessibilityHint("Entscheiden, ob es mitkommt")
                        }
                    }
                    .padding(.horizontal, Stitch.Space.page)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -Stitch.Space.page)
            }
        }
    }

    private var seitenfach: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 150 : 74), spacing: 6, alignment: .top)], spacing: Stitch.Space.s) {
            fachding("Ausgaben", .boerse, id: "native-group-expenses", hinweis: "Kosten aufteilen") { sheet = .expenses }
            fachding("Gruppe", .umschlag, id: "native-group-sharing", hinweis: "Mitreisende und Einladung") { sheet = .sharing }
            fachding("Fotos", .kamera, id: "native-group-memories", hinweis: "Kamera und Mediathek") { sheet = .memories }
            fachding("Reisehilfe", .kompass, id: "assistant-launch",
                     hinweis: AssistantService.isLocal ? "Antwortet aus deinen Plänen" : "Fragen zur Reise") { onAssistant(nil) }
        }
    }

    private func fachding(_ titel: String, _ ding: Gegenstand, id: String, hinweis: String, _ aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            VStack(spacing: 0) {
                GegenstandBild(gegenstand: ding, groesse: 64)
                Text(titel).font(Stitch.Face.footnote).foregroundStyle(Stitch.ink)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(hinweis)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private var ersterSchritt: some View {
        if store.places.isEmpty {
            Button("Idee hinzufügen", systemImage: "plus") { sheet = .add(Place(title: "", author: store.me)) }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("trip-add-idea")
                .frame(maxWidth: 420)
                .padding(.horizontal, Stitch.Space.page)
                .padding(.vertical, Stitch.Space.xs)
        }
    }

    private var syncLine: some View {
        HStack(spacing: Stitch.Space.xs) {
            Circle().fill(store.syncing ? Stitch.action : Stitch.inkSoft).frame(width: 7, height: 7)
            Text(store.syncStatus).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Synchronisierung: \(store.syncStatus)")
    }

    // MARK: Bewegung

    private func oeffnen() {
        guard offen < 1, !klappt else { return }
        if reduceMotion { withAnimation(Feder.ruhig) { offen = 1 }; return }
        Haptik.bereit()
        withAnimation(Feder.deckel.delay(0.12)) { offen = 1 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(620))
            Haptik.plumps()
        }
    }

    private func schliessen() {
        guard !klappt else { return }
        klappt = true
        Haptik.bereit()
        withAnimation(reduceMotion ? Feder.ruhig : .spring(response: 0.5, dampingFraction: 0.9)) { offen = 0 } completion: {
            Haptik.klick()
            klappt = false
            onHome()
        }
    }

    /// Den Deckel mit dem Finger zuziehen.
    private var zuklappen: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { zug in
                guard !reduceMotion, !klappt, zug.translation.height > 0,
                      zug.translation.height > abs(zug.translation.width) else { return }
                offen = 1 - Double(zug.translation.height / 340).clamped(to: 0...0.9)
            }
            .onEnded { zug in
                guard !klappt, offen < 1 else { return }
                if zug.translation.height > 130 || zug.predictedEndTranslation.height > 360 { schliessen() }
                else { withAnimation(Feder.zurueck) { offen = 1 } }
            }
    }

    private func oeffneTag(_ day: TripDay) {
        guard !klappt else { return }
        let von = rahmen[day] ?? .zero
        if reduceMotion { openDay(day, von); return }
        withAnimation(Feder.zug) { zuege[day] = 1 } completion: {
            Haptik.klick()
            openDay(day, von)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(700))
                withAnimation(Feder.zug) { zuege[day] = 0 }
            }
        }
    }
}

private struct Linie: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}

/// Gegenstände eines Tages nebeneinander. Bei vielen rücken sie zusammen, der Rest steht als Zahl.
struct Fachinhalt: View {
    let orte: [Place]
    let sachen: [String: Gegenstand]
    var naechster: String?
    var hoehe: CGFloat = 60

    var body: some View {
        GeometryReader { geo in
            let platz = max(3, Int(geo.size.width / 38))
            let zeigt = orte.count > platz ? platz - 1 : orte.count
            let rest = orte.count - zeigt
            let breite = geo.size.width - (rest > 0 ? 30 : 0)
            let schritt = min(breite / CGFloat(max(zeigt, 1)), hoehe * 1.06)
            HStack(spacing: 0) {
                ForEach(orte.prefix(zeigt)) { place in
                    GegenstandBild(gegenstand: sachen[place.id] ?? .zettel, groesse: min(hoehe, max(44, schritt * 1.24)))
                        .opacity(place.visited ? 0.45 : 1)
                        .scaleEffect(place.id == naechster ? 1.12 : 1)
                        .frame(width: schritt)
                }
                if rest > 0 {
                    Text("+\(rest)").font(Stitch.Face.footnote.weight(.medium)).foregroundStyle(Stitch.inkSoft).frame(width: 30)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityHidden(true)
    }
}

/// Zeitangaben für einen Halt. „ca.“ steht nur vor geschätzten Zeiten.
enum Reisezeit {
    static func uhr(_ stop: PlanStop) -> String {
        guard let minute = stop.arrivalMinute, Place.dayMinutes.contains(minute) else { return stop.slot.capitalized }
        return (stop.isFixed ? "" : "ca. ") + SunArcScale.label(minute)
    }

    static func wann(_ stop: PlanStop, jetzt: Int) -> String {
        guard let minute = stop.arrivalMinute, Place.dayMinutes.contains(minute) else { return "Als Nächstes" }
        let rest = minute - jetzt
        if rest <= 0 { return "Als Nächstes" }
        if rest < 60 { return "In \(rest) Min." }
        let stunden = rest / 60, minuten = rest % 60
        return minuten == 0 ? "In \(stunden) Std." : "In \(stunden) Std. \(minuten) Min."
    }

    static func zeitUndWeg(_ stop: PlanStop) -> String {
        ([uhr(stop) + (stop.arrivalMinute == nil ? "" : " Uhr")] + [stop.walkingMinutes.map { "\($0) Min. zu Fuß" }, stop.note].compactMap { $0 })
            .joined(separator: " · ")
    }
}

extension TodayWalletCard {
    var kurztitel: String {
        switch self {
        case .flight(let leg): [leg.from, leg.to].filter { !$0.isEmpty }.joined(separator: " → ")
        case .hotel(let name, _): name
        case .pdf(let doc): doc.name
        }
    }
    var kurzart: String {
        switch self {
        case .flight: "Bordkarte"
        case .hotel: "Zimmer"
        case .pdf: "Unterlage"
        }
    }
}

extension TripLibrary {
    /// Ändert nur die Farbe auf diesem Gerät und lässt offene Ansichten neu zeichnen.
    func setKofferfarbe(_ farbe: Kofferfarbe, for trip: UUID) {
        Kofferfarbe.merken(farbe, fuer: trip)
        kofferfarbenStand += 1
    }

    func kofferfarbe(for trip: UUID?) -> Kofferfarbe {
        _ = kofferfarbenStand
        return Kofferfarbe.fuer(trip)
    }
}
