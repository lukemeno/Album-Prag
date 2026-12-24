import SwiftUI
import CoreLocation

extension DayPlanProposal {
    /// Opening hours can arrive after the traveller has already rearranged the draft.
    func refreshingHours(from latest: Self, calendar: TripCalendar, flights: [FlightLeg],
                         hotel: CLLocationCoordinate2D?) -> Self {
        guard calendarSnapshot == calendar.snapshot, latest.calendarSnapshot == calendarSnapshot,
              latest.sourceAlbumID == sourceAlbumID else { return self }
        let updated = Dictionary(latest.days.values.joined().map { ($0.id, $0.place) },
                                 uniquingKeysWith: { first, _ in first })
        let windows = DayPlanGenerator.windows(flights: flights, calendar: calendar)
        var copy = self
        for (day, stops) in days where !stops.isEmpty {
            guard let window = windows[day] else { continue }
            var changed = false
            let places = stops.map { stop in
                var place = stop.place
                if let new = updated[place.id], let hours = new.openingHours, hours != place.openingHours,
                   new.title == place.title, new.lat == place.lat, new.lng == place.lng,
                   new.address == place.address, new.category == place.category {
                    place.openingHours = hours
                    changed = true
                }
                return place
            }
            if changed {
                copy.days[day] = DayPlanGenerator.timeline(places, day: day, window: window, start: hotel, calendar: calendar)
            }
        }
        return copy
    }

    /// Move only inside this draft. Recompute just the affected timelines, keeping the chosen order.
    func moving(_ id:String, from source:TripDay, to target:TripDay, index:Int? = nil,
                calendar:TripCalendar, flights:[FlightLeg], hotel:CLLocationCoordinate2D?) -> Self? {
        guard calendarSnapshot == calendar.snapshot, calendar.contains(source), calendar.contains(target),
              let stop = days[source]?.first(where: { $0.id == id }) else { return nil }
        var copy = self
        copy.days[source]?.removeAll { $0.id == id }
        let count = copy.days[target]?.count ?? 0
        copy.days[target,default:[]].insert(stop,at:min(count,max(0,index ?? count)))
        let windows = DayPlanGenerator.windows(flights:flights,calendar:calendar)
        for day in Set([source,target]) {
            guard let window = windows[day] else { return nil }
            let places = (copy.days[day] ?? []).map(\.place)
            copy.days[day] = DayPlanGenerator.timeline(places,day:day,window:window,start:hotel,calendar:calendar)
        }
        return copy
    }
}

struct DayPlanPreview: View {
    var onApply: ((TripDay?) -> Void)? = nil
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var keepAssigned = true
    @State private var proposal:DayPlanProposal?
    @State private var original:DayPlanProposal?
    @State private var selection:TripDay?
    @State private var showMap = false
    @State private var inspecting:PlanStop?
    @State private var discard = false
    @State private var failed = false
    @State private var revision = 0
    @State private var changes = 0
    @State private var applied = 0
    @State private var checkingHours = false
    private var calendar:TripCalendar { store.tripCalendar }
    private var modified:Bool { proposal != original }
    private var sections:[GuideDay] {
        guard let proposal else { return [] }
        return calendar.days.map { GuideDay(date:$0,stops:proposal.days[$0] ?? []) }
    }
    private var missing:[Place] {
        store.franked.filter { $0.category != "Unterkunft" && $0.coordinate == nil }
    }
    private var caption:String {
        let n = calendar.days.count
        let date = calendar.rangeLabel(wideMonth:true)
        return [date, n > 0 ? (n == 1 ? "1 Tag" : "\(n) Tage") : nil].compactMap { $0 }.joined(separator:" · ")
    }

