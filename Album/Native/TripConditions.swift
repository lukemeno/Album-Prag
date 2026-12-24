import SwiftUI
import ActivityKit
import WeatherKit
import CoreLocation

struct AlbumWeather {
    let isRaining: Bool
    let temperature: Double
    let symbol: String
    let summary: String
    let rainExpected: Bool
    let timeZone: TimeZone?
    let attribution: WeatherAttribution?
    let city: String

    let receivedAt = Date()
    #if ALBUM_PERSONAL_WEATHER
    static let preference = "album.personalForecast"
    static let notice = "Wetter für alle Reisen aktivieren. Apple ermittelt das Reiseziel. Open-Meteo erhält gerundete Zielkoordinaten und, falls Apple den Ort nicht findet, den Zielnamen. Dein Standort bleibt privat."
    #else
    static let preference = "album.destinationForecast"
    static let notice = "Für alle Reisen das eingetragene Ziel an Apple übermitteln und die nächsten sechs Stunden prüfen. Dein Standort wird nicht benötigt."
    #endif

    static func fetch(city: String) async throws -> AlbumWeather {
        #if ALBUM_PERSONAL_WEATHER
        return try await PersonalForecast.fetch(city:city)
        #else
        let places = try await CLGeocoder().geocodeAddressString(city)
        guard let place = places.first, let location = place.location else { throw URLError(.badURL) }
        let forecast = try await WeatherService.shared.weather(for:location)
        let mark = try await WeatherService.shared.attribution
        let current = forecast.currentWeather
        let soon = forecast.hourlyForecast.filter { (0...6*3600).contains($0.date.timeIntervalSinceNow) }
        return AlbumWeather(isRaining:current.precipitationIntensity.value > 0,
                            temperature:current.temperature.converted(to:.celsius).value,
                            symbol:current.symbolName, summary:current.condition.description,
                            rainExpected:soon.contains { $0.precipitationChance >= 0.55 },
                            timeZone:place.timeZone, attribution:mark, city:city)
        #endif
    }
}

extension EnvironmentValues {
    @Entry var albumWeather: AlbumWeather? = nil
    @Entry var albumWeatherFailed = false
    @Entry var albumWeatherConsent: Binding<Bool> = .constant(false)
}

struct DestinationForecast: ViewModifier {
    let destination: String
    @AppStorage(AlbumWeather.preference) private var enabled = false
    @Environment(\.scenePhase) private var phase
    @State private var forecast: AlbumWeather?
    @State private var failed = false

    func body(content: Content) -> some View {
        let query = enabled ? destination.trimmingCharacters(in:.whitespacesAndNewlines) : ""
        content
            .environment(\.albumWeatherConsent, $enabled)
            .environment(\.albumWeather, forecast?.city == query ? forecast : nil)
            .environment(\.albumWeatherFailed, failed)
            .task(id:phase == .active ? query : "") {
                failed = false
                if forecast?.city != query { forecast = nil }
                guard phase == .active, !query.isEmpty else { return }
                while !Task.isCancelled {
                    if let forecast, forecast.city == query {
                        let remaining = 1800 + forecast.receivedAt.timeIntervalSinceNow
                        if remaining > 0 && remaining <= 1800 {
                            try? await Task.sleep(for:.seconds(remaining))
                            continue
                        }
                    }
                    do {
                        let value = try await AlbumWeather.fetch(city:query)
                        try Task.checkCancellation()
                        forecast = value
                        failed = false
                    } catch {
                        guard !Task.isCancelled else { return }
                        failed = true
                        forecast = nil
                    }
                    try? await Task.sleep(for:.seconds(1800))
                }
            }
    }
}

struct WeatherControl: View {
    @Environment(\.albumWeatherConsent) private var consent
    @Environment(\.albumWeather) private var forecast
    @Environment(\.albumWeatherFailed) private var failed
    @Environment(AlbumStore.self) private var store

