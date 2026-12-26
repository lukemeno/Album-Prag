import SwiftUI

/// Kurzer Hinweis zum besten Zeitpunkt eines Orts.
struct BestMomentLine: View {
    let moment: BestMoment

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.xxs) {
            Image(systemName: moment.symbol).accessibilityHidden(true)
            Text(moment.text).fixedSize(horizontal: false, vertical: true)
        }
        .font(Stitch.Face.footnote.weight(.semibold)).foregroundStyle(ReiseStil.tinte)
        .accessibilityElement(children: .combine)
    }
}

/// Link in einer Ortskarte, der die App verlässt. Mindestens 44 hoch.
private struct OutsideLink: View {
    let title: String
    let symbol: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: Stitch.Space.xxs) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(Stitch.Face.footnote.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .foregroundStyle(Stitch.action)
    }
}

/// Öffnet die Suche auf der Website von GetYourGuide.
struct TourSearchLink: View {
    let city: TrendCity
    let place: TrendPlace

    var body: some View {
        if let url = city.toursURL(for: place) {
            OutsideLink(title: "Touren und Tickets auf der GetYourGuide Website", symbol: "arrow.up.right.square", url: url)
                .accessibilityLabel("Touren und Tickets für \(place.name). Öffnet die Website von GetYourGuide.")
                .accessibilityIdentifier("trend-tours-\(place.id)")
        }
    }
}

/// Bars, Clubs und Abendorte der Stadt. Ab 17 Uhr Ortszeit offen und hervorgehoben.
struct TonightSection: View {
    let city: TrendCity
    /// Von Hand auf oder zu. Nil: richtet sich nach der Uhrzeit.
    @State private var opened: Bool?

    var body: some View {
        if !city.eveningPlaces.isEmpty {
            TimelineView(.everyMinute) { _ in
                let clock = city.localClock
                content(evening: TrendCity.isEvening(minute: clock.minute(of: clock.currentDate)), today: clock.today)
            }
        }
    }

    private func content(evening: Bool, today: TripDay) -> some View {
        DisclosureGroup(isExpanded: Binding(get: { opened ?? evening }, set: { opened = $0 })) {
            VStack(alignment: .leading, spacing: Stitch.Space.m) {
                Text("Programm und Öffnungszeiten kennt die App nicht. Bitte vor dem Besuch prüfen.")
                    .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(city.eveningPlaces) { place in
                    row(place, today: today)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Stitch.Space.s)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Heute Abend").font(Stitch.Face.section).foregroundStyle(ReiseStil.tinte)
                Text(evening ? "In \(city.name) ist jetzt Abend" : "Bars, Clubs und Abendorte in \(city.name)")
                    .font(Stitch.Face.footnote.weight(.semibold))
                    .foregroundStyle(evening ? Stitch.action : ReiseStil.sekundaer)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
        }
        .tint(Stitch.ink)
        .stitchCard()
        .overlay {
            if evening {
                RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous)
                    .strokeBorder(Stitch.action, lineWidth: 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trend-tonight")
    }

    private func row(_ place: TrendPlace, today: TripDay) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(place.name)
                .font(Stitch.Face.place(20, relativeTo: .title3))
                .foregroundStyle(ReiseStil.tinte)
                .accessibilityAddTraits(.isHeader)
            if let moment = city.bestMoment(for: place, on: today) { BestMomentLine(moment: moment) }
            Text(place.note)
                .font(Stitch.Face.footnote).foregroundStyle(ReiseStil.sekundaer)
            if let source = city.source(for: place) {
                OutsideLink(title: "Quelle: \(source.title)", symbol: "arrow.up.right.square", url: source.url)
                    .accessibilityIdentifier("trend-tonight-source-\(place.id)")
            }
            if let url = place.mapsURL {
                OutsideLink(title: "In Apple Karten öffnen", symbol: "map", url: url)
                    .accessibilityLabel("\(place.name) in Apple Karten öffnen")
                    .accessibilityIdentifier("trend-tonight-map-\(place.id)")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