    var body: some View {
        let days = sections
        let places = days.flatMap(\.stops).map(\.place)
        return NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0,pinnedViews:.sectionHeaders) {
                        GuideHero(title:store.tripName,caption:caption,places:places,
                                  map:places.isEmpty ? nil : { showMap = true })
                        if let proposal {
                            if !places.isEmpty {
                                Section {
                                    ForEach(days.filter { selection == nil || $0.date == selection }) { section in
                                        group(section)
                                    }
                                    if selection != nil {
                                        Button("Alle Tage zeigen") { selectAll() }
                                            .font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:44)
                                    }
                                } header: {
                                    GuideDates(days:days,calendar:calendar,includeAll:true,selection:$selection)
                                        .background(GuideStyle.canvas).id("days")
                                }
                            } else {
                                empty.padding(.horizontal,20).padding(.top,12)
                            }
                            if !proposal.leftOver.isEmpty || !missing.isEmpty {
                                remaining(proposal).padding(.horizontal,20)
                            }
                            if !places.isEmpty {
                                Text("Geh- und Besuchszeiten sind geschätzt. Hinweise zu Öffnungszeiten stammen von OpenStreetMap.")
                                    .font(.footnote).foregroundStyle(GuideStyle.muted)
                                    .padding(.horizontal,24).padding(.vertical,12)
                            }
                        } else {
                            loading
                        }
                    }
                    .frame(maxWidth:620).padding(.bottom,20)
                }
                .scrollIndicators(.hidden)
                .accessibilityIdentifier("day-plan-preview-list")
                .onChange(of:selection) { _,_ in
                    withAnimation(reduced ? nil : Stitch.Motion.press) { reader.scrollTo("days",anchor:.top) }
                }
            }
            .background(GuideBackdrop())
            .safeAreaInset(edge:.bottom,spacing:0) {
                if !places.isEmpty { footer(places.count) }
            }
            .navigationTitle("Vorschlag").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Abbrechen",systemImage:"xmark") { dismiss() }
                }
                ToolbarItem(placement:.primaryAction) { options }
            }
            .sheet(isPresented:$showMap) {
                GuideMapView(days:days,calendar:calendar,initial:selection)
            }
            .sheet(item:$inspecting) { stop in
                if let day = days.first(where:{ $0.stops.contains(where:{ $0.id == stop.id }) }),
                   let current = day.stops.first(where: { $0.id == stop.id }) {
                    DraftStopEditor(stop:current,section:day,calendar:calendar) { target,index in
                        move(current,from:day.date,to:target,index:index)
                    }
                }
            }
            .confirmationDialog("Deine Änderungen am Entwurf verwerfen?",isPresented:$discard,titleVisibility:.visible) {
                Button("Neu verteilen",role:.destructive) { rebuild() }
            }
            .alert("Plan konnte nicht übernommen werden",isPresented:$failed) {
                Button("Neu berechnen") { proposal = nil; original = nil; selection = nil; revision += 1 }
                Button("Schließen",role:.cancel) {}
            } message: { Text("Prüfe, ob sich die Reisedaten oder die Auswahl der Orte geändert haben.") }
            .task(id:revision) {
                let current = revision
                let local = store.currentDayPlan(keepAssigned:keepAssigned)
                original = local
                proposal = local
                checkingHours = local.days.values.joined().contains { $0.place.openingHours == nil }
                guard checkingHours else { return }
                let result = await store.proposeDayPlan(keepAssigned:keepAssigned)
                guard !Task.isCancelled, current == revision else { return }
                checkingHours = false
                let flights = store.data.trip.flights ?? []
                let hotel = store.hotelCoordinate
                let edited = modified
                original = local.refreshingHours(from:result,calendar:calendar,flights:flights,hotel:hotel)
                proposal = edited ? proposal?.refreshingHours(from:result,calendar:calendar,flights:flights,hotel:hotel) : original
            }
            .sensoryFeedback(.selection,trigger:changes)
            .sensoryFeedback(.success,trigger:applied)
        }
        .tint(GuideStyle.accent)
    }

    private var options: some View {
        Menu {
            Toggle("Schon geplante Orte behalten",isOn:Binding(
                get:{keepAssigned},set:{ value in
                    guard value != keepAssigned else { return }
                    if modified { discard = true } else { rebuild() }
                }))
            .disabled(proposal == nil)
            if modified {
                Button("Entwurf zurücksetzen",systemImage:"arrow.uturn.backward") {
                    selectAll()
                    proposal = original
                }
            }
        } label: { Label("Plan anpassen",systemImage:"slider.horizontal.3") }
        .accessibilityIdentifier("guide-options")
    }

    private var loading:some View {
        VStack(spacing:18) {
            HStack(spacing:12) {
                ProgressView()
                Text("Öffnungszeiten werden geprüft …").font(.subheadline.weight(.medium))
            }.frame(maxWidth:.infinity,alignment:.leading)
            ForEach(0..<3,id:\.self) { i in
                HStack(spacing:12) {
                    Circle().fill(GuideStyle.tint).frame(width:28,height:28)
                    VStack(alignment:.leading,spacing:9) {
                        Capsule().fill(GuideStyle.tint).frame(width:i == 1 ? 90 : 140,height:13)
                        Capsule().fill(GuideStyle.tint).frame(width:80,height:9)
                    }
                    Spacer()
                    RoundedRectangle(cornerRadius:16).fill(GuideStyle.tint).frame(width:64,height:64)
                }.accessibilityHidden(true)
            }
        }.foregroundStyle(GuideStyle.muted).padding(18)
            .background(GuideStyle.surface,in:RoundedRectangle(cornerRadius:26)).padding(20)
    }

    private var empty:some View {
        GuideBlank(symbol:"map",title:calendar.days.isEmpty ? "Wann geht’s los?" : "Noch keine Route",
                   detail:calendar.days.isEmpty ? "Lege zuerst den Reisezeitraum fest." :
                    "Für einen Vorschlag braucht ihr mindestens einen fest eingeplanten Ort mit Kartenposition. Unterkünfte zählen als Startpunkt.")
    }

    private func group(_ day:GuideDay) -> some View {
        VStack(alignment:.leading,spacing:12) {
            if day.stops.isEmpty {
                HStack {
                    Text(calendar.dayTitle(day.date)).font(.system(.headline,weight:.semibold))
                    Spacer()
                    Text("Frei").font(.subheadline)
                }.foregroundStyle(GuideStyle.muted).padding(.vertical,6)
            } else {
                GuideHeading(section:day,calendar:calendar)
                GuideRoute(section:day,open:{ place in inspecting = day.stops.first { $0.id == place.id } })
            }
        }
        .padding(.horizontal,20).padding(.top,12).padding(.bottom,day.stops.isEmpty ? 0 : 14)
    }

    private func remaining(_ value:DayPlanProposal) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Nicht eingeplant").font(.system(.title3,weight:.bold))
            ForEach(value.leftOver + missing) { p in
                HStack {
                    Image(systemName:p.coordinate == nil ? "mappin.slash" : "clock")
                    VStack(alignment:.leading,spacing:2) {
                        Text(p.title).font(.subheadline.bold())
                        Text(p.coordinate == nil ? "Kartenposition fehlt" :
                            (p.plannedDate != nil || p.day != nil ? "Datum prüfen" : "Kein passendes Zeitfenster"))
                            .font(.footnote).foregroundStyle(GuideStyle.muted)
                    }
                }.accessibilityElement(children:.combine)
            }
        }.foregroundStyle(GuideStyle.ink).padding(.vertical,16)
    }

    private func footer(_ count:Int) -> some View {
        VStack(spacing:8) {
            HStack(spacing:8) {
                if checkingHours {
                    ProgressView().controlSize(.small)
                    Text("Öffnungszeiten werden geprüft …")
                } else {
                    Text(modified ? "Entwurf geändert · \(GuideStyle.count(count)) insgesamt" : "Tippe auf einen Ort, um ihn zu verschieben.")
                }
            }
            .font(.footnote).foregroundStyle(GuideStyle.muted)
            GuideAction(title:"Vorschlag übernehmen",icon:"checkmark",action:applyProposal)
                .accessibilityLabel("Übernehmen").accessibilityIdentifier("day-plan-apply")
        }
        .frame(maxWidth:620).padding(.horizontal,20).padding(.top,10).padding(.bottom,8)
        .frame(maxWidth:.infinity).background(.regularMaterial)
    }

    private func rebuild() {
        keepAssigned.toggle()
        proposal = nil
        original = nil
        selection = nil
        revision += 1
    }

    private func selectAll() {
        withAnimation(reduced ? Stitch.Motion.reducedFade : Stitch.Motion.press) { selection = nil }
    }

    private func move(_ stop:PlanStop,from:TripDay,to target:TripDay,index:Int?) {
        guard let plan = proposal?.moving(stop.id,from:from,to:target,index:index,calendar:calendar,
                                          flights:store.data.trip.flights ?? [],hotel:store.hotelCoordinate) else {
            inspecting = nil
            failed = true
            return
        }
        inspecting = nil
        withAnimation(reduced ? Stitch.Motion.reducedFade : Stitch.Motion.panel) {
            proposal = plan
            if from != target { selection = target }
        }
        changes += 1
    }

    private func applyProposal() {
        guard let proposal else { return }
        let current = Set(store.franked.map(\.id))
        guard proposal.days.values.joined().allSatisfy({ current.contains($0.id) }),store.apply(proposal) else {
            failed = true
            return
        }
        onApply?(selection ?? sections.first { !$0.stops.isEmpty }?.date)
        applied += 1
        dismiss()
    }
}

