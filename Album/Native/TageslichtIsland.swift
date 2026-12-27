import SwiftUI

extension PlanStop {
    func isRunning(at minute: Int) -> Bool {
        arrivalMinute.map { $0 <= minute && minute < $0 + (durationMinutes ?? 1) } ?? false
    }
}

struct TageslichtStopSummary: Equatable {
    let title: String
    let time: String
    let detail: String
    let progress: Double
    let preview: Bool

    init?(plan: TodayPresentation?, previewMinute: Int?) {
        guard let plan else { return nil }
        let stop = plan.focus(previewMinute: previewMinute)
        let isPreview = previewMinute != nil || !plan.isToday
        guard stop != nil || (isPreview && previewMinute != nil) else { return nil }
        title = stop?.place.title ?? "Tagesende"
        preview = isPreview
        let arrival = stop?.arrivalMinute
        let minute = previewMinute ?? plan.defaultMinute
        if isPreview {
            time = "Vorschau · \(SunArcScale.label(minute))"
            detail = plan.clock.calendar.shortDate(plan.day)
        } else if let arrival, arrival > minute {
            time = "In \(arrival - minute) Min."
            detail = "Geplant für \(SunArcScale.label(arrival)) Uhr"
        } else {
            time = stop?.isRunning(at: minute) == true ? "Jetzt" : "Als Nächstes"
            detail = arrival.map { "Geplant für \(SunArcScale.label($0)) Uhr" } ?? stop?.slot ?? ""
        }
        let visited = plan.stops.filter(\.place.visited).count
        progress = Double(visited) / Double(max(1, plan.stops.count))
    }
}

@Observable final class TageslichtIslandState {
    struct Message: Identifiable {
        let id: UUID
        let text: String
        let identifier: String
    }

    var stop: TageslichtStopSummary?
    var storyPresented = false
    fileprivate var confirmation: Message?

    func confirm(_ text: String, identifier: String = "tageslicht-confirmation") {
        confirmation = Message(id: UUID(), text: text, identifier: identifier)
    }
}

struct TageslichtIsland: View {
    let state: TageslichtIslandState
    let suppressed: Bool
    var showPreview = true
    var showStop = true
    /// Aus: nur die Pille. Meldungen zeigt dann eine zweite Insel an anderer Stelle.
    var showNotices = true
    var allowFixture = false

    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @AccessibilityFocusState private var focused: Bool
    @State private var expanded = false
    @State private var pulse = false
    @State private var sync: TageslichtIslandState.Message?
    @State private var lastChange: UUID?
    @State private var announcedSync: UUID?
    @State private var announcedConfirmation: UUID?
    @State private var demoSyncing = false

    private var message: TageslichtIslandState.Message? {
        suppressed || !showNotices ? nil : (state.confirmation ?? sync)
    }

    private var stop: TageslichtStopSummary? {
        guard let stop = state.stop, showPreview || !stop.preview else { return nil }
        return stop
    }

    private var hasNotice: Bool { message != nil || (!suppressed && pulse) }

    var body: some View {
        VStack(spacing: 0) {
            capsule {
                if hasNotice { notice } else { stopPill }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84), value: message?.id)
        .animation(reduceMotion ? nil : .smooth(duration: 0.26), value: expanded)
        .onChange(of: suppressed) { if suppressed { expanded = false } }
        .onChange(of: stop?.title) { expanded = false }
        .onChange(of: store.syncChange) { _, change in
            if let change, showNotices { receive(change) }
        }
        .task(id: store.syncing || demoSyncing) {
            guard showNotices, store.syncing || demoSyncing else { pulse = false; return }
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            pulse = true
        }
        .task(id: message?.id) {
            guard let message, announcedSync != message.id, announcedConfirmation != message.id else { return }
            if message.id == sync?.id { announcedSync = message.id } else { announcedConfirmation = message.id }
            AccessibilityNotification.Announcement(message.text).post()
        }
        .task(id: focused ? nil : message?.id) {
            guard !focused, let message else { return }
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            dismiss(message)
        }
        #if DEBUG
        .task { if allowFixture { await simulateSyncIfRequested() } }
        #endif
    }

