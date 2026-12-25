import SwiftUI

struct TodayFocusCard: View {
    @Environment(AlbumStore.self) private var store
    @Environment(TageslichtIslandState.self) private var island
    @Environment(\.tageslichtPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let plan: TodayPresentation
    let focus: PlanStop?
    let live: Bool
    let previewingTime: Bool
    let open: (Place) -> Void
    @State private var confirmedID: String?

    private var confirmed: PlanStop? {
        guard live, let confirmedID else { return nil }
        return plan.stops.first { $0.id == confirmedID && $0.place.visited }
    }

    var body: some View {
        if let stop = confirmed ?? focus {
            VStack(spacing: 0) {
                photo(stop)
                if live {
                    VisitedTrack(visited: stop.place.visited) {
                        guard confirmedID == nil, store.markVisited(placeID: stop.id, on: plan.day) else { return false }
                        confirmedID = stop.id
                        island.confirm("\(stop.place.title) besucht")
                        return true
                    }
                    .id(stop.id)
                    .padding(12)
                    if let undoID = store.visitUndoID, plan.stops.contains(where: { $0.id == undoID }) {
                        BesuchtRueckgaengig(placeID: undoID)
                            .padding(.bottom, Stitch.Space.xs)
                    }
                }
            }
            .background(palette.card)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .foregroundStyle(palette.ink)
            .task(id: confirmedID) {
                guard confirmedID != nil else { return }
                do { try await Task.sleep(for: .milliseconds(reduceMotion ? 450 : 1100)) } catch { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { confirmedID = nil }
            }
            .onChange(of: live) { confirmedID = nil }
            .onChange(of: plan.day) { confirmedID = nil }
        }
    }

    private func photo(_ stop: PlanStop) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if confirmed == nil {
                Text(live ? (stop.isRunning(at: plan.defaultMinute) ? "Jetzt" : "Als Nächstes") : previewingTime ? "Zeitvorschau" : "Erster Halt")
                    .schrift(.klein.semibold)
                    .padding(.horizontal, Stitch.Space.s)
                    .padding(.vertical, Stitch.Space.xs)
                    .background(.black.opacity(0.52), in: Capsule())
            }
            Spacer(minLength: confirmed == nil ? Stitch.Space.xl : 90)
            Button { open(stop.place) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(stop.place.title)
                        .schrift(.ortGross)
                        .multilineTextAlignment(.leading)
                        .ohneWortbruch(stop.place.title)
                    Text([stop.arrivalMinute.map { SunArcScale.label($0) + " Uhr" } ?? stop.slot.capitalized,
                          stop.durationMinutes.map { "ca. \($0) Min." },
                          stop.walkingMinutes.map { "\($0) Min. zu Fuß" }, stop.note]
                        .compactMap { $0 }.joined(separator: " · "))
                        .schrift(.neben)
                        .multilineTextAlignment(.leading)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("native-next-stop")
            if stop.place.coordinate != nil {
                Button { openWalkingRoute(to: stop.place) } label: {
                    Label("Route starten", systemImage: "location.fill")
                        .schrift(.neben.semibold).padding(.horizontal, 16)
                        .padding(.vertical, Stitch.Space.s)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(.white, in: Capsule())
                        .foregroundStyle(.black)
                }
                .accessibilityIdentifier("native-next-route")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(Stitch.Space.page)
        .frame(maxWidth: .infinity, minHeight: 254, alignment: .bottomLeading)
        .background {
            ZStack {
                ReiseOrtsbild(place: stop.place, root: store.root, width: 900)
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: .black.opacity(0.55), location: 0.44),
                                       .init(color: .black.opacity(0.82), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }.accessibilityHidden(true)
        }
        .overlay(alignment: .topTrailing) {
            if confirmed != nil {
                VisitedStamp()
                    .background { if !reduceMotion { VisitSparkles() } }
                    .padding(14).allowsHitTesting(false)
            }
        }
    }
}

private struct VisitSparkles: View {
    @State private var expanded = false
    var body: some View {
        ZStack {
            ForEach(0..<9) { index in
                Capsule().fill(index.isMultiple(of: 2) ? Color.yellow : Color.white)
                    .frame(width: 3, height: 8)
                    .offset(y: expanded ? -60 : -24)
                    .rotationEffect(.degrees(Double(index) * 40))
            }
        }
        .opacity(expanded ? 0 : 1)
        .onAppear { withAnimation(.easeOut(duration: 0.55)) { expanded = true } }
        .accessibilityHidden(true)
    }
}