private struct DraftStopEditor: View {
    let stop:PlanStop
    let section:GuideDay
    let calendar:TripCalendar
    let move:(TripDay,Int?) -> Void
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body:some View {
        let dates = calendar.days
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    HStack(spacing:14) {
                        GuidePhoto(place:stop.place,root:store.root,side:80)
                        VStack(alignment:.leading,spacing:5) {
                            Text(stop.place.title).font(.system(.title3,weight:.bold))
                            Text(stop.place.address.nilIfEmpty ?? stop.place.category)
                                .font(.subheadline).foregroundStyle(GuideStyle.muted)
                        }
                    }
                    if !stop.place.note.isEmpty { Text(stop.place.note).font(.subheadline) }
                    if let index = section.stops.firstIndex(of:stop), section.stops.count > 1 {
                        HStack(spacing:10) {
                            shift("Früher","arrow.up",index-1)
                            shift("Später","arrow.down",index+1)
                        }
                    }
                    if dates.count > 1 {
                        Text("Tag wählen").font(.system(.headline,weight:.bold))
                        LazyVStack(spacing:0) {
                            ForEach(dates) { day in
                                let current = day == section.date
                                Button { move(day,nil) } label: {
                                    HStack(spacing:12) {
                                        Text(calendar.dayTitle(day))
                                            .font(.system(.body,weight:current ? .bold : .medium))
                                            .multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName:current ? "checkmark.circle.fill" : "arrow.right")
                                            .foregroundStyle(current ? GuideStyle.accent : GuideStyle.muted)
                                    }
                                    .padding(.horizontal,16).frame(minHeight:52)
                                    .contentShape(Rectangle())
                                }
                                .disabled(current)
                                .accessibilityAddTraits(current ? .isSelected : [])
                                .accessibilityIdentifier("draft-move-\(day.rawValue)")
                                if day != dates.last { Divider().padding(.leading,16) }
                            }
                        }
                        .background(GuideStyle.surface,in:RoundedRectangle(cornerRadius:20))
                    } else if section.stops.count == 1 {
                        Text("Das ist der einzige Stopp dieser Reise.").font(.subheadline).foregroundStyle(GuideStyle.muted)
                    }
                }
                .padding(20).foregroundStyle(GuideStyle.ink)
            }
            .background(GuideStyle.canvas)
            .navigationTitle("Stopp im Entwurf").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Schließen",systemImage:"xmark") { dismiss() } } }
        }
        .presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
    }

    private func shift(_ title:String,_ symbol:String,_ index:Int) -> some View {
        Button { move(section.date,index) } label: {
            Label(title,systemImage:symbol).font(.subheadline.bold())
                .frame(maxWidth:.infinity,minHeight:46)
                .background(GuideStyle.tint,in:Capsule())
        }
        .disabled(!section.stops.indices.contains(index))
        .opacity(section.stops.indices.contains(index) ? 1 : 0.38)
    }
}
