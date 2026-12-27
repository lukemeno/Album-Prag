import CoreLocation
import SwiftUI

/// Angesagte Orte einer Stadt: nach Thema filtern und einzeln als Idee übernehmen.
struct TrendPlacesView: View {
    @Environment(AlbumStore.self) private var store
    let city: TrendCity
    let asOf: TripDay
    @State private var theme: TrendTheme?
    @State private var saveFailed = false

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Stitch.Space.m) {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                CityCover(city: city.name, title: city.name)
                Text(introduction)
                    .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                    .fixedSize(horizontal: false, vertical: true)
            }
            filters
            if theme == nil { TonightSection(city: city) }
            let day = BestMoment.referenceDay(today: city.localClock.today, tripStart: store.data.trip.startDate)
            Text("Sonnenzeiten für den \(TrendSources.germanDate(day)), Ortszeit. Ob ein Ort dann offen ist, bitte vorher prüfen.")
                .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(city.ranked(theme)) { place in
                TrendPlaceRow(city: city, place: place, moment: city.bestMoment(for: place, on: day),
                              status: store.trendStatus(place)) {
                    if !store.adoptTrendPlace(place, in: city) { saveFailed = true }
                }
            }
            TrendSources(city: city, asOf: asOf)
        }
        .alert("Speichern fehlgeschlagen", isPresented: $saveFailed) {
            Button("OK") {}
        } message: { Text("Bitte versuche es noch einmal.") }
    }

    private var introduction: String {
        if let total = city.videoTotal {
            return "Was Reisende gerade zeigen, gezählt in \(TrendCity.number(total)) Reisevideos."
        }
        return "Was Reisende gerade zeigen, gesammelt aus aktuellen Tipps und Listen."
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Stitch.Space.xs) {
                FilterChip(title: "Alle", selected: theme == nil) { theme = nil }
                    .accessibilityIdentifier("trend-theme-all")
                ForEach(city.themes) { item in
                    FilterChip(title: item.title, selected: theme == item) { theme = item }
                        .accessibilityIdentifier("trend-theme-\(item.rawValue)")
                }
            }
            .padding(.horizontal, Stitch.Space.page)
        }
        .padding(.horizontal, -Stitch.Space.page)
    }
}

/// Das Bild der Stadt mit dem Titel der Seite.
private struct CityCover: View {
    @Environment(\.dynamicTypeSize) private var type
    let city: String
    let title: String

    var body: some View {
        Text(title).schrift(.ortGross)
            .ohneWortbruch(title)
            .foregroundStyle(.white)
            .accessibilityAddTraits(.isHeader)
            .padding(Stitch.Space.m)
            .frame(maxWidth: .infinity, minHeight: type.isAccessibilitySize ? 220 : 180, alignment: .bottomLeading)
            .background { ReiseMotiv(destination: city) }
            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
    }
}

private struct TrendPlaceRow: View {
    @Environment(\.dynamicTypeSize) private var type
    let city: TrendCity
    let place: TrendPlace
    let moment: BestMoment?
    let status: TrendPlaceStatus?
    let adopt: () -> Void

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Stitch.Space.s))
        layout {
            TrendSymbol(theme: place.theme)
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(place.name)
                    .schrift(.ort)
                    .foregroundStyle(ReiseStil.tinte)
                    .accessibilityAddTraits(.isHeader)
                Text(city.reason(for: place) ?? "Klassiker")
                    .schrift(.klein.semibold).foregroundStyle(Stitch.action)
                Text(place.note)
                    .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                if let moment { BestMomentLine(moment: moment) }
                TourSearchLink(city: city, place: place)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            control
        }
        .stitchCard()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var control: some View {
        switch status {
        case .idea, .planned:
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold)).foregroundStyle(Stitch.paper)
                .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                .background(Stitch.ink, in: Circle())
                .accessibilityElement()
                .accessibilityLabel(status == .planned ? "\(place.name) ist schon geplant" : "\(place.name) ist in den Ideen")
                .accessibilityIdentifier("trend-added-\(place.id)")
        case .removed, nil:
            Button(action: adopt) {
                Image(systemName: "plus")
                    .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                    .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
                    .overlay(Circle().strokeBorder(Stitch.line, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(place.name) als Idee übernehmen")
            .accessibilityIdentifier("trend-add-\(place.id)")
        }
    }
}

private struct TrendSymbol: View {
    let theme: TrendTheme

    var body: some View {
        Image(systemName: theme.symbol)
            .font(.body.weight(.semibold)).foregroundStyle(Stitch.Stamp.ink)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            .background(Place(title: "", category: theme.category).mat, in: Circle())
            .accessibilityHidden(true)
    }
}

