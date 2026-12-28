import SwiftUI

enum TodayWalletCard {
    case flight(FlightLeg)
    case hotel(String, HotelDetails)
    case pdf(TravelDocument)

    static func ordered(for day: TripDay, trip: TripInfo, documents: [TravelDocument]) -> [Self] {
        let flights = (trip.flights ?? []).compactMap { flight -> (date: TripDay, leg: FlightLeg)? in
            guard let date = DayPlanGenerator.flightDay(flight), date >= day else { return nil }
            return (date, flight)
        }.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.leg.departure.localizedStandardCompare($1.leg.departure) == .orderedAscending
        }

        let details = trip.hotelDetails ?? HotelDetails()
        let name = [details.name, trip.hotel].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        let hasDetails = [details.address, details.checkIn, details.checkOut].contains {
            $0?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        } || !details.included.isEmpty
        let hotel: [Self] = name != nil || hasDetails ? [.hotel(name ?? "Unterkunft", details)] : []

        var cards: [Self] = flights.filter { $0.date == day }.map { .flight($0.leg) }
        let arrival = day == trip.startDate || flights.contains { $0.date == day && $0.leg.direction == .outbound }
        if arrival { cards += hotel }
        cards += flights.filter { $0.date > day }.map { .flight($0.leg) }
        if !arrival { cards += hotel }
        cards += documents.filter { TravelDocument.isSafeFilename($0.filename) }.map(Self.pdf)
        return cards
    }
}

struct TodayWalletView: View {
    var title = "Unterlagen"
    let day: TripDay
    let calendar: TripCalendar
    let onDocuments: () -> Void
    @Environment(AlbumStore.self) private var store
    @Environment(\.tageslichtPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.todayScrollTo) private var scrollTo
    @State private var expanded = false
    @State private var selected: TravelDocument?

