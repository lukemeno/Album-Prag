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
    let day: TripDay
    let calendar: TripCalendar
    let onDocuments: () -> Void
    @Environment(AlbumStore.self) private var store
    @Environment(\.tageslichtPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var expanded = false
    @State private var selected: TravelDocument?

    var body: some View {
        let cards = TodayWalletCard.ordered(for: day, trip: store.data.trip, documents: store.data.documents)
        VStack(alignment: .leading, spacing: 12) {
            if let first = cards.first {
                Button(action: toggle) {
                    adaptive {
                        heading
                        if !type.isAccessibilitySize { Spacer(minLength: 0) }
                        Label(expanded ? "Zusammenlegen" : "Auffächern",
                              systemImage: expanded ? "chevron.up" : "rectangle.stack")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.link)
                    }
                    .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.wallet.toggle")
                if expanded {
                    ForEach(cards.indices, id: \.self) { i in
                        card(cards[i], interactive: true)
                    }
                } else {
                    Button(action: toggle) {
                        ZStack(alignment: .bottom) {
                            ForEach((1..<min(3, cards.count)).reversed(), id: \.self) { i in
                                RoundedRectangle(cornerRadius: 24)
                                    .fill(gradient(cards[i]))
                                    .frame(height: 60)
                                    .padding(.horizontal, CGFloat(i) * 10)
                                    .offset(y: CGFloat(i) * 11)
                                    .accessibilityHidden(true)
                            }
                            card(first, interactive: false)
                        }
                        .padding(.bottom, CGFloat(min(2, cards.count - 1)) * 11)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Unterlagen auffächern")
                }
            }

            Button(action: onDocuments) {
                if cards.isEmpty {
                    HStack(spacing: 12) {
                        if !type.isAccessibilitySize {
                            Image(systemName: "folder.badge.plus").font(.title2).accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                            Text("Unterlagen hinzufügen").font(.headline)
                            Text("Flüge, Unterkunft und PDFs").font(.footnote)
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
                        .font(.subheadline.weight(.semibold))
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
        Text("Unterlagen").font(TageslichtMetrics.title(32, relativeTo: .title))
            .foregroundStyle(palette.ink).accessibilityAddTraits(.isHeader)
    }

    private var adaptive: AnyLayout {
        type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    private func toggle() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.88)) {
            expanded.toggle()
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

    @ViewBuilder private func card(_ card: TodayWalletCard, interactive: Bool) -> some View {
        if case .flight(let leg) = card, interactive {
            FlightTicket(leg: leg, legs: store.data.trip.flights ?? [], openDocuments: onDocuments)
        } else if case .pdf(let doc) = card, interactive {
            Button { selected = doc } label: { face(card, interactive: true) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.wallet.pdf." + doc.id)
        } else {
            face(card, interactive: interactive)
        }
    }

    private func face(_ card: TodayWalletCard, interactive: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            switch card {
            case .flight(let leg):
                flight(leg, interactive: interactive)
            case .hotel(let name, let details):
                Label("Unterkunft", systemImage: "bed.double.fill").font(.caption.bold())
                Text(name).font(TageslichtMetrics.title(34, relativeTo: .title))
                if let address = details.address, !address.isEmpty {
                    if interactive, let url = mapURL(address) {
                        Link(destination: url) {
                            Label(address, systemImage: "mappin.and.ellipse")
                                .frame(minHeight: TageslichtMetrics.hit)
                        }.tint(.white).accessibilityHint("In Karten öffnen")
                    } else { Text(address) }
                }
                adaptive {
                    if let time = details.checkIn { fact("Check-in", time) }
                    if let time = details.checkOut { fact("Check-out", time) }
                }
                if interactive, !details.included.isEmpty {
                    Text("Inklusive " + details.included.joined(separator: ", ")).font(.subheadline)
                }
            case .pdf(let doc):
                Label("PDF", systemImage: "doc.fill").font(.caption.bold())
                Text(doc.name).font(TageslichtMetrics.title(32, relativeTo: .title))
                if interactive {
                    Label("Original öffnen", systemImage: "arrow.up.right").font(.subheadline.bold())
                }
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(.white)
        .fixedSize(horizontal: false, vertical: true)
        .padding(TageslichtMetrics.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(gradient(card), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func flight(_ leg: FlightLeg, interactive: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            adaptive {
                Text([leg.direction == .outbound ? "Hinflug" : "Rückflug", leg.airline, leg.number]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                Text(leg.shortDate(in: calendar))
            }.font(.caption.bold())
            adaptive {
                airport(leg.from, time: leg.departure, label: "Abflug")
                if !type.isAccessibilitySize {
                    Spacer(minLength: 0)
                    Image(systemName: "airplane").accessibilityHidden(true)
                    Spacer(minLength: 0)
                }
                airport(leg.to, time: leg.arrival, label: "Ankunft")
            }
            if let time = leg.arriveBy { fact("Am Flughafen", time) }
            if let code = leg.bookingCode, !code.isEmpty {
                if interactive {
                    fact("Buchungscode", code).textSelection(.enabled)
                } else { fact("Buchungscode", code) }
            }
        }
    }

    private func airport(_ name: String, time: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.system(.largeTitle, weight: .light)).lineLimit(1).minimumScaleFactor(0.5)
            fact(label, time)
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(label).font(.caption.weight(.medium))
            Text(value).font(.headline.monospacedDigit())
        }.accessibilityElement(children: .combine)
    }

    private func mapURL(_ address: String) -> URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: address)]
        return components?.url
    }
}