private struct TrendSources: View {
    let city: TrendCity
    let asOf: TripDay

    var body: some View {
        DisclosureGroup("Quellen und Stand") {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text("Stand \(date). Öffnungszeiten und Eintritt bitte vor dem Besuch prüfen.")
                    .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(city.sources) { source in
                    Link(destination: source.url) {
                        Text(source.title)
                            .schrift(.klein.semibold)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
                    }
                    .foregroundStyle(Stitch.action)
                }
            }
            .padding(.top, Stitch.Space.xs)
        }
        .schrift(.neben.semibold)
        .tint(Stitch.ink)
        .stitchCard()
        .accessibilityIdentifier("trend-sources")
    }

    private var date: String { Self.germanDate(asOf) }

    static func germanDate(_ day: TripDay) -> String {
        let parts = day.rawValue.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? "\(parts[2]).\(parts[1]).\(parts[0])" : day.rawValue
    }
}

/// Fertige Reisen einer Stadt. Ein Tippen öffnet die Tage mit allen Stopps.
struct TrendTripsView: View {
    let city: TrendCity
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            Text("Wähle eine Reise. Danach kannst du jeden Ort verschieben oder streichen.")
                .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(city.trips) { trip in
                NavigationLink {
                    TrendTripDetailView(city: city, trip: trip, onClose: onClose)
                } label: { card(trip) }
                    .buttonStyle(KartenDruck())
                    .accessibilityIdentifier("trend-trip-\(trip.id)")
            }
        }
    }

    private func card(_ trip: TrendTrip) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            HStack(spacing: -Stitch.Space.xs) {
                ForEach(Array(themes(of: trip).enumerated()), id: \.offset) { _, theme in
                    TrendSymbol(theme: theme)
                        .overlay(Circle().strokeBorder(Stitch.card, lineWidth: 2))
                }
            }
            VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                Text(trip.title)
                    .schrift(.ort)
                    .foregroundStyle(ReiseStil.tinte)
                Text(trip.subtitle)
                    .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
            }
            ForEach(Array(trip.days.enumerated()), id: \.offset) { index, day in
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tag \(index + 1): \(day.title)")
                        .schrift(.klein.semibold).foregroundStyle(ReiseStil.tinte)
                    Text(city.stops(on: day).map(\.name).joined(separator: ", "))
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
            }
            HStack {
                Text("\(trip.days.count) Tage, \(city.stops(in: trip).count) Orte")
                Spacer()
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .schrift(.klein.semibold).foregroundStyle(Stitch.action)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func themes(of trip: TrendTrip) -> [TrendTheme] {
        let used = Set(city.stops(in: trip).map(\.theme))
        return TrendTheme.allCases.filter(used.contains)
    }
}

