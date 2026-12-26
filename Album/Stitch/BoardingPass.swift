import SwiftUI

extension FlightLeg {
    func shortDate(in calendar: TripCalendar) -> String {
        guard let day = DayPlanGenerator.flightDay(self) else { return date }
        return calendar.shortDate(day)
    }
}

/// Ein Flug als Ticket. Tippen lässt es an Ort und Stelle zur Bordkarte aufwachsen: erst die Hülle mit weichem
/// Überschwingen, nach 150 ms der Inhalt. Schließen kehrt um und ist jederzeit unterbrechbar.
struct FlightTicket: View {
    let leg: FlightLeg
    /// Alle Flüge, damit die Bordkarte den Rückweg nennen kann.
    var legs: [FlightLeg] = []
    var calendar: TripCalendar? = nil
    var openDocuments: () -> Void
    var onToggle: ((Bool) -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .footnote) private var stubWidth: CGFloat = 84
    @State private var open = false
    @State private var showsPass = false
    @State private var toggles = 0

    private var activeCalendar: TripCalendar { calendar ?? TripCalendar(trip: TripInfo()) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if showsPass { pass.transition(.opacity) } else { closed.transition(.opacity) }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Stitch.card)
        .clipShape(TicketShape(stub: open ? 0 : stubWidth, notch: open ? 0 : 8, radius: open ? Stitch.Radius.card : Stitch.Radius.thumb))
        .stitchElevation(open ? .floating : .pinned)
        .sensoryFeedback(.impact(weight: .light), trigger: toggles)
        .accessibilityElement(children: showsPass ? .contain : .ignore)
        .accessibilityLabel(showsPass ? "Bordkarte \(leg.number)" : "\(direction), \(leg.number), \(leg.from) nach \(leg.to), \(shortDate), \(leg.departure)")
        .accessibilityHint(showsPass ? "" : "Öffnet die Bordkarte")
        .accessibilityAddTraits(showsPass ? [] : .isButton)
        .accessibilityAction { if !showsPass { toggle() } }
        .accessibilityIdentifier("Flug-Ticket")
    }

    private var direction: String { leg.direction == .outbound ? "Hinflug" : "Rückflug" }

    private var closed: some View {
        HStack(spacing: 0) {
            HStack(spacing: Stitch.Space.s) {
                Image(systemName: "airplane").font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
                    .rotationEffect(.degrees(leg.direction == .outbound ? -30 : 30))
                    .frame(width: 36, height: 36).background(Stitch.Stamp.sky, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(leg.from) → \(leg.to)").font(Stitch.Face.code(.headline)).foregroundStyle(Stitch.ink)
                    Text("\(direction) · \(shortDate) · \(leg.departure)").font(.footnote.monospacedDigit()).foregroundStyle(Stitch.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .padding(Stitch.Space.s)
            Text(leg.number).font(Stitch.Face.ticket).foregroundStyle(Stitch.ink)
                .frame(width: stubWidth).frame(maxHeight: .infinity)
                .background(Stitch.paper)
        }
        .frame(minHeight: 68)
        .contentShape(Rectangle())
        .onTapGesture { toggle() }
    }

    private var shortDate: String { leg.shortDate(in: activeCalendar) }

    private var pass: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            HStack {
                Text(direction).font(.footnote.weight(.semibold)).foregroundStyle(Stitch.action)
                Spacer()
                Text(shortDate).font(Stitch.Face.ticket).foregroundStyle(Stitch.inkSoft)
            }
            Group {
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        time(leg.departure, leg.from, .leading)
                        time(leg.arrival, leg.to, .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.s) {
                            time(leg.departure, leg.from, .leading)
                            Spacer(minLength: Stitch.Space.xs)
                            Image(systemName: "airplane").font(.title3).foregroundStyle(Stitch.action)
                                .accessibilityHidden(true)
                            Spacer(minLength: Stitch.Space.xs)
                            time(leg.arrival, leg.to, .trailing)
                        }
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            time(leg.departure, leg.from, .leading)
                            time(leg.arrival, leg.to, .leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            PerforationLine()
            Group {
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        factItems
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: Stitch.Space.l) {
                            factItems
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                            factItems
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            if let back = legs.first(where: { $0.direction != leg.direction }) {
                Text("\(back.direction == .inbound ? "Rückflug" : "Hinflug") \(back.shortDate(in: activeCalendar)) · \(back.departure) \(back.from) → \(back.to)")
                    .font(.footnote.monospacedDigit()).foregroundStyle(Stitch.inkSoft)
            }
            HStack {
                Button("Unterlagen öffnen", action: openDocuments).buttonStyle(TextActionButton())
                Spacer()
                Button { toggle() } label: { Image(systemName: "chevron.up") }
                    .buttonStyle(HeaderIconButton()).accessibilityLabel("Bordkarte schließen")
            }
        }
        .padding(.horizontal, Stitch.Space.m)
        .padding(.vertical, Stitch.Space.s)
    }

    @ViewBuilder private var factItems: some View {
        fact("Flug", [leg.airline, leg.number].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "))
        if let arriveBy = leg.arriveBy { fact("Am Flughafen", "ab \(arriveBy)") }
        if let code = leg.bookingCode, !code.isEmpty { fact("Buchung", code) }
    }

    private func toggle() {
        toggles += 1
        let opening = !open
        onToggle?(opening)
        if reduceMotion {
            withAnimation(Stitch.Motion.reducedFade) { open = opening; showsPass = opening }
            return
        }
        if opening {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { open = true }
            withAnimation(.easeOut(duration: 0.2).delay(0.15)) { showsPass = true }
        } else {
            withAnimation(.easeIn(duration: 0.12)) { showsPass = false }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.85).delay(0.05)) { open = false }
        }
    }

    private func time(_ value: String, _ place: String, _ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: Stitch.Space.xxs) {
            Text(value).font(Stitch.Face.display(36, relativeTo: .largeTitle)).monospacedDigit().foregroundStyle(Stitch.ink)
            Text(place).font(Stitch.Face.code(.subheadline)).foregroundStyle(Stitch.ink)
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
            Text(value).font(Stitch.Face.code(.subheadline)).foregroundStyle(Stitch.ink).textSelection(.enabled)
        }
    }
}
