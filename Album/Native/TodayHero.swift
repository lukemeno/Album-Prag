import SwiftUI

/// Tagesleiste, Datum mit Zeitvorschau und darunter der Halt des Tages.
struct TodayDayPicker<Activity: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsTime = false
    let plan: TodayPresentation
    let selection: TodaySelection
    let days: [TripDay]
    let focus: PlanStop?
    @ViewBuilder let activity: Activity

    var body: some View {
        VStack(spacing: Stitch.Space.xs) {
            TodayDayStrip(selected: plan.day, calendar: plan.clock.calendar, days: days, selection: selection)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Stitch.Space.xs) {
                    dayMetadata.fixedSize()
                    Spacer(minLength: 0)
                    timeButton.fixedSize()
                }
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    dayMetadata
                    timeButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(ReiseStil.tinte)
            if showsTime {
                TodaySunArc(minute: selection.previewMinute ?? plan.defaultMinute,
                        isPreview: selection.previewMinute != nil || !plan.isToday,
                        stops: plan.stops, focusID: focus?.id,
                        referenceMinute: plan.solar.referenceMinute(for:),
                        isDaylight: plan.solar.isDaylight(at:),
                        onChange: { selection.preview($0, dragging: $1) },
                        onNow: { selection.now(in: plan.clock.calendar) },
                        canReturnToNow: selection.previewMinute != nil || plan.clock.calendar.todayInTrip != nil)
            }
            activity
        }
    }

    private var dayMetadata: some View {
        let date = plan.clock.calendar.dayTitle(plan.day)
        return Text(date)
            .schrift(.abschnitt)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("trip-day-of")
            .accessibilityLabel(days.firstIndex(of: plan.day).map { "Tag \($0 + 1) von \(days.count)" } ?? date)
            .accessibilityValue(date)
    }

    private var timeButton: some View {
        let time = SunArcScale.label(selection.previewMinute ?? plan.defaultMinute)
        return Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) {
                showsTime.toggle()
                if !showsTime { selection.select(selection.selectedDay) }
            }
        } label: {
            HStack(spacing: Stitch.Space.xxs) {
                Image(systemName: showsTime ? "chevron.up" : "clock")
                Text(time).monospacedDigit()
            }
            .schrift(.neben)
            .frame(minHeight: Stitch.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showsTime ? "Zeitvorschau schließen" : "Zeitvorschau öffnen")
        .accessibilityValue(time)
        .accessibilityIdentifier("trip-time-preview")
    }
}

struct TodayDayStrip: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 48
    let selected: TripDay
    let calendar: TripCalendar
    let days: [TripDay]
    let selection: TodaySelection
    /// Reise und Tag sind gleichzeitig im TabView, deshalb je eigene Kennungen.
    var identifierPrefix = "today-day"

    var body: some View {
        let counts = Dictionary(grouping: store.franked.compactMap(\.plannedDate), by: { $0 }).mapValues(\.count)
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(days) { day in
                        tile(day, count: counts[day] ?? 0).id(day)
                    }
                }
                .padding(Stitch.Space.xxs)
            }
            .defaultScrollAnchor(.center)
            .onChange(of: selected, initial: true) { _, day in
                reader.scrollTo(day, anchor: .center)
            }
        }
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .accessibilityLabel("Reisetage")
    }

    private func tile(_ day: TripDay, count: Int) -> some View {
        let selected = self.selected == day
        let countLabel = count == 0 ? "Noch offen" : (count == 1 ? "1 Ort" : "\(count) Orte")
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                selection.select(day == calendar.todayInTrip ? nil : day)
            }
        } label: {
            VStack(spacing: 1) {
                Text(calendar.weekday(day)).schrift(.klein.semibold)
                    .foregroundStyle(selected ? ReiseStil.papier : ReiseStil.sekundaer)
                Text("\(day.dayOfMonth)").schrift(.abschnitt).monospacedDigit()
                Circle().frame(width: 4, height: 4).opacity(count == 0 ? 0 : 1)
            }
            .foregroundStyle(selected ? ReiseStil.papier : ReiseStil.tinte)
            .padding(.vertical, Stitch.Space.xxs)
            .frame(minWidth: max(44, width))
            .containerRelativeFrame(.horizontal) { length, _ in
                max(width, (length - 8) / CGFloat(min(days.count, 7)))
            }
            .background(selected ? ReiseStil.tinte : .clear, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(calendar.dayTitle(day)), \(countLabel)")
        .accessibilityIdentifier("\(identifierPrefix)-\(day.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Keep gesture updates below the view that computes the itinerary.
struct TodayCanvas<Header: View, Content: View, Action: View>: View {
    @Environment(TageslichtIslandState.self) private var island
    @Environment(\.tageslichtPalette) private var real
    @AppStorage(TageslichtAppearance.key) private var appearance: TageslichtAppearance = .automatic
    let plan: TodayPresentation?
    let selection: TodaySelection
    @ViewBuilder let header: Header
    @ViewBuilder let content: (PlanStop?, Bool) -> Content
    @ViewBuilder let action: (PlanStop?) -> Action

    private func palette(for minute: Int?) -> TageslichtPalette {
        guard let plan, minute != nil || !plan.isToday else { return real }
        return TageslichtPalette(referenceMinute: plan.solar.referenceMinute(for: minute ?? plan.defaultMinute),
                                appearance: appearance)
    }

    var body: some View {
        let minute = selection.previewMinute
        let live = minute == nil && plan?.isToday == true
        let light = palette(for: minute)
        let settled = palette(for: selection.settledMinute)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.environment(\.tageslichtPalette, light)
                content(plan?.focus(previewMinute: minute), live)
                    .padding(.horizontal, TageslichtMetrics.page)
                    .padding(.bottom, Stitch.Space.l)
                    .environment(\.tageslichtPalette, settled)
            }
            .id(NachOben.anfang)
        }
        .modifier(NachOben())
        .scrollIndicators(.hidden)
        .tabAktion { action(plan?.focus(previewMinute: minute)) }
        .background(ReiseStil.papier.ignoresSafeArea())
        .environment(\.colorScheme, settled.scheme(previous: nil))
        .onChange(of: TageslichtStopSummary(plan: plan, previewMinute: minute), initial: true) { _, summary in
            island.stop = summary
        }
    }
}