struct TrendTripDetailView: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.openURL) private var openURL
    let city: TrendCity
    let trip: TrendTrip
    let onClose: () -> Void
    @State private var start = TrendTripDetailView.nextFriday(after: Date())
    @State private var adoption: TrendTripAdoption?
    @State private var setDates = false
    @State private var failure: String?

    private var needsDates: Bool { store.tripCalendar.days.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.m) {
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    CityCover(city: city.name, title: trip.title)
                    Text(trip.subtitle)
                        .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                }
                .fixedSize(horizontal: false, vertical: true)
                if needsDates && adoption == nil { startPicker }
                ForEach(Array(trip.days.enumerated()), id: \.offset) { index, day in
                    dayCard(day, number: index + 1)
                }
                ActionRow(title: "Unterkunft suchen", subtitle: "Öffnet Booking.com für \(city.name)",
                          symbol: "bed.double", mat: Stitch.Stamp.lilac) {
                    let info = store.data.trip
                    if let url = city.staySearchURL(from: info.startDate, to: info.endDate, adults: info.travelers?.count) { openURL(url) }
                }
                .stitchCard()
                .accessibilityIdentifier("trend-stay")
            }
            .padding(Stitch.Space.page)
        }
        .background(ReiseStil.papier.ignoresSafeArea())
        .foregroundStyle(ReiseStil.tinte)
        .navigationTitle("Fertige Reise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let share = TripShare(city: city, trip: trip) {
                ToolbarItem(placement: .topBarTrailing) { TripShareButton(share: share) }
            }
        }
        .festeAktion { actions }
        .alert("Das hat nicht geklappt", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: { Text(failure ?? "") }
    }

    /// Vorschlag für den ersten Reisetag, damit eine neue Reise nicht heute beginnt.
    static func nextFriday(after date: Date, calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: date, matching: DateComponents(weekday: 6), matchingPolicy: .nextTime) ?? date
    }

    private var startPicker: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            DatePicker("Erster Reisetag", selection: $start, displayedComponents: .date)
                .schrift(.text.semibold)
                .accessibilityIdentifier("trend-start-date")
            Text("Deine Reise hat noch kein Datum. Mit dem ersten Tag legen wir die \(trip.days.count) Tage für dich an.")
                .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                .fixedSize(horizontal: false, vertical: true)
        }
        .stitchCard()
    }

    private func dayCard(_ day: TrendTripDay, number: Int) -> some View {
        let stops = city.stops(on: day)
        return VStack(alignment: .leading, spacing: Stitch.Space.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Tag \(number)").schrift(.klein.semibold).foregroundStyle(Stitch.action)
                Text(day.title).schrift(.abschnitt)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                if index > 0 {
                    Text(Self.way(from: stops[index - 1], to: stop))
                        .schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                        .padding(.leading, Stitch.Size.touch + Stitch.Space.s)
                }
                HStack(alignment: .top, spacing: Stitch.Space.s) {
                    TrendSymbol(theme: stop.theme)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stop.name).schrift(.ort)
                        Text(stop.note).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }

    /// Fußweg nach derselben Regel wie im Tagesplan, lange Strecken als Fahrt.
    static func way(from: TrendPlace, to: TrendPlace) -> String {
        let meters = CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))
        let minutes = DayPlanGenerator.walkingMinutes(meters)
        if minutes <= 1 { return "Gleich nebenan" }
        if minutes <= 35 { return "\(minutes) Min. zu Fuß" }
        let kilometers = (meters / 1_000).formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "de_DE")))
        return "\(kilometers) km, besser mit Bahn oder Bus"
    }

    // MARK: Übernehmen

    @ViewBuilder private var actions: some View {
        if let adoption {
            Text(summary(adoption))
                .schrift(.neben.semibold)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("trend-adopted")
            Button("Rückgängig") { undo(adoption) }
                .buttonStyle(TextActionButton())
                .accessibilityIdentifier("trend-undo")
            Button("Fertig", action: onClose)
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("trend-done")
        } else {
            Button(store.isShared ? "Erst gemeinsam abstimmen" : "Nur als Ideen merken") { adopt(withPlan: false) }
                .buttonStyle(TextActionButton())
                .accessibilityIdentifier("trend-adopt-ideas")
            Button("In den Reiseplan übernehmen") { adopt(withPlan: true) }
                .buttonStyle(StitchButton(primary: true))
                .accessibilityIdentifier("trend-adopt-plan")
        }
    }

    private func adopt(withPlan: Bool) {
        if withPlan && needsDates {
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: start)
            guard let year = parts.year, let month = parts.month, let day = parts.day,
                  let first = TripDay(year: year, month: month, day: day),
                  store.setTrendTripDates(start: first, dayCount: trip.days.count, in: city) else {
                failure = "Die Reisedaten konnten nicht gespeichert werden."
                return
            }
            setDates = true
        }
        guard let result = store.adoptTrendTrip(trip, in: city, withPlan: withPlan) else {
            failure = "Die Reise konnte nicht gespeichert werden. Bitte versuche es noch einmal."
            return
        }
        adoption = result
        AccessibilityNotification.Announcement(summary(result)).post()
    }

    private func undo(_ result: TrendTripAdoption) {
        guard store.undoTrendTrip(result) else {
            failure = "Nicht alles konnte zurückgenommen werden."
            return
        }
        if setDates {
            var info = store.data.trip
            info.startDate = nil
            info.endDate = nil
            if !store.updateTrip(info) { failure = "Die Reisedaten konnten nicht zurückgesetzt werden." }
            setDates = false
        }
        adoption = nil
    }

    private func summary(_ result: TrendTripAdoption) -> String {
        var parts: [String] = []
        if result.planned > 0 { parts.append(result.planned == 1 ? "1 Ort steht im Reiseplan." : "\(result.planned) Orte stehen im Reiseplan.") }
        if result.ideas > 0 { parts.append(result.ideas == 1 ? "1 Ort liegt bei den Ideen." : "\(result.ideas) Orte liegen bei den Ideen.") }
        if parts.isEmpty { return "Alle Orte waren schon in deiner Reise." }
        if result.unchanged > 0 { parts.append(result.unchanged == 1 ? "1 war schon da." : "\(result.unchanged) waren schon da.") }
        return parts.joined(separator: " ")
    }
}
