import CoreLocation
import MapKit
import SwiftUI

/// Unterwegs: nächster Halt, Gehzeit, Apple Karten, Treffpunkt und lokale Hinweise.
/// Eine neue Reihenfolge landet erst nach „Reihenfolge übernehmen“ im Album.
struct AdventureView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.albumWeather) private var weather

    @State private var selectedDayID: String?
    @State private var meetingID: String?
    @State private var userCoordinate: CLLocationCoordinate2D?
    @State private var locating = false
    @State private var locationUnavailable = false
    @State private var dismissed: Set<String> = []
    @State private var savedNote: String?
    @State private var savedCount = 0
    @State private var nearby: [AdventureNearbyPlace] = []
    @State private var nearbyCaption: String?
    @State private var nearbyMessage: String?
    @State private var searchingNearby = false
    @State private var nearbyToken = 0
    @State private var showDocuments = false
    @State private var selectedDocument: TravelDocument?

    private var calendar: TripCalendar { store.tripCalendar }

    private var currentDay: TripDay? {
        if let selectedDayID, let day = TripDay(rawValue: selectedDayID), calendar.contains(day) { return day }
        return AdventurePlanner.focusDay(calendar: calendar)
    }

    private var isLive: Bool { currentDay == calendar.today }

    private var conditions: AdventureConditions? {
        guard let weather else { return nil }
        return AdventureConditions(
            isRaining: weather.isRaining,
            temperature: weather.temperature,
            symbol: weather.symbol,
            summary: weather.summary,
            rainExpected: weather.rainExpected
        )
    }

    private var evaluation: AdventureEvaluation? {
        guard let currentDay else { return nil }
        return AdventurePlanner.evaluate(
            places: store.franked,
            day: currentDay,
            calendar: calendar,
            anchor: anchor,
            flights: store.data.trip.flights ?? [],
            origin: isLive ? userCoordinate : nil,
            nowMinutes: AdventurePlanner.minutes(on: Date(), timeZone: timeZone),
            conditions: isLive ? conditions : nil,
            lodgingName: lodgingName,
            live: isLive
        )
    }

    private var timeZone: TimeZone {
        TimeZone(identifier: calendar.snapshot.timeZoneIdentifier) ?? .autoupdatingCurrent
    }

    private var lodgingName: String {
        let named = store.data.trip.hotelDetails?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !named.isEmpty { return named }
        return store.data.trip.hotel.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var anchor: AdventureAnchor? {
        guard let currentDay else { return nil }
        let lodging = store.franked.first { AdventurePlanner.isLodging($0) && $0.plannedDate == currentDay && $0.coordinate != nil }
            ?? store.franked.first { AdventurePlanner.isLodging($0) && $0.coordinate != nil }
        guard let lodging, let latitude = lodging.lat, let longitude = lodging.lng else { return nil }
        return AdventureAnchor(latitude: latitude, longitude: longitude, title: lodging.title)
    }

    private var suggestion: AdventureSuggestion? {
        evaluation?.suggestions.first { !dismissed.contains($0.id) }
    }

    private var meeting: AdventureMeetingChoice? {
        let choices = evaluation?.meetingChoices ?? []
        if let meetingID, let choice = choices.first(where: { $0.id == meetingID }) { return choice }
        return choices.first
    }

    private var searchCenter: (latitude: Double, longitude: Double)? {
        if let userCoordinate { return (userCoordinate.latitude, userCoordinate.longitude) }
        if let place = evaluation?.next?.place, let latitude = place.lat, let longitude = place.lng { return (latitude, longitude) }
        if let lodging = evaluation?.lodging, let latitude = lodging.latitude, let longitude = lodging.longitude { return (latitude, longitude) }
        return nil
    }

    private var localDocuments: [TravelDocument] {
        store.data.documents.filter { document in
            guard TravelDocument.isSafeFilename(document.filename) else { return false }
            return FileManager.default.fileExists(atPath: store.root.appendingPathComponent(document.filename).path)
        }
    }

    private var todayTickets: [FlightLeg] {
        guard let currentDay else { return [] }
        return AdventurePlanner.tickets(on: currentDay, flights: store.data.trip.flights ?? [])
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Stitch.Space.xl) {
                    status
                    if let phaseNote { Text(phaseNote).font(Stitch.Face.body).foregroundStyle(Stitch.inkSoft).fixedSize(horizontal: false, vertical: true) }
                    if let savedNote { Text(savedNote).font(Stitch.Face.subheadline.weight(.semibold)).foregroundStyle(Stitch.ink).accessibilityIdentifier("adventure-saved") }
                    nextSection
                    if let suggestion { suggestionCard(suggestion) }
                    laterSection
                    nearbySection
                    papersSection
                }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.bottom, Stitch.Space.xxl)
            }
            .accessibilityIdentifier("adventure-screen")
            .scrollIndicators(.hidden)
            .background(GuideBackdrop())
            .navigationTitle("Unterwegs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen", systemImage: "xmark") { dismiss() }
                        .accessibilityIdentifier("adventure-dismiss")
                }
            }
            .sheet(isPresented: $showDocuments) { TripDocumentsView() }
            .sheet(item: $selectedDocument) { DocumentDetail(document: $0) }
        }
        .presentationDragIndicator(.visible)
        .onChange(of: currentDay) { _, _ in
            meetingID = nil
            nearby = []
            nearbyCaption = nil
            nearbyMessage = nil
            dismissed = []
            savedNote = nil
        }
        .sensoryFeedback(.success, trigger: savedCount)
    }

    private var phaseNote: String? {
        guard let day = currentDay else { return "Sobald die Reise ein Datum hat, steht hier der nächste Halt." }
        switch calendar.phase {
        case .before:
            guard let start = calendar.trip.startDate else { return nil }
            return "Die Reise beginnt am \(calendar.dayMonth(start)). Der Plan für \(calendar.dayTitle(day)) steht schon bereit."
        case .after:
            return "Die Reise ist vorbei. Tickets und PDFs bleiben auf diesem iPhone."
        case .during:
            return day == calendar.today ? nil : "Du siehst \(calendar.dayTitle(day)). Wetter und Schließzeiten gelten nur für heute."
        case nil:
            return nil
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            if let weather {
                weatherChip(weather)
                ForecastCredit(weather:weather)
            }
            if isLive {
                Button {
                    locating = true
                    Task {
                        userCoordinate = await AssistantLocationProvider().request()
                        locationUnavailable = userCoordinate == nil
                        locating = false
                    }
                } label: {
                    Label(locating ? "Standort wird ermittelt" : userCoordinate == nil ? "Gehzeit ab meinem Standort" : "Standort aktualisieren",
                          systemImage: "location")
                }.disabled(locating)
                if locationUnavailable {
                    Text("Standort nicht verfügbar. Du kannst den Plan trotzdem verwenden.").font(.footnote)
                }
            }
            AdventureLiveButton(meeting:meeting?.title, walking:evaluation?.next?.walkingDetail, day:currentDay)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func weatherChip(_ weather: AlbumWeather) -> some View {
        let summary = weatherFootnote(weather)
        return HStack(spacing: Stitch.Space.s) {
            Image(systemName: weatherSymbol(weather))
                .font(.body.weight(.semibold))
                .foregroundStyle(Stitch.ink)
                .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                .background(Stitch.selection, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Int(weather.temperature.rounded()))°")
                    .font(Stitch.Face.headline)
                    .foregroundStyle(Stitch.ink)
                    .monospacedDigit()
                if !summary.isEmpty {
                    Text(summary).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(summary.isEmpty ? "Wetter \(Int(weather.temperature.rounded())) Grad" : "Wetter \(Int(weather.temperature.rounded())) Grad, \(summary)")
    }

    private func weatherSymbol(_ weather: AlbumWeather) -> String {
        if !weather.symbol.isEmpty { return weather.symbol }
        if weather.isRaining || weather.rainExpected { return "cloud.rain.fill" }
        return "cloud.sun.fill"
    }

    private func weatherFootnote(_ weather: AlbumWeather) -> String {
        let summary = weather.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        if !summary.isEmpty { return summary }
        if weather.isRaining { return "Regen" }
        if weather.rainExpected { return "Regen angekündigt" }
        return ""
    }

    private var nextSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle(title: "Als Nächstes") { dayMenu }
            if let progress = evaluation?.progress {
                Text(progress).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            }
            if let stop = evaluation?.next {
                nextCard(stop)
            } else if currentDay == nil || evaluation?.finished == true {
                EmptyView()
            } else {
                Text("Für diesen Tag ist noch kein Halt eingeplant.")
                    .font(Stitch.Face.body)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var dayMenu: some View {
        if calendar.days.count > 1, let currentDay {
            Menu {
                ForEach(calendar.days) { day in
                    Button {
                        selectedDayID = day.rawValue
                    } label: {
                        if day == currentDay { Label(calendar.dayTitle(day), systemImage: "checkmark") }
                        else { Text(calendar.dayTitle(day)) }
                    }
                }
            } label: {
                Text(calendar.shortDate(currentDay))
                    .font(Stitch.Face.subheadline.weight(.semibold))
                    .foregroundStyle(Stitch.ink)
                    .frame(minHeight: Stitch.Size.touch)
            }
            .accessibilityLabel("Tag wählen, \(calendar.dayTitle(currentDay))")
        }
    }

    private func nextCard(_ stop: AdventureStop) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            HStack(alignment: .top, spacing: Stitch.Space.s) {
                GuidePhoto(place: stop.place, root: store.root, side: 80)
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text(stop.place.title).font(.system(.title3, weight: .bold)).foregroundStyle(GuideStyle.ink).fixedSize(horizontal: false, vertical: true)
                    Text(stop.place.category).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
                    if let walking = stop.walkingDetail {
                        Text(walking)
                            .font(Stitch.Face.caption)
                            .foregroundStyle(Stitch.inkSoft)
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("adventure-walking-time")
                    }
                    if let note = stop.note {
                        Text(note).font(Stitch.Face.caption).foregroundStyle(Stitch.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if stop.place.coordinate != nil {
                GuideAction(title: "Route in Apple Karten", icon: "map") { openWalking(stop.place) }
                    .accessibilityLabel("Route nach \(stop.place.title) in Apple Karten")
                    .accessibilityIdentifier("adventure-maps")
            }
            if let meeting { meetingControls(meeting, primary: stop.place.coordinate == nil) }
            if stop.place.franked && !stop.place.visited {
                Button("Als besucht markieren", systemImage: "checkmark") { markVisited(stop.place) }
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("adventure-visited")
            }
        }
        .padding(16)
        .background(GuideStyle.surface, in: RoundedRectangle(cornerRadius: 24))
        .accessibilityIdentifier("adventure-next-stop")
    }

    private func meetingControls(_ meeting: AdventureMeetingChoice, primary: Bool) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            if evaluation?.meetingChoices.count ?? 0 > 1 {
                Menu {
                    ForEach(evaluation?.meetingChoices ?? []) { choice in
                        Button(choice.title) { meetingID = choice.id }
                    }
                } label: {
                    Text("Treffpunkt: \(meeting.title)")
                        .font(Stitch.Face.subheadline.weight(.semibold))
                        .foregroundStyle(Stitch.ink)
                        .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                }
                .accessibilityLabel("Treffpunkt \(meeting.title)")
                .accessibilityHint("Wählt, welcher Ort geteilt wird")
            }
            shareLink(meeting)
                .buttonStyle(StitchButton(primary: primary))
                .accessibilityIdentifier("adventure-share-meeting")
        }
    }

    @ViewBuilder private func shareLink(_ meeting: AdventureMeetingChoice) -> some View {
        let url = meetingURL(meeting)
        let message = AdventurePlanner.meetingMessage(title: meeting.title, address: meeting.address, url: url)
        if let url {
            ShareLink(item: url, subject: Text("Treffpunkt \(meeting.title)"), message: Text(message)) {
                Label("Treffpunkt teilen", systemImage: "square.and.arrow.up")
            }
        } else {
            ShareLink(item: message, subject: Text("Treffpunkt \(meeting.title)")) {
                Label("Treffpunkt teilen", systemImage: "square.and.arrow.up")
            }
        }
    }

    private func meetingURL(_ meeting: AdventureMeetingChoice) -> URL? {
        guard let latitude = meeting.latitude, let longitude = meeting.longitude else { return nil }
        return AdventurePlanner.mapsURL(latitude: latitude, longitude: longitude, name: meeting.title)
    }

    private func suggestionCard(_ suggestion: AdventureSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(suggestion.title, systemImage: suggestion.id.hasPrefix("rain") ? "cloud.rain.fill" : "clock.badge.exclamationmark")
                .font(.system(.title3, weight: .bold)).foregroundStyle(GuideStyle.accent).accessibilityAddTraits(.isHeader)
            Text(suggestion.detail).foregroundStyle(GuideStyle.ink).fixedSize(horizontal: false, vertical: true)
            if let shift = suggestion.shift {
                let pending = shift.orderedIDs.compactMap { id in
                    store.places.first { $0.id == id && !$0.visited && $0.category != "Unterkunft" }
                }
                if let first = pending.first {
                    HStack(spacing: 12) {
                        GuidePhoto(place: first, root: store.root, side: 56)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Neuer nächster Halt").font(.caption.bold()).foregroundStyle(GuideStyle.accent)
                            Text(first.title).font(.system(.headline, weight: .bold))
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                Text(shift.confirmation).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                Text(AdventurePlanner.shiftWarning).font(.footnote).foregroundStyle(GuideStyle.muted).fixedSize(horizontal: false, vertical: true)
                GuideAction(title: "Reihenfolge übernehmen", icon: "arrow.up.arrow.down") { confirm(suggestion) }
                    .accessibilityHint("Speichert die neue Reihenfolge")
                    .accessibilityIdentifier("adventure-confirm-shift")
                Button("Nicht jetzt") { dismissed.insert(suggestion.id) }
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("adventure-decline-shift")
            } else {
                Button("Verstanden") { dismissed.insert(suggestion.id) }
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("adventure-dismiss-hint")
            }
        }
        .foregroundStyle(GuideStyle.ink)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GuideStyle.tint, in: RoundedRectangle(cornerRadius: 24))
        .accessibilityIdentifier("adventure-suggestion")
    }

    @ViewBuilder private var laterSection: some View {
        if let evaluation, !evaluation.later.isEmpty || evaluation.lodging != nil {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                SectionTitle("Danach")
                ForEach(evaluation.later) { stop in
                    laterRow(stop)
                }
                if let lodging = evaluation.lodging {
                    lodgingRow(lodging)
                }
            }
        }
    }

    private func laterRow(_ stop: AdventureStop) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(stop.place.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink).fixedSize(horizontal: false, vertical: true)
            Text(stop.place.category).font(Stitch.Face.footnote).foregroundStyle(Stitch.inkSoft)
            if let walking = stop.walkingDetail {
                Text(walking).font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft).monospacedDigit().fixedSize(horizontal: false, vertical: true)
            }
            if let note = stop.note {
                Text(note).font(Stitch.Face.caption).foregroundStyle(Stitch.ink).fixedSize(horizontal: false, vertical: true)
            }
            if stop.place.coordinate != nil {
                Button("Route", systemImage: "figure.walk") { openWalking(stop.place) }
                    .buttonStyle(TextActionButton())
                    .accessibilityLabel("Route nach \(stop.place.title)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
        .accessibilityElement(children: .contain)
    }

    private func lodgingRow(_ lodging: AdventureMeetingChoice) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text("Unterkunft").font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft)
            Text(lodging.title).font(Stitch.Face.headline).foregroundStyle(Stitch.ink).fixedSize(horizontal: false, vertical: true)
            if lodging.latitude != nil {
                Button("Route", systemImage: "figure.walk") {
                    guard let latitude = lodging.latitude, let longitude = lodging.longitude else { return }
                    AdventureMaps.openWalking(latitude: latitude, longitude: longitude, name: lodging.title)
                }
                .buttonStyle(TextActionButton())
                .accessibilityLabel("Route zur Unterkunft \(lodging.title)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle("In der Nähe")
            Text("Auf Abruf. Nichts davon kommt ins Album.")
                .font(Stitch.Face.footnote)
                .foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button { Task { await loadNearby() } } label: {
                Label(searchingNearby ? "Suche …" : "Vorschläge laden", systemImage: "mappin.and.ellipse")
            }
            .buttonStyle(StitchButton(primary: false))
            .disabled(searchingNearby || searchCenter == nil)
            .accessibilityIdentifier("adventure-nearby")
            if searchCenter == nil {
                Text("Dafür brauche ich einen Halt mit Ort oder deinen Standort.")
                    .font(Stitch.Face.footnote)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let nearbyCaption {
                Text(nearbyCaption).font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft)
            }
            if let nearbyMessage {
                Text(nearbyMessage).font(Stitch.Face.body).foregroundStyle(Stitch.inkSoft).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(nearby) { place in
                Button {
                    AdventureMaps.openWalking(latitude: place.latitude, longitude: place.longitude, name: place.name)
                } label: {
                    HStack(spacing: Stitch.Space.s) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name).font(Stitch.Face.headline).foregroundStyle(Stitch.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Text(place.walkingDetail).font(Stitch.Face.caption).foregroundStyle(Stitch.inkSoft).monospacedDigit()
                        }
                        Spacer(minLength: Stitch.Space.s)
                        Image(systemName: "arrow.triangle.turn.up.right.circle").font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                    }
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(place.name), \(place.walkingDetail), in Apple Karten öffnen")
            }
        }
    }

    private var papersSection: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            SectionTitle("Unterlagen")
            Text("Tickets und PDFs liegen auf diesem iPhone, auch ohne Netz.")
                .font(Stitch.Face.footnote)
                .foregroundStyle(Stitch.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(todayTickets) { leg in
                FlightTicket(leg: leg, legs: store.data.trip.flights ?? []) { showDocuments = true }
            }
            ForEach(localDocuments) { document in
                Button { selectedDocument = document } label: {
                    HStack(spacing: Stitch.Space.s) {
                        Image(systemName: "doc.text").foregroundStyle(Stitch.ink)
                            .frame(width: 36, height: 36)
                            .background(Stitch.paper, in: Circle())
                        Text(document.name).font(Stitch.Face.body).foregroundStyle(Stitch.ink).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Stitch.inkSoft)
                    }
                    .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                }
                .buttonStyle(.plain)
                .stitchCard()
                .accessibilityLabel("\(document.name), auf diesem iPhone")
                .accessibilityHint("Öffnet das PDF")
            }
            if todayTickets.isEmpty && localDocuments.isEmpty {
                Text("Noch keine Tickets oder PDFs für diesen Tag.")
                    .font(Stitch.Face.body)
                    .foregroundStyle(Stitch.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Alle Unterlagen", systemImage: "folder") { showDocuments = true }
                .buttonStyle(StitchButton(primary: false))
                .accessibilityIdentifier("adventure-documents")
        }
    }

    private func confirm(_ suggestion: AdventureSuggestion) {
        guard let day = currentDay, let shift = suggestion.shift, let current = evaluation?.orderedIDs else { return }
        guard let ids = AdventurePlanner.applying(shift, to: current) else {
            savedNote = "Der Plan hat sich gerade geändert. Schau noch einmal."
            return
        }
        store.reorder(date: day, ids: ids)
        savedNote = "Reihenfolge gespeichert."
        savedCount += 1
        dismissed.insert(suggestion.id)
        AccessibilityNotification.Announcement("Reihenfolge gespeichert.").post()
    }

    private func markVisited(_ place: Place) {
        guard var current = store.places.first(where: { $0.id == place.id }), !current.visited else { return }
        current.visited = true
        store.upsert(current)
    }

    private func openWalking(_ place: Place) {
        guard let latitude = place.lat, let longitude = place.lng else { return }
        AdventureMaps.openWalking(latitude: latitude, longitude: longitude, name: place.title)
    }

    private func loadNearby() async {
        guard let center = searchCenter else { return }
        nearbyToken += 1
        let token = nearbyToken
        searchingNearby = true
        nearbyMessage = nil
        let query = AdventurePlanner.nearbyQuery(conditions: isLive ? conditions : nil, nowMinutes: AdventurePlanner.minutes(on: Date(), timeZone: timeZone))
        let result = await AdventureNearbySearch.search(
            query: query,
            latitude: center.latitude,
            longitude: center.longitude,
            excluding: evaluation?.plannedTitles ?? [],
            source: userCoordinate == nil ? "in der Nähe" : "von hier"
        )
        guard token == nearbyToken else { return }
        searchingNearby = false
        switch result {
        case .success(let places):
            nearby = places
            nearbyCaption = "Gesucht: \(query)"
            nearbyMessage = places.isEmpty ? "Apple Karten hat dazu nichts in der Nähe gefunden." : nil
        case .failure:
            nearby = []
            nearbyCaption = nil
            nearbyMessage = "Die Suche braucht gerade Netz. Der Plan und die Unterlagen bleiben auf diesem iPhone."
        }
    }
}

// MARK: - Rechnung

struct AdventureConditions: Equatable {
    var isRaining: Bool
    var temperature: Double
    var symbol: String
    var summary: String
    var rainExpected: Bool

    var wet: Bool { isRaining || rainExpected }
}

struct AdventureAnchor: Equatable {
    var latitude: Double
    var longitude: Double
    var title: String
    var label: String { "ab \(title)" }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

struct AdventureStop: Equatable, Identifiable {
    var place: Place
    var arrivalMinute: Int
    var walkingDetail: String?
    var note: String?
    var id: String { place.id }
}

struct AdventureMeetingChoice: Equatable, Identifiable {
    var id: String
    var title: String
    var address: String
    var latitude: Double?
    var longitude: Double?
}

struct AdventurePlanShift: Equatable {
    var confirmation: String
    var orderedIDs: [String]
}

struct AdventureSuggestion: Equatable, Identifiable {
    var id: String
    var title: String
    var detail: String
    var shift: AdventurePlanShift?
}

struct AdventureEvaluation: Equatable {
    var day: TripDay
    var stops: [AdventureStop]
    var next: AdventureStop?
    var later: [AdventureStop]
    var lodging: AdventureMeetingChoice?
    var meetingChoices: [AdventureMeetingChoice]
    var suggestions: [AdventureSuggestion]
    var orderedIDs: [String]
    var plannedTitles: [String]
    var progress: String?
    var finished: Bool
}

enum AdventurePlanner {
    static let shiftWarning = "Der Plan ändert sich erst, wenn du die Reihenfolge übernimmst."

    static func focusDay(calendar: TripCalendar) -> TripDay? {
        if let today = calendar.todayInTrip { return today }
        switch calendar.phase {
        case .before: return calendar.days.first
        case .after: return calendar.days.last
        case .during, nil: return calendar.days.first
        }
    }

    static func minutes(on date: Date, timeZone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    static func mapsURL(latitude: Double, longitude: Double, name: String) -> URL? {
        guard latitude.isFinite, longitude.isFinite, (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "ll", value: String(format: "%.5f,%.5f", latitude, longitude)),
            URLQueryItem(name: "q", value: name)
        ]
        return components?.url
    }

    static func meetingMessage(title: String, address: String, url: URL?) -> String {
        var lines = ["Treffpunkt: \(title)"]
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { lines.append(trimmed) }
        if let url { lines.append(url.absoluteString) }
        return lines.joined(separator: "\n")
    }

    static func tickets(on day: TripDay, flights: [FlightLeg]) -> [FlightLeg] {
        flights.filter { DayPlanGenerator.flightDay($0) == day }.sorted { $0.departure < $1.departure }
    }

    static func nearbyQuery(conditions: AdventureConditions?, nowMinutes: Int) -> String {
        if conditions?.wet == true { return "Museum" }
        let lunch = (11 * 60 + 30)..<(14 * 60 + 30)
        let dinner = (18 * 60)..<(21 * 60)
        if lunch.contains(nowMinutes) || dinner.contains(nowMinutes) { return "Restaurant" }
        return "Sehenswürdigkeit"
    }

    static func walkingSentence(minutes: Int, source: String) -> String {
        let duration = minutes <= 0 ? "unter 1 Min." : "ca. \(minutes) Min."
        if source.isEmpty { return "\(duration) zu Fuß · Schätzung" }
        return "\(duration) zu Fuß · \(source) · Schätzung"
    }

    /// Gleiche Orte, andere Reihenfolge. Stimmt die Menge nicht mehr, wird nichts geschrieben.
    static func applying(_ shift: AdventurePlanShift, to currentIDs: [String]) -> [String]? {
        guard shift.orderedIDs.count == currentIDs.count, Set(shift.orderedIDs) == Set(currentIDs), shift.orderedIDs != currentIDs else { return nil }
        return shift.orderedIDs
    }

    static func isLodging(_ place: Place) -> Bool {
        place.category.localizedCaseInsensitiveCompare("Unterkunft") == .orderedSame
    }

    static func isOutdoor(_ place: Place) -> Bool {
        if isLodging(place) { return false }
        if place.category == "Aussicht" { return true }
        let lower = "\(place.title) \(place.note)".lowercased(with: Locale(identifier: "de_DE"))
        let folded = lower.folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
        let needles = ["park", "brücke", "brucke", "bridge", "garten", "garden", "insel", "island", "ufer", "hügel", "hugel", "hill", "aussicht", "promenade", "wall"]
        return needles.contains { folded.contains($0) || lower.contains($0) }
    }

    static func evaluate(
        places: [Place],
        day: TripDay,
        calendar: TripCalendar,
        anchor: AdventureAnchor?,
        flights: [FlightLeg],
        origin: CLLocationCoordinate2D?,
        nowMinutes: Int,
        conditions: AdventureConditions?,
        lodgingName: String,
        live: Bool
    ) -> AdventureEvaluation {
        let dayPlaces = places
            .filter { $0.franked && !$0.deleted && $0.plannedDate == day }
            .sorted { ($0.dayOrder ?? Int.max, $0.title) < ($1.dayOrder ?? Int.max, $1.title) }
        let lodgingPlace = dayPlaces.first { isLodging($0) }
        let pending = dayPlaces.filter { !isLodging($0) && !$0.visited }
        let window = DayPlanGenerator.windows(flights: flights, calendar: calendar)[day] ?? DayPlanGenerator.Window(start: 10 * 60, end: 22 * 60)
        let stops = route(pending, start: live ? nowMinutes : window.start, origin: live ? origin : nil, anchor: anchor, day: day, calendar: calendar)
        let lodging = lodgingPlace.map { choice($0, address: $0.address.isEmpty ? "Unterkunft" : $0.address) }
        let namedLodging = lodgingName.trimmingCharacters(in: .whitespacesAndNewlines)
        var choices: [AdventureMeetingChoice] = []
        if let next = pending.first { choices.append(choice(next, address: next.address)) }
        choices.append(contentsOf: pending.dropFirst().map { choice($0, address: $0.address) })
        if let lodging { choices.append(lodging) }
        else if !namedLodging.isEmpty { choices.append(AdventureMeetingChoice(id: "trip-hotel", title: namedLodging, address: "", latitude: nil, longitude: nil)) }
        let suggestion = live ? makeSuggestion(pending: pending, stops: stops, fullIDs: dayPlaces.map(\.id), day: day, calendar: calendar, anchor: anchor, origin: origin, start: nowMinutes, window: window, flights: flights, conditions: conditions) : nil
        return AdventureEvaluation(
            day: day,
            stops: stops,
            next: stops.first,
            later: Array(stops.dropFirst()),
            lodging: lodging,
            meetingChoices: choices,
            suggestions: suggestion.map { [$0] } ?? [],
            orderedIDs: dayPlaces.map(\.id),
            plannedTitles: dayPlaces.map(\.title),
            progress: progress(in: dayPlaces),
            finished: finished(in: dayPlaces)
        )
    }

    private static func choice(_ place: Place, address: String) -> AdventureMeetingChoice {
        AdventureMeetingChoice(id: place.id, title: place.title, address: address, latitude: place.lat, longitude: place.lng)
    }

    private static func progress(in dayPlaces: [Place]) -> String? {
        let activities = dayPlaces.filter { !isLodging($0) }
        let done = activities.filter(\.visited).count
        guard !activities.isEmpty, done > 0 else { return nil }
        if done == activities.count { return "Alles erledigt." }
        let noun = activities.count == 1 ? "Halt" : "Halten"
        return "\(done) von \(activities.count) \(noun) abgehakt"
    }

    private static func finished(in dayPlaces: [Place]) -> Bool {
        let activities = dayPlaces.filter { !isLodging($0) }
        return !activities.isEmpty && activities.allSatisfy(\.visited)
    }

    private static func route(
        _ pending: [Place],
        start: Int,
        origin: CLLocationCoordinate2D?,
        anchor: AdventureAnchor?,
        day: TripDay,
        calendar: TripCalendar
    ) -> [AdventureStop] {
        var clock = start
        var position = origin ?? anchor?.coordinate
        var stops: [AdventureStop] = []
        for (index, place) in pending.enumerated() {
            var minutes: Int?
            var source = ""
            if let coordinate = place.coordinate, let position {
                let walk = DayPlanGenerator.walkingMinutes(DayPlanGenerator.distance(position, coordinate))
                minutes = walk
                clock += walk
                if index == 0, origin != nil { source = "von hier" }
                else if index == 0, let anchor { source = anchor.label }
                else if index > 0, pending[index - 1].coordinate != nil { source = "ab \(pending[index - 1].title)" }
                else if let anchor { source = anchor.label }
            }
            let arrival = clock
            if let coordinate = place.coordinate { position = coordinate }
            stops.append(AdventureStop(
                place: place,
                arrivalMinute: arrival,
                walkingDetail: minutes.map { walkingSentence(minutes: $0, source: source) },
                note: hoursNote(place: place, day: day, calendar: calendar, minute: arrival)
            ))
            clock += DayPlanGenerator.visitMinutes(place)
        }
        return stops
    }

    private static func hoursNote(place: Place, day: TripDay, calendar: TripCalendar, minute: Int) -> String? {
        guard let hours = place.openingHours.flatMap(OpeningHours.init),
              let weekday = DayPlanGenerator.weekday(day, calendar: calendar) else { return nil }
        if !hours.isOpen(weekday: weekday) { return "an diesem Tag geschlossen" }
        if !hours.isOpen(weekday: weekday, at: minute) { return "offen \(hours.summary(weekday: weekday))" }
        if let until = hours.ranges(weekday: weekday).filter({ $0.contains(minute) }).map(\.upperBound).min(), until - minute <= 90 {
            return "bis \(OpeningHours.clock(until))"
        }
        return nil
    }

    private enum HoursFit: Equatable {
        case unknown, closed, open(until: Int), misses(until: Int)
    }

    private static func hoursFit(_ place: Place, arrival: Int, weekday: Int?) -> HoursFit {
        guard let weekday, let hours = place.openingHours.flatMap(OpeningHours.init) else { return .unknown }
        guard hours.isOpen(weekday: weekday) else { return .closed }
        let ranges = hours.ranges(weekday: weekday)
        if let until = ranges.filter({ $0.contains(arrival) }).map(\.upperBound).min() {
            return arrival + 20 <= until ? .open(until: until) : .misses(until: until)
        }
        if let next = ranges.map(\.lowerBound).filter({ $0 > arrival }).min(),
           let range = ranges.first(where: { $0.lowerBound == next }) {
            if next - arrival <= 90, arrival + 20 <= range.upperBound { return .open(until: range.upperBound) }
            return .misses(until: range.upperBound)
        }
        if let until = ranges.map(\.upperBound).max() { return .misses(until: until) }
        return .closed
    }

    private static func makeSuggestion(
        pending: [Place],
        stops: [AdventureStop],
        fullIDs: [String],
        day: TripDay,
        calendar: TripCalendar,
        anchor: AdventureAnchor?,
        origin: CLLocationCoordinate2D?,
        start: Int,
        window: DayPlanGenerator.Window,
        flights: [FlightLeg],
        conditions: AdventureConditions?
    ) -> AdventureSuggestion? {
        guard let next = pending.first else { return nil }
        let weekday = DayPlanGenerator.weekday(day, calendar: calendar)
        let routeOrigin = origin ?? anchor?.coordinate
        func frontArrival(_ place: Place) -> Int {
            guard let routeOrigin, let coordinate = place.coordinate else { return start }
            return start + DayPlanGenerator.walkingMinutes(DayPlanGenerator.distance(routeOrigin, coordinate))
        }
        func fitsInFront(_ place: Place) -> Bool {
            switch hoursFit(place, arrival: frontArrival(place), weekday: weekday) {
            case .unknown, .open: return true
            case .closed, .misses: return false
            }
        }
        let arrival = stops.first?.arrivalMinute ?? start
        switch hoursFit(next, arrival: arrival, weekday: weekday) {
        case .closed:
            if pending.dropFirst().contains(where: fitsInFront),
               let ordered = move(next.id, toFront: false, pending: pending, fullIDs: fullIDs) {
                return AdventureSuggestion(
                    id: "closed-\(next.id)",
                    title: "Heute geschlossen",
                    detail: "\(next.title) hat heute zu. Nach hinten schieben, damit du nicht zuerst hingehst.",
                    shift: shift(ordered, pending: pending)
                )
            }
            return AdventureSuggestion(id: "closed-\(next.id)", title: "Heute geschlossen", detail: "\(next.title) hat heute zu. Ein anderer Halt ist nicht geplant.", shift: nil)
        case .misses(let until):
            if let alternative = pending.dropFirst().first(where: fitsInFront),
               let ordered = move(alternative.id, toFront: true, pending: pending, fullIDs: fullIDs) {
                return AdventureSuggestion(
                    id: "late-\(next.id)",
                    title: "Zu spät",
                    detail: "\(next.title) schließt um \(OpeningHours.clock(until)). \(alternative.title) schaffst du noch vorher.",
                    shift: shift(ordered, pending: pending)
                )
            }
            return AdventureSuggestion(
                id: "late-\(next.id)",
                title: "Zu spät",
                detail: "\(next.title) schließt um \(OpeningHours.clock(until)). So wie der Tag jetzt läuft, kommst du nicht mehr rechtzeitig an.",
                shift: nil
            )
        case .unknown, .open:
            break
        }
        let urgent = pending.dropFirst().filter { place in
            switch hoursFit(place, arrival: stops.first { $0.id == place.id }?.arrivalMinute ?? start, weekday: weekday) {
            case .misses: return fitsInFront(place)
            case .unknown, .closed, .open: return false
            }
        }.min { lhs, rhs in
            let left = closeMinute(lhs, weekday: weekday) ?? Int.max
            let right = closeMinute(rhs, weekday: weekday) ?? Int.max
            return left < right
        }
        if let urgent, let until = closeMinute(urgent, weekday: weekday),
           let ordered = move(urgent.id, toFront: true, pending: pending, fullIDs: fullIDs) {
            return AdventureSuggestion(
                id: "soon-\(urgent.id)",
                title: "Schließt bald",
                detail: "\(urgent.title) schließt um \(OpeningHours.clock(until)). In der jetzigen Reihenfolge kommst du nicht mehr an.",
                shift: shift(ordered, pending: pending)
            )
        }
        let finish = arrival + DayPlanGenerator.visitMinutes(next)
        if finish > window.end {
            let inbound = window.end < 22 * 60 && flights.contains { $0.direction == .inbound && DayPlanGenerator.flightDay($0) == day }
            if let alternative = pending.dropFirst().first(where: { place in
                fitsInFront(place) && frontArrival(place) + DayPlanGenerator.visitMinutes(place) <= window.end
            }), let ordered = move(alternative.id, toFront: true, pending: pending, fullIDs: fullIDs) {
                let lead = inbound ? "Wegen des Rückflugs endet der Tag um \(OpeningHours.clock(window.end))." : "Um \(OpeningHours.clock(window.end)) ist der Tag voll."
                return AdventureSuggestion(
                    id: "window-\(next.id)",
                    title: "Zeit wird knapp",
                    detail: "\(lead) \(alternative.title) passt noch davor, \(next.title) nicht mehr zuerst.",
                    shift: shift(ordered, pending: pending)
                )
            }
            let lead = inbound ? "Wegen des Rückflugs endet der Tag um \(OpeningHours.clock(window.end))." : "Um \(OpeningHours.clock(window.end)) ist der Tag voll."
            return AdventureSuggestion(id: "window-\(next.id)", title: "Zeit wird knapp", detail: "\(lead) \(next.title) passt zeitlich nicht mehr.", shift: nil)
        }
        guard conditions?.wet == true, isOutdoor(next) else { return nil }
        let summary = conditions?.summary.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let reason: String
        if !summary.isEmpty { reason = summary }
        else if conditions?.isRaining == false { reason = "Regen ist angekündigt." }
        else { reason = "Es regnet." }
        if let indoor = pending.dropFirst().first(where: { !isOutdoor($0) && fitsInFront($0) }),
           let ordered = move(indoor.id, toFront: true, pending: pending, fullIDs: fullIDs) {
            return AdventureSuggestion(
                id: "rain-\(indoor.id)",
                title: "Regen",
                detail: "\(reason) \(next.title) ist draußen, \(indoor.title) liegt im Plan und ist drinnen.",
                shift: shift(ordered, pending: pending)
            )
        }
        return AdventureSuggestion(id: "rain-info", title: "Regen", detail: "\(reason) \(next.title) ist draußen. Im heutigen Plan ist kein offener Innen-Ort zum Vortauschen.", shift: nil)
    }

    private static func closeMinute(_ place: Place, weekday: Int?) -> Int? {
        guard let weekday, let hours = place.openingHours.flatMap(OpeningHours.init), hours.isOpen(weekday: weekday) else { return nil }
        return hours.ranges(weekday: weekday).map(\.upperBound).max()
    }

    private static func move(_ id: String, toFront: Bool, pending: [Place], fullIDs: [String]) -> [String]? {
        var ids = pending.map(\.id)
        guard let index = ids.firstIndex(of: id) else { return nil }
        if toFront {
            guard index > 0 else { return nil }
            ids.insert(ids.remove(at: index), at: 0)
        } else {
            guard ids.count > 1 else { return nil }
            ids.append(ids.remove(at: index))
        }
        return splice(pendingIDs: pending.map(\.id), replacement: ids, full: fullIDs)
    }

    private static func shift(_ orderedIDs: [String], pending: [Place]) -> AdventurePlanShift {
        let titles = orderedIDs.compactMap { id in pending.first { $0.id == id }?.title }
        return AdventurePlanShift(confirmation: "Neue Reihenfolge: \(titles.joined(separator: ", ")).", orderedIDs: orderedIDs)
    }

    private static func splice(pendingIDs: [String], replacement: [String], full: [String]) -> [String]? {
        guard pendingIDs.count == replacement.count, Set(pendingIDs) == Set(replacement) else { return nil }
        let positions = full.indices.filter { pendingIDs.contains(full[$0]) }
        guard positions.count == replacement.count else { return nil }
        var result = full
        for (index, position) in positions.enumerated() { result[position] = replacement[index] }
        return result == full ? nil : result
    }
}

struct AdventureNearbyPlace: Equatable, Identifiable {
    var id: String
    var name: String
    var walkingMinutes: Int
    var walkingDetail: String
    var latitude: Double
    var longitude: Double
}

struct AdventureMapHit: Equatable {
    var name: String
    var latitude: Double
    var longitude: Double
}

enum AdventureNearbySearch {
    static func places(from hits: [AdventureMapHit], centerLatitude: Double, centerLongitude: Double, excluding titles: [String], source: String = "von hier") -> [AdventureNearbyPlace] {
        let excluded = Set(titles.map(folded))
        let center = CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude)
        var seen = Set<String>()
        let ranked = hits.compactMap { hit -> AdventureNearbyPlace? in
            let name = hit.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !excluded.contains(folded(name)), hit.latitude.isFinite, hit.longitude.isFinite else { return nil }
            var id = "\(folded(name))-\(hit.latitude)-\(hit.longitude)"
            var suffix = 2
            while seen.contains(id) { id = "\(folded(name))-\(hit.latitude)-\(hit.longitude)-\(suffix)"; suffix += 1 }
            seen.insert(id)
            let meters = DayPlanGenerator.distance(center, CLLocationCoordinate2D(latitude: hit.latitude, longitude: hit.longitude))
            let minutes = DayPlanGenerator.walkingMinutes(meters)
            return AdventureNearbyPlace(
                id: id,
                name: name,
                walkingMinutes: minutes,
                walkingDetail: AdventurePlanner.walkingSentence(minutes: minutes, source: source),
                latitude: hit.latitude,
                longitude: hit.longitude
            )
        }.sorted { $0.walkingMinutes == $1.walkingMinutes ? $0.name < $1.name : $0.walkingMinutes < $1.walkingMinutes }
        return Array(ranked.prefix(5))
    }

    @MainActor
    static func search(query: String, latitude: Double, longitude: Double, excluding titles: [String], source: String) async -> Result<[AdventureNearbyPlace], AdventureNearbyFailure> {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .pointOfInterest
        request.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), latitudinalMeters: 1_200, longitudinalMeters: 1_200)
        do {
            let response = try await MKLocalSearch(request: request).start()
            let hits = response.mapItems.compactMap { item -> AdventureMapHit? in
                let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !name.isEmpty else { return nil }
                let coordinate = AdventureMaps.coordinate(of: item)
                return AdventureMapHit(name: name, latitude: coordinate.latitude, longitude: coordinate.longitude)
            }
            return .success(places(from: hits, centerLatitude: latitude, centerLongitude: longitude, excluding: titles, source: source))
        } catch {
            return .failure(.unavailable)
        }
    }

    private static func folded(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
    }
}

enum AdventureNearbyFailure: Error { case unavailable }

enum AdventureMaps {
    static func openWalking(latitude: Double, longitude: Double, name: String) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
        item.name = name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }

    static func coordinate(of item: MKMapItem) -> CLLocationCoordinate2D {
        if #available(iOS 26.0, *) { return item.location.coordinate }
        return item.placemark.coordinate
    }
}