    var body: some View {
        let cards = TodayWalletCard.ordered(for: day, trip: store.data.trip, documents: store.data.documents)
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            if let first = cards.first {
                Button(action: toggle) {
                    adaptive {
                        heading
                        if !type.isAccessibilitySize { Spacer(minLength: 0) }
                        Label(expanded ? "Zusammenlegen" : "Auffächern",
                              systemImage: expanded ? "chevron.up" : "rectangle.stack")
                            .schrift(.neben.semibold)
                            .foregroundStyle(palette.link)
                    }
                    .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .id("today.wallet.toggle")
                .accessibilityIdentifier("today.wallet.toggle")
                if expanded {
                    ForEach(cards.indices, id: \.self) { i in
                        card(cards[i], index: i, interactive: true)
                            .id("today.wallet.card.\(i)")
                    }
                } else {
                    Button(action: toggle) {
                        ZStack(alignment: .bottom) {
                            ForEach((1..<min(3, cards.count)).reversed(), id: \.self) { i in
                                RoundedRectangle(cornerRadius: Stitch.Radius.wallet, style: .continuous)
                                    .fill(gradient(cards[i]))
                                    .frame(height: 60)
                                    .padding(.horizontal, CGFloat(i) * 10)
                                    .offset(y: CGFloat(i) * 11)
                                    .accessibilityHidden(true)
                            }
                            card(first, index: 0, interactive: false)
                        }
                        .padding(.bottom, CGFloat(min(2, cards.count - 1)) * 11)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Unterlagen auffächern")
                }
            }

            Button(action: onDocuments) {
                if cards.isEmpty {
                    HStack(spacing: Stitch.Space.s) {
                        if !type.isAccessibilitySize {
                            Image(systemName: "folder.badge.plus").font(.title2).accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                            Text("Unterlagen hinzufügen").schrift(.text.semibold)
                            Text("Flüge, Unterkunft und PDFs").schrift(.klein)
                        }
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit, alignment: .leading)
                    .padding(.horizontal, TageslichtMetrics.inset)
                    .padding(.vertical, Stitch.Space.s)
                    .background(palette.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
                    .contentShape(Rectangle())
                } else {
                    Label("Alle Unterlagen", systemImage: "folder")
                        .schrift(.neben.semibold)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit)
                        .contentShape(Rectangle())
                }
            }
            .foregroundStyle(palette.ink)
            .buttonStyle(.plain)
            .accessibilityIdentifier("today.wallet.documents")
        }
        .sheet(item: $selected) { document in
            DocumentDetail(document: document)
        }
    }

    private var heading: some View {
        Text(expanded ? "Unterlagen" : title).schrift(.abschnitt)
            .foregroundStyle(palette.ink).accessibilityAddTraits(.isHeader)
    }

    private var adaptive: AnyLayout {
        type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
    }

    private func toggle() {
        let opening = !expanded
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.88)) {
            expanded = opening
        }
        if opening {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 120))
                scrollTo?("today.wallet.toggle", .top)
            }
        }
    }

    private func gradient(_ card: TodayWalletCard) -> LinearGradient {
        let colors: [Color]
        switch card {
        case .flight: colors = [Color(red: 0.12, green: 0.23, blue: 0.54), Color(red: 0.38, green: 0.17, blue: 0.66)]
        case .hotel: colors = [Color(red: 0.06, green: 0.29, blue: 0.24), Color(red: 0.08, green: 0.41, blue: 0.31)]
        case .pdf: colors = [Color(red: 0.23, green: 0.11, blue: 0.23), Color(red: 0.54, green: 0.23, blue: 0.37)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    @ViewBuilder private func card(_ card: TodayWalletCard, index: Int, interactive: Bool) -> some View {
        if case .flight(let leg) = card, interactive {
            FlightTicket(leg: leg, legs: store.data.trip.flights ?? [], calendar: calendar, openDocuments: onDocuments) { opening in
                guard opening else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 220))
                    scrollTo?("today.wallet.card.\(index)", .top)
                }
            }
        } else if case .pdf(let doc) = card, interactive {
            Button { selected = doc } label: { face(card, interactive: true) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.wallet.pdf." + doc.id)
        } else {
            face(card, interactive: interactive)
        }
    }

    private func face(_ card: TodayWalletCard, interactive: Bool) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.m) {
            switch card {
            case .flight(let leg):
                flight(leg, interactive: interactive)
            case .hotel(let name, let details):
                Label("Unterkunft", systemImage: "bed.double.fill").schrift(.klein.semibold)
                Text(name).schrift(.ort)
                if let address = details.address, !address.isEmpty {
                    if interactive, let url = mapURL(address) {
                        Link(destination: url) {
                            Label(address, systemImage: "mappin.and.ellipse")
                                .frame(minHeight: TageslichtMetrics.hit)
                        }.tint(.white).accessibilityHint("In Karten öffnen")
                    } else { Text(address) }
                }
                let checkIn = details.checkIn?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                let checkOut = details.checkOut?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                if checkIn != nil || checkOut != nil {
                    adaptive {
                        if let time = checkIn { fact("Check-in", time) }
                        if let time = checkOut { fact("Check-out", time) }
                    }
                }
                if interactive, !details.included.isEmpty {
                    Text("Inklusive " + details.included.joined(separator: ", ")).schrift(.neben)
                }
            case .pdf(let doc):
                Label("PDF", systemImage: "doc.fill").schrift(.klein.semibold)
                Text(doc.name).schrift(.titel)
                if interactive {
                    Label("Original öffnen", systemImage: "arrow.up.right").schrift(.neben.semibold)
                }
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(.white)
        .fixedSize(horizontal: false, vertical: true)
        .padding(TageslichtMetrics.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(gradient(card), in: RoundedRectangle(cornerRadius: Stitch.Radius.wallet, style: .continuous))
    }

    private func flight(_ leg: FlightLeg, interactive: Bool) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            adaptive {
                Text([leg.direction == .outbound ? "Hinflug" : "Rückflug", leg.airline, leg.number]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                Text(leg.shortDate(in: calendar))
            }.schrift(.klein.semibold)
            adaptive {
                airport(leg.from, time: leg.departure, label: "Abflug")
                if !type.isAccessibilitySize {
                    Spacer(minLength: 0)
                    Image(systemName: "airplane").accessibilityHidden(true)
                    Spacer(minLength: 0)
                }
                airport(leg.to, time: leg.arrival, label: "Ankunft")
            }
            let bookingCode = leg.bookingCode?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            if leg.arriveBy != nil || bookingCode != nil {
                adaptive {
                    if let time = leg.arriveBy { fact("Am Flughafen", time) }
                    if let code = bookingCode {
                        if !type.isAccessibilitySize && leg.arriveBy != nil { Spacer(minLength: 0) }
                        if interactive {
                            fact("Buchungscode", code).textSelection(.enabled)
                        } else { fact("Buchungscode", code) }
                    }
                }
            }
        }
    }

    private func airport(_ name: String, time: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(name).font(.system(.largeTitle, weight: .light)).lineLimit(1).minimumScaleFactor(0.5)
            fact(label, time)
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(label).schrift(.klein)
            Text(value).schrift(.text.semibold).monospacedDigit()
        }.accessibilityElement(children: .combine)
    }

    private func mapURL(_ address: String) -> URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: address)]
        return components?.url
    }
}