    var body: some View {
        let enabled = consent.wrappedValue
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("Wetter am Reiseziel").font(.headline)
                Spacer()
                if enabled {
                    Button("Ausschalten") { consent.wrappedValue = false }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight:44)
                        .accessibilityLabel("Wetter ausschalten")
                        .accessibilityIdentifier("destination-weather-off")
                }
            }
            if let weather = forecast, enabled {
                HStack {
                    Label("\(Int(weather.temperature.rounded())) °C · \(weather.summary)", systemImage:weather.symbol)
                    Spacer()
                    ForecastCredit(weather:weather)
                }
                if weather.rainExpected { Text("Regen in den nächsten sechs Stunden möglich.") }
            } else if enabled {
                if store.data.trip.destination?.nilIfEmpty == nil { Text("Trage ein Reiseziel unter „Reise bearbeiten“ ein.") }
                else if failed { Text("Die Vorhersage ist gerade nicht verfügbar.") }
                else { ProgressView("Vorhersage wird geladen") }
            } else {
                Text(AlbumWeather.notice)
                Button { consent.wrappedValue = true } label: {
                    Label("Wetter einschalten",systemImage:"cloud.sun")
                }
                .buttonStyle(StitchButton(primary:false))
                .accessibilityIdentifier("destination-weather-on")
            }
        }.font(.footnote).stitchCard()
    }
}

struct ForecastCredit: View {
    let weather: AlbumWeather
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let mark = weather.attribution {
            Link(destination:mark.legalPageURL) {
                AsyncImage(url:scheme == .dark ? mark.combinedMarkLightURL : mark.combinedMarkDarkURL) { image in
                    image.resizable().scaledToFit().frame(width:88,height:22)
                } placeholder: { Text(mark.serviceName) }
            }
        } else {
            HStack(spacing:4) {
                Link("Open-Meteo",destination:URL(string:"https://open-meteo.com/")!)
                Link("CC BY 4.0",destination:URL(string:"https://creativecommons.org/licenses/by/4.0/")!)
            }.font(.caption)
        }
    }
}

enum TripLive {
    @MainActor static func content(_ store: AlbumStore, meeting: String? = nil, walking: String? = nil,
                                   previous: TripActivity.ContentState? = nil) -> ActivityContent<TripActivity.ContentState> {
        let date = AdventurePlanner.focusDay(calendar: store.tripCalendar)
        let next = date.flatMap { day in
            store.stops(for:day).first { !$0.place.visited && !AdventurePlanner.isLodging($0.place) }
        }
        let count = store.data.documents.count
        let title = String((next?.place.title ?? (count > 0 ? "Reiseunterlagen" : "Deine Reise")).prefix(70))
        let detail = [next?.slot, count > 0 ? "Tickets öffnen" : "Unterwegs öffnen"].compactMap { $0 }.joined(separator:" · ")
        var state = TripActivity.ContentState(headline:title,detail:detail,tickets:count>0,stopID:next?.id)
        if let next {
            let last = previous?.stopID == next.id ? previous : nil
            let target = meeting ?? last?.meeting
            if let target, target != next.place.title { state.meeting = String(target.prefix(64)) }
            state.walking = walking?.components(separatedBy:" · ").first ?? last?.walking
        }
        return ActivityContent(state:state,staleDate:Date().addingTimeInterval(3600))
    }

    @MainActor static func update(_ store:AlbumStore) async {
        for item in Activity<TripActivity>.activities where item.attributes.albumID == store.data.albumID {
            await item.update(content(store, previous:item.content.state))
        }
    }

    @MainActor static func end(except id:String? = nil) async {
        for item in Activity<TripActivity>.activities where item.attributes.albumID != id {
            await item.end(nil, dismissalPolicy:.immediate)
        }
    }
}

struct AdventureLiveButton: View {
    let meeting: String?
    let walking: String?
    let day: TripDay?
    @Environment(AlbumStore.self) private var store
    @State private var active = false
    @State private var consent = false
    @State private var message: String?

    var body: some View {
        VStack(alignment:.leading) {
            Button {
                if active { Task { await TripLive.end(); active = false } }
                else { consent = true }
            } label: {
                Label(active ? "Live-Aktivität beenden" : "Auf dem Sperrbildschirm", systemImage:"lock.rectangle.stack")
            }
            .disabled(!active && day != AdventurePlanner.focusDay(calendar:store.tripCalendar))
            .accessibilityIdentifier("adventure-live")
            if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
        }
        .onAppear { active = Activity<TripActivity>.activities.contains { $0.attributes.albumID == store.data.albumID } }
        .task(id:[meeting, walking, day?.rawValue]) {
            guard day == AdventurePlanner.focusDay(calendar:store.tripCalendar) else { return }
            for item in Activity<TripActivity>.activities where item.attributes.albumID == store.data.albumID {
                await item.update(TripLive.content(store,meeting:meeting,walking:walking))
            }
        }
        .confirmationDialog("Reisename, nächster Stopp, Gehzeit und Treffpunkt sind auch bei gesperrtem iPhone sichtbar. Tickets öffnen erst in der App.",isPresented:$consent,titleVisibility:.visible) {
            Button("Einblenden") {
                guard ActivityAuthorizationInfo().areActivitiesEnabled else {
                    message = "Live-Aktivitäten sind auf diesem Gerät nicht verfügbar oder deaktiviert."
                    return
                }
                do {
                    let attributes = TripActivity(albumID:store.data.albumID,title:String(store.tripName.prefix(54)))
                    _ = try Activity<TripActivity>.request(attributes:attributes,content:TripLive.content(store,meeting:meeting,walking:walking),pushType:nil)
                    active = true
                    message = nil
                } catch { message = "Live-Aktivität konnte nicht gestartet werden." }
            }
        }
    }
}