    private func capsule<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous)
        return VStack(spacing: 0, content: content)
            .schrift(.klein.semibold)
            .foregroundStyle(ReiseStil.papier)
            .buttonStyle(.plain)
            .background(ReiseStil.tinte, in: shape)
            .overlay(shape.strokeBorder(ReiseStil.papier.opacity(0.14), lineWidth: 1))
            .stitchElevation(.floating)
            .padding(.horizontal, Stitch.Space.m)
    }

    @ViewBuilder private var stopPill: some View {
        if showStop, !suppressed, let stop { nextStop(stop) }
    }

    @ViewBuilder private var notice: some View {
        if let message {
            Button { dismiss(message) } label: {
                Label(message.text, systemImage: sync?.id == message.id ? "arrow.triangle.2.circlepath" : "checkmark.circle.fill")
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Stitch.Space.m)
                    .padding(.vertical, Stitch.Space.xs)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(message.text)
            .accessibilityHint("Zum Schließen tippen")
            .accessibilityIdentifier(message.identifier)
            .accessibilityFocused($focused)
            .id(message.id)
        } else if !suppressed && pulse {
            #if DEBUG
            if fixture == "step" {
                Button {
                    demoSyncing = false
                    simulateChange()
                } label: { syncingLabel }
                .accessibilityIdentifier("tageslicht-syncing")
            } else { syncingLabel }
            #else
            syncingLabel
            #endif
        }
    }

    private var syncingLabel: some View {
        Label("Abgleich", systemImage: "arrow.triangle.2.circlepath")
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Stitch.Space.m)
            .padding(.vertical, Stitch.Space.xs)
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("tageslicht-syncing")
    }

    private func nextStop(_ stop: TageslichtStopSummary) -> some View {
        Button { expanded.toggle() } label: {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                HStack(spacing: Stitch.Space.xs) {
                    Image(systemName: stop.preview ? "clock" : "location.fill")
                    Text(stop.time).layoutPriority(1)
                    if !expanded && !type.isAccessibilitySize {
                        Text(stop.title).lineLimit(1)
                    }
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }
                if expanded || type.isAccessibilitySize {
                    Text(stop.title).schrift(.text.semibold).fixedSize(horizontal: false, vertical: true)
                }
                if expanded {
                    Text(stop.detail)
                    ProgressView(value: stop.progress).tint(ReiseStil.papier)
                }
            }
            .padding(.horizontal, Stitch.Space.m)
            .padding(.vertical, expanded ? Stitch.Space.s : Stitch.Space.xs)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stop.time), \(stop.title)")
        .accessibilityValue(expanded ? "\(stop.detail), \(Int(stop.progress * 100)) Prozent besucht" : "")
        .accessibilityHint(expanded ? "Zum Einklappen tippen" : "Zum Aufklappen tippen")
        .accessibilityIdentifier("tageslicht-stop")
        .accessibilityAction(.escape) { expanded = false }
    }

    private func receive(_ change: SyncChange) {
        guard change.id != lastChange else { return }
        lastChange = change.id
        sync = .init(id: change.id, text: change.message, identifier: "Abgleich-Insel")
    }

    private func dismiss(_ message: TageslichtIslandState.Message) {
        if state.confirmation?.id == message.id { state.confirmation = nil }
        if sync?.id == message.id { sync = nil }
    }

    #if DEBUG
    private var fixture: String? {
        let environment = ProcessInfo.processInfo.environment
        guard allowFixture, environment["ALBUM_TEST_STORE"]?.hasPrefix("slot-") == true else { return nil }
        return environment["ALBUM_DEMO_SYNC"]
    }

    private func simulateSyncIfRequested() async {
        guard let mode = fixture else { return }
        // Im UI-Test erst nach dem Simulatorstart und dem Tipp des Runners fortfahren.
        if mode == "step" { demoSyncing = true; return }
        guard mode == "1" || mode == "none" else { return }
        do {
            try await Task.sleep(for: .seconds(1))
            demoSyncing = true
            defer { demoSyncing = false }
            try await Task.sleep(for: .seconds(3))
            if mode == "1" { simulateChange() }
        } catch { return }
    }

    private func simulateChange() {
        let original = Place(id: "demo-shared", title: "Karlsbrücke", author: "Luke", franked: true, approvals: ["Luke"])
        var voted = original
        voted.approvals.append("Mia")
        let after = [voted, Place(title: "Café Savoy", author: "Mia"), Place(title: "Strahov", author: "Mia")]
        if let change = SyncChange.between(before: [original], after: after, me: "Luke") { receive(change) }
    }
    #endif
}