struct TripLiveBridge: ViewModifier {
    @Environment(TripLibrary.self) private var library
    @Environment(\.scenePhase) private var phase

    private struct Refresh: Equatable {
        let album: String?
        let state: TripActivity.ContentState?
        let phase: ScenePhase
    }

    func body(content: Content) -> some View {
        let store = library.activeStore
        let key = Refresh(album: store?.data.albumID, state: store.map { TripLive.content($0).state }, phase: phase)
        content.task(id:key) {
            guard phase != .background else { return }
            await TripLive.end(except: key.album)
            if let store, !Task.isCancelled { await TripLive.update(store) }
        }
    }
}

enum RainPlan {
    static func alternative(places: [Place], day: TripDay, me: String) -> Place? {
        let indoors = ["museum","galerie","aquarium","kino","theater","café","cafe","markthalle","ausstellung","bibliothek","restaurant","therme"]
        let eligible = places.filter { place in
            guard !place.deleted, !place.visited, !place.deferred, !place.passedBy.contains(me),
                  place.plannedDate == nil || place.plannedDate == day else { return false }
            let name = (place.title + " " + place.category).lowercased()
            return indoors.contains { name.contains($0) }
        }
        return eligible.sorted { a,b in
            if a.plannedDate != b.plannedDate { return a.plannedDate == day }
            if a.approvals.count != b.approvals.count { return a.approvals.count > b.approvals.count }
            return a.title < b.title
        }.first
    }
}

struct RainSuggestion: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.albumWeather) private var weather
    @Binding var sheet: NativeSheet?
    let ask: (String?) -> Void
    @State private var confirm: Place?
    @State private var hidden: TripDay?

    var body: some View {
        if let day = store.tripCalendar.todayInTrip, let weather, hidden != day,
           weather.isRaining || weather.rainExpected {
            let alternative = RainPlan.alternative(places:store.places, day:day, me:store.me)
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Label(weather.isRaining ? "Es regnet am Reiseziel" : "Regen in Sicht",systemImage:"cloud.rain.fill")
                        .font(.headline)
                    Spacer()
                    Button { hidden = day } label: {
                        Image(systemName:"xmark").frame(width:44,height:44)
                    }.accessibilityLabel("Heute ausblenden")
                }
                if let alternative {
                    Text("Vielleicht ins Trockene? " + alternative.title).font(.body.weight(.medium))
                    if alternative.plannedDate == nil {
                        Button("Für heute einplanen") { confirm = alternative }
                            .buttonStyle(StitchButton(primary:true))
                    } else {
                        Button("Im Tagesplan ansehen") { sheet = .dayPlan(day) }
                            .buttonStyle(StitchButton(primary:true))
                    }
                }
                Button("Assistent nach Alternativen fragen") {
                    ask("Am Reiseziel regnet es oder Regen ist in den nächsten sechs Stunden möglich. Schlage für heute eine wetterfeste Variante mit möglichst kurzen Wegen vor. Behalte feste Buchungen bei.")
                }.font(.subheadline.bold()).frame(minHeight:44)
            }.stitchCard()
            .alert("Für heute einplanen?",isPresented:Binding(get:{confirm != nil}, set:{ if !$0 { confirm = nil } }),presenting:confirm) { proposed in
                Button("Einplanen") {
                    guard store.tripCalendar.todayInTrip == day, let current = store.places.first(where: { $0.id == proposed.id }),
                          current == proposed else { return }
                    store.assign(current,toDate:day)
                    hidden = day
                }
                Button("Abbrechen",role:.cancel) {}
            } message: { proposed in
                Text("„" + proposed.title + "“ kommt ans Ende des heutigen Plans. Alle bisherigen Stopps bleiben erhalten.")
            }
        }
    }
}
