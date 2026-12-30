import SwiftUI

enum IdeaChoice: String {
    case yes = "Dafür", no = "Dagegen", later = "Später"

    static func direction(_ drag: CGSize) -> Self? {
        let x = drag.width, y = drag.height
        if abs(x) >= 24, abs(x) > abs(y) * 1.5 { return x > 0 ? .yes : .no }
        if y <= -24, -y > abs(x) * 1.5 { return .later }
        return nil
    }

    func distance(_ drag: CGSize) -> CGFloat {
        switch self {
        case .yes: drag.width
        case .no: -drag.width
        case .later: -drag.height
        }
    }

    func commits(_ drag: CGSize, predicted: CGSize) -> Bool {
        guard Self.direction(drag) == self, Self.direction(predicted) == self else { return false }
        let actual = distance(drag)
        return actual >= 90 || (actual >= 45 && distance(predicted) >= 130)
    }

    func offset(_ distance: CGFloat) -> CGSize {
        switch self {
        case .yes: CGSize(width: distance, height: 0)
        case .no: CGSize(width: -distance, height: 0)
        case .later: CGSize(width: 0, height: -distance)
        }
    }
}

private extension IdeaChoice {
    /// Fläche des Stempels je Richtung; alle drei tragen weiße Schrift mit mindestens 6:1 Kontrast.
    var stampColor: Color {
        switch self {
        case .yes: Color(red: 0.05, green: 0.40, blue: 0.24)
        case .no: Color(red: 0.66, green: 0.13, blue: 0.13)
        case .later: Color(red: 0.24, green: 0.21, blue: 0.56)
        }
    }
}

struct IdeaDecision {
    let id: String
    let choice: IdeaChoice
    let voter: String
    let approved: Bool
    let rejected: Bool
    let clearedDeferred: Bool
    let match: String?

    enum Failure: LocalizedError {
        case expired, save
        var errorDescription: String? {
            switch self {
            case .expired: "Die Idee oder deine Stimme hat sich inzwischen geändert. Bitte prüfe die Liste."
            case .save: "Die Entscheidung konnte nicht gespeichert werden. Versuche es erneut."
            }
        }
    }

    static func matchTitle(approvals: [String], passedBy: [String], voter: String) -> String? {
        func key(_ name: String) -> String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let names = Set(approvals.map(key)).subtracting(passedBy.map(key)).subtracting(["", "wir"])
        guard names.contains(key(voter)), names.count >= 2 else { return nil }
        return names.count == 2 && !names.contains("ich") ? "Ihr seid beide dafür" : "Gemeinsam dafür"
    }

    @MainActor static func apply(_ choice: IdeaChoice, to id: String, in store: AlbumStore) throws -> Self {
        guard !store.loadFailed, let place = store.places.first(where: { $0.id == id }) else { throw Failure.expired }
        let me = store.me
        let approved = place.approvals.contains(me)
        let rejected = place.passedBy.contains(me)
        var match: String?
        if choice != .later {
            let changed = store.decided(place, approve: choice == .yes)
            guard changed != place else { throw Failure.expired }
            guard store.upsert(changed) else { throw Failure.save }
            if choice == .yes, !approved, store.isShared,
               let saved = store.places.first(where: { $0.id == id }) {
                match = matchTitle(approvals: saved.approvals, passedBy: saved.passedBy, voter: me)
            }
        }
        return Self(id: id, choice: choice, voter: me, approved: approved, rejected: rejected,
                    clearedDeferred: choice == .yes && place.deferred, match: match)
    }

    @MainActor func undo(in store: AlbumStore) throws {
        guard !store.loadFailed, store.me == voter, var place = store.places.first(where: { $0.id == id }) else { throw Failure.expired }
        if choice == .later {
            guard store.isOpenForMe(place) else { throw Failure.expired }
            return
        }
        guard place.approvals.contains(voter) == (choice == .yes),
              place.passedBy.contains(voter) == (choice == .no) else { throw Failure.expired }
        place.approvals.removeAll { $0 == voter }
        place.passedBy.removeAll { $0 == voter }
        if approved { place.approvals.append(voter) }
        if rejected { place.passedBy.append(voter) }
        if clearedDeferred { place.deferred = true }
        guard store.upsert(place) else { throw Failure.save }
    }
}

/// Prüft die Richtung beim Ansetzen. So bleibt der erste Zug zum Lesen beim ScrollView,
/// während ein neuer Zug am Kartenende die Idee für später zurücklegt.
@available(iOS 18.0, *)
private struct PosterPan: UIGestureRecognizerRepresentable {
    let canReadMore: Bool
    var isAccessibilitySize = false
    let changed: (CGSize, CGSize) -> Void
    let ended: (CGSize, CGSize) -> Void
    let cancel: () -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var canReadMore = true
        var isAccessibilitySize = false

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            if let window = pan.view?.window, window.bounds.width > 56 {
                let x = pan.location(in: window).x
                if x < 28 || x > window.bounds.width - 28 { return false }
            }
            let v = pan.velocity(in: nil)
            let horizontal = abs(v.x) > abs(v.y) * (isAccessibilitySize ? 2.2 : 1.8) && abs(v.x) > 35
            let upward = !canReadMore && -v.y > abs(v.x) * 1.8 && -v.y > 30
            return horizontal || upward
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let scroll = other.view as? UIScrollView else { return false }
            return other === scroll.panGestureRecognizer
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        context.coordinator.canReadMore = canReadMore
        context.coordinator.isAccessibilitySize = isAccessibilitySize
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.canReadMore = canReadMore
        context.coordinator.isAccessibilitySize = isAccessibilitySize
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let p = recognizer.translation(in: nil)
        let v = recognizer.velocity(in: nil)
        let delta = CGSize(width: p.x, height: p.y)
        let predicted = CGSize(width: p.x + 0.18 * v.x, height: p.y + 0.18 * v.y)
        switch recognizer.state {
        case .began, .changed: changed(delta, predicted)
        case .ended: ended(delta, predicted)
        case .failed, .cancelled: cancel()
        default: break
        }
    }
}

struct TageslichtIdeaDeck: View {
    let cards: [Place]
    let seen: Int
    let total: Int
    let height: CGFloat
    let remainingLabel: String
    let canReadMore: Bool
    @Binding var sheet: NativeSheet?
    @Binding var returning: IdeaDecision?
    let decide: (Place, IdeaChoice) -> Bool
    @Environment(AlbumStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Der Stapel zeigt nur beim allerersten Mal mit einem kurzen Ruck, dass er sich ziehen lässt.
    @AppStorage("album.ideaStackNudged") private var nudged = false
    @State private var nudge: CGFloat = 0
    @State private var entry = CGSize.zero
    @Environment(\.dynamicTypeSize) private var type
    @AccessibilityFocusState private var focused: Bool
    @State private var exit: Exit?
    @State private var leaving = false
    @GestureState private var trackingDrag = false
    @State private var drag = DragState()
    @State private var deckY: CGFloat = 0

    private struct Exit {
        let place: Place
        let position: Int
        let choice: IdeaChoice
        let start: CGSize
        let distance: CGFloat
    }

    private struct DragState {
        var id: String?
        var startY: CGFloat = 0
        var choice: IdeaChoice?
        var delta = CGSize.zero
        var armed = false
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                ForEach(cards.reversed()) { place in
                    let depth = cards.firstIndex { $0.id == place.id } ?? 0
                    if depth == 0 {
                        front(place)
                    } else {
                        let shift = CGFloat(depth) - progress
                        IdeaPoster(place: place, position: seen + depth + 1, total: total, height: height, store: store,
                                   showsText: moving)
                            .frame(height: height, alignment: .top)
                            .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .circular))
                            .scaleEffect(1 - shift * 0.04)
                            .offset(y: 12 * shift)
                            .brightness(-0.12 * shift)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                }
                if let exit {
                    IdeaPoster(place: exit.place, position: exit.position, total: total, height: height, store: store)
                        .overlay { stamp(exit.choice) }
                        .rotationEffect(.degrees(leaving ? Double(exit.choice.offset(15).width) : Double(exit.start.width / 18)))
                        .offset(leaving ? exit.choice.offset(exit.distance) : exit.start)
                        .opacity(leaving ? 0 : 1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .onAppear {
                            withAnimation(.easeOut(duration: 0.23)) { leaving = true } completion: {
                                self.exit = nil
                                leaving = false
                            }
                        }
                }
            }
            .mask { Rectangle().padding(.horizontal, -120) }
            if !cards.isEmpty {
                // Ein Layout, das nur die Richtung wechselt: So bleiben es beim Vergrößern dieselben Knöpfe.
                let stacked = type.isAccessibilitySize
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
                    : AnyLayout(HStackLayout(spacing: Stitch.Space.xs))
                layout {
                    hint(.no) { Label("Dagegen", systemImage: "arrow.left") }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    hint(.later) { Label("Später", systemImage: "arrow.up") }
                        .fixedSize()
                        .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
                    hint(.yes) { HStack { Text("Dafür"); Image(systemName: "arrow.right") } }
                        .frame(maxWidth: .infinity, alignment: stacked ? .leading : .trailing)
                }
                .lineLimit(1)
                .schrift(.klein)
                .buttonStyle(.plain)
                .foregroundStyle(ReiseStil.sekundaer)
                .padding(.horizontal, 4)
                .padding(.top, Stitch.Space.xs)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { deckY = $0 }
        .onChange(of: cards.first?.id) { _, _ in
            drag = DragState()
            focused = true
        }
        .onChange(of: returning?.id, initial: true) { _, _ in flyBack() }
        .task(id: cards.first?.id) { await showDraggability() }
        .onChange(of: trackingDrag) { _, tracking in
            if !tracking, drag.id != nil { resetDrag() }
        }
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .sensoryFeedback(.selection, trigger: drag.armed) { _, armed in armed }
        .sensoryFeedback(.impact(weight: .medium), trigger: exit?.place.id) { _, current in current != nil }
    }

    /// Solange sich vorne etwas bewegt, wird die nächste Karte sichtbar und braucht ihren Text.
    private var moving: Bool { drag.id != nil || exit != nil || entry != .zero || nudge != 0 }

    private var progress: CGFloat {
        guard !reduceMotion, let choice = drag.choice else { return 0 }
        return min(1, max(0, choice.distance(drag.delta) / 90))
    }

    /// Beim Ziehen tritt die Richtung hervor, die anderen beiden treten zurück. Tippen stimmt genauso ab.
    private func hint<Content: View>(_ choice: IdeaChoice, @ViewBuilder label: () -> Content) -> some View {
        let active = drag.choice
        let spoken = switch choice {
        case .yes: "Dafür stimmen"
        case .no: "Dagegen stimmen"
        case .later: "Später entscheiden"
        }
        return Button {
            guard drag.id == nil, let place = cards.first else { return }
            commit(choice, place)
        } label: {
            label()
                .frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch)
                .contentShape(Rectangle())
        }
            .accessibilityLabel(spoken)
            .foregroundStyle(active == choice ? ReiseStil.tinte : ReiseStil.sekundaer)
            .scaleEffect(active == choice ? 1 + 0.15 * progress : 1)
            .opacity(active == nil || active == choice ? 1 : 0.35)
    }

    private func showDraggability() async {
        guard !nudged, !reduceMotion, !voiceOver, !cards.isEmpty else { return }
        do { try await Task.sleep(for: .milliseconds(700)) } catch { return }
        guard drag.id == nil else { return }
        nudged = true
        withAnimation(.easeOut(duration: 0.22)) { nudge = 28 }
        try? await Task.sleep(for: .milliseconds(220))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { nudge = 0 }
    }

    /// Die zurückgenommene Karte kommt aus der Richtung zurück, in die sie geflogen ist.
    private func flyBack() {
        guard let last = returning, cards.first?.id == last.id else { return }
        returning = nil
        guard !reduceMotion else { return }
        entry = last.choice.offset(520)
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { entry = .zero }
        }
    }

    @ViewBuilder private func front(_ place: Place) -> some View {
        let card = NativeIdeaStackCard(place: place, position: seen + 1, total: total, height: height,
                            remainingLabel: remainingLabel, store: store, sheet: $sheet,
                            vote: { commit($0, place) }) {
            guard drag.id == nil else { return }
            sheet = .detail(place.id)
        }
        .accessibilityFocused($focused)
        .overlay {
            if let choice = drag.choice, drag.id == place.id {
                stamp(choice).opacity(reduceMotion ? 1 : min(1, progress * 1.6))
            }
        }
        .rotationEffect(.degrees(reduceMotion ? 0 : Double((drag.delta.width + nudge + entry.width) / 18)), anchor: .bottom)
        .offset(reduceMotion ? .zero : CGSize(width: drag.delta.width + nudge + entry.width,
                                              height: drag.delta.height + entry.height))
        if canReadMore || type.isAccessibilitySize || height < 375 {
            if #available(iOS 18.0, *) {
                card.gesture(PosterPan(canReadMore: canReadMore, isAccessibilitySize: type.isAccessibilitySize,
                                       changed: { updateDrag(place, $0, $1) },
                                       ended: { endDrag(place, $0, $1) }, cancel: resetDrag))
            } else {
                card.simultaneousGesture(throwGesture(place, minimumDistance: 24))
            }
        } else {
            card.highPriorityGesture(throwGesture(place))
        }
    }

    private func stamp(_ choice: IdeaChoice) -> some View {
        Text(choice.rawValue.uppercased())
            .schrift(.titel)
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(choice.stampColor, in: Capsule())
            .overlay(Capsule().stroke(.white, lineWidth: 2))
            .rotationEffect(.degrees(reduceMotion ? 0 : -9))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func resetDrag() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82)) {
            drag = DragState()
        }
    }

    private func throwGesture(_ place: Place, minimumDistance: CGFloat = 5) -> some Gesture {
        // Bei überlangen Karten muss der Scrollbereich den vertikalen Zug zuerst erkennen.
        DragGesture(minimumDistance: minimumDistance, coordinateSpace: .global)
            .updating($trackingDrag) { _, tracking, _ in tracking = true }
            .onChanged { value in
                let screenWidth = UIApplication.shared.connectedScenes
                    .compactMap { ($0 as? UIWindowScene)?.keyWindow?.bounds.width }
                    .first ?? 0
                if drag.id == nil, screenWidth > 56,
                   (value.startLocation.x < 28 || value.startLocation.x > screenWidth - 28) {
                    return
                }
                updateDrag(place, value.translation, value.predictedEndTranslation)
            }
            .onEnded { value in
                guard drag.id == place.id else { return }
                endDrag(place, value.translation, value.predictedEndTranslation)
            }
    }

    private func updateDrag(_ place: Place, _ delta: CGSize, _ predicted: CGSize) {
        if drag.id == nil {
            guard max(abs(delta.width), abs(delta.height)) >= 24 else { return }
            drag.id = place.id
            drag.startY = deckY
            let direction = IdeaChoice.direction(delta)
            // Ein Wisch nach oben scrollt zuerst bis zum Ende der Karte.
            drag.choice = direction == .later && canReadMore ? nil : direction
        }
        if abs(deckY - drag.startY) > 14 {
            drag.choice = nil
            drag.delta = .zero
            drag.armed = false
        }
        guard let choice = drag.choice else { return }
        drag.delta = choice.offset(max(0, choice.distance(delta)))
        drag.armed = choice.commits(delta, predicted: predicted)
    }

    private func endDrag(_ place: Place, _ delta: CGSize, _ predicted: CGSize) {
        guard drag.id == place.id, abs(deckY - drag.startY) <= 14, let choice = drag.choice,
              choice.commits(delta, predicted: predicted) else {
            resetDrag()
            return
        }
        let offset = drag.delta
        drag = DragState()
        commit(choice, place, start: offset, projection: choice.distance(predicted))
    }

    private func commit(_ choice: IdeaChoice, _ place: Place, start: CGSize = .zero, projection: CGFloat = 0) {
        guard cards.first?.id == place.id, decide(place, choice) else { return }
        guard !reduceMotion, exit == nil else { return }
        exit = Exit(place: place, position: seen + 1, choice: choice, start: start, distance: min(1200, max(520, projection)))
    }
}

private struct IdeaPill: ViewModifier {
    func body(content: Content) -> some View {
        content
            .schrift(.klein)
            .foregroundStyle(.white)
            .frame(minHeight: 33)
            .background(Color(red: 0.094, green: 0.082, blue: 0.2).opacity(0.69), in: RoundedRectangle(cornerRadius: Stitch.Radius.small))
            .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.small).strokeBorder(.white.opacity(0.14)))
    }
}

struct IdeaCounter: View {
    let position: Int
    let total: Int

    var body: some View {
        Text("\(position) von \(total)").monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .modifier(IdeaPill())
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

struct IdeaPoster: View {
    let place: Place
    let position: Int
    let total: Int
    let height: CGFloat
    let store: AlbumStore
    var interactiveCounter = false
    /// Karten hinter der vordersten zeigen in Ruhe nur ihr Bild. Unsichtbarer Text ist nichts für Bedienungshilfen.
    var showsText = true
    @Environment(\.dynamicTypeSize) private var type

    private var author: String {
        let name = place.author.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty || name.lowercased() == "wir" { return "uns" }
        return name.localizedCaseInsensitiveCompare(store.me) == .orderedSame ? "dir" : name
    }

    private var initial: String {
        let name = author == "dir" ? store.me : author
        return String(name.prefix(1)).uppercased()
    }

    private var metadata: String {
        guard let day = place.plannedDate,
              let stop = store.stops(for: day).first(where: { $0.id == place.id }),
              let minute = stop.arrivalMinute else { return place.category }
        return [place.category.nilIfEmpty, SunArcScale.label(minute)].compactMap { $0 }.joined(separator: " · ")
    }

    private var note: String? { place.note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty }

    private var votes: (text: String, approvals: Int, members: Int) {
        let meKey = store.me.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let companions = ReiseInitialen.companions(store.data.trip.travelers ?? [], me: store.me)
        let count = companions.count + 1
        let declined = Set(place.passedBy.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
            .subtracting(["wir", ""])
        var seen = declined.union(["wir", ""])
        let names = place.approvals.compactMap { person -> String? in
            let name = person.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = name.lowercased()
            if key == "ich" || key == "du" {
                return seen.insert(meKey).inserted ? name : nil
            }
            return seen.insert(key).inserted ? name : nil
        }
        let text: String
        switch names.count {
        case 0: text = declined.isEmpty ? "Noch keine Stimmen" : "\(declined.count) dagegen"
        case 1: text = "\(names[0]) ist dafür"
        case 2: text = "\(names[0]) und \(names[1]) sind dafür"
        default: text = "\(names.count) sind dafür"
        }
        return (text, names.count, count)
    }

    var spokenLabel: String {
        [place.title, metadata.nilIfEmpty, "Von \(author)", note, votes.text].compactMap { $0 }.joined(separator: ", ")
    }

    private var caption: some View {
        let status = votes
        return VStack(alignment: .leading, spacing: 0) {
            if !metadata.isEmpty {
                Text(metadata)
                    .schrift(.klein)
                    .foregroundStyle(.white.opacity(0.9)).lineLimit(2)
            }
            Text(place.title)
                .schrift(height < 300 ? .ort : .ortGross)
                .lineLimit(type.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(0.78)
                .padding(.top, 6)
            if let note {
                Text("„\(note)“")
                    .schrift(.neben)
                    .lineSpacing(3).lineLimit(type.isAccessibilitySize ? nil : 3)
                    .padding(.top, 9)
            }
            Rectangle().fill(.white.opacity(0.31)).frame(height: 1)
                .padding(.top, 16).padding(.bottom, 13)
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                if (1...8).contains(status.members) {
                    HStack(spacing: 7) {
                        ForEach(0..<status.members, id: \.self) { i in
                            Capsule()
                                .fill(i < status.approvals ? Color(red: 0.60, green: 0.875, blue: 0.79) : Color.white.opacity(0.27))
                                .frame(height: 4)
                        }
                    }
                    .frame(width: min(112, CGFloat(status.members * 31 - 7)))
                }
                Text(status.text)
                    .schrift(.neben)
                    .foregroundStyle(Color(red: 0.89, green: 0.87, blue: 0.91))
                    .lineLimit(type.isAccessibilitySize ? nil : 2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Stitch.Space.page).padding(.bottom, Stitch.Space.page)
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsText {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Text(initial).schrift(.klein.semibold).dynamicTypeSize(...DynamicTypeSize.xLarge)
                            .foregroundStyle(Color(white: 0.09))
                            .frame(width: 24, height: 24)
                            .background(Color(red: 0.90, green: 0.85, blue: 0.80), in: Circle())
                        Text("Von \(author)").lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.leading, 5).padding(.trailing, 11)
                    .padding(.vertical, 5)
                    .modifier(IdeaPill())
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    Spacer(minLength: 0)
                    // Im Stapel liegt der Zähler als eigene Ebene darüber, hier hält er nur den Platz frei.
                    if interactiveCounter {
                        IdeaCounter(position: position, total: total).hidden().layoutPriority(1)
                    } else {
                        IdeaCounter(position: position, total: total).layoutPriority(1)
                    }
                }
                .frame(minHeight: 44)
                .padding(.horizontal, 15)
                .padding(.top, 10)
                Spacer(minLength: height < 300 ? 12 : type.isAccessibilitySize ? 72 : 105)
                caption
                    .background {
                        if type.isAccessibilitySize || height < 455 {
                            let ink = Color(red: 0.05, green: 0.05, blue: 0.14)
                            VStack(spacing: 0) {
                                LinearGradient(colors: [.clear, ink.opacity(0.68)], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 44)
                                LinearGradient(colors: [ink.opacity(0.68), ink.opacity(0.86)], startPoint: .top, endPoint: .bottom)
                            }
                            .padding(.top, -44)
                        }
                    }
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: height, alignment: .bottomLeading)
        .background {
            StudioArtwork(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName,
                          variant: store.motivIndex(for: place))
                .overlay {
                    if case .uploaded(let photo) = place.image, photo.generatedSource == nil {
                        AlbumPhoto(asset: .uploaded(photo), root: store.root, thumbnailWidth: 1000, showsPlaceholder: false)
                    }
                }
                .overlay {
                    let navy = Color(red: 0.051, green: 0.055, blue: 0.14)
                    LinearGradient(stops: [
                        .init(color: .clear, location: type.isAccessibilitySize ? 0.28 : 0.38),
                        .init(color: navy.opacity(type.isAccessibilitySize ? 0.72 : 0.64), location: type.isAccessibilitySize ? 0.56 : 0.61),
                        .init(color: navy.opacity(0.96), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .circular))
        .contentShape(Rectangle())
    }
}

struct IdeaMatch: Identifiable {
    let id: String
    let title: String
}

struct IdeaMatchView: View {
    let result: IdeaMatch
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var choosing = false
    @State private var appeared = false

    private var place: Place? { store.places.first { $0.id == result.id } }

    private var canPlan: Bool { !store.tripCalendar.days.isEmpty && place?.plannedDate == nil && place != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                if let place {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Stitch.Stamp.rose)
                        .scaleEffect(appeared || reduceMotion ? 1 : 0.4)
                        .rotationEffect(.degrees(appeared || reduceMotion ? 0 : -18))
                        .background { if appeared && !reduceMotion { VisitSparkles() } }
                        .padding(.bottom, Stitch.Space.xs)
                        .accessibilityHidden(true)
                    Text(result.title).schrift(.text.semibold)
                        .accessibilityIdentifier("native-idea-match-title")
                    Text(place.title)
                        .schrift(.ortGross)
                        .ohneWortbruch(place.title)
                        .accessibilityAddTraits(.isHeader)
                } else { Text("Die Idee ist nicht mehr verfügbar.").schrift(.text) }
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Stitch.Space.page)
            .padding(.top, Stitch.Space.xxl)
            .padding(.bottom, Stitch.Space.m)
        }
        .defaultScrollAnchor(.bottom)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Stitch.Space.xs) {
                if canPlan {
                    Button("Weiter") { dismiss() }
                        .buttonStyle(TextActionButton(tint: .white))
                        .accessibilityIdentifier("native-match-close")
                    Button("Tag auswählen") { choosing = true }
                        .buttonStyle(StitchButton(primary: true))
                        .accessibilityIdentifier("native-match-day")
                } else {
                    Button("Weiter") { dismiss() }
                        .buttonStyle(StitchButton(primary: true))
                        .accessibilityIdentifier("native-match-close")
                }
            }
            // Auf dem dunklen Foto ist die Hauptaktion in beiden Modi hell.
            .environment(\.colorScheme, .dark)
            .padding(.horizontal, Stitch.Space.page)
            .padding(.bottom, Stitch.Space.s)
        }
        .background {
            ZStack {
                StudioArtwork.night
                if let place {
                    ReiseOrtsbild(place: place, root: store.root, width: 1000)
                    LinearGradient(stops: [
                        .init(color: StudioArtwork.night.opacity(type.isAccessibilitySize ? 0.6 : 0.1), location: 0),
                        .init(color: StudioArtwork.night.opacity(type.isAccessibilitySize ? 0.8 : 0.62), location: 0.55),
                        .init(color: StudioArtwork.night.opacity(0.96), location: 0.85)
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .sensoryFeedback(.success, trigger: appeared) { _, new in new }
        .onAppear { withAnimation(reduceMotion ? nil : .spring(duration: 0.48)) { appeared = true } }
        .sheet(isPresented: $choosing, onDismiss: { dismiss() }) {
            if let place {
                DayChoiceSheet(place: place, store: store) { choosing = false }
            } else {
                Button("Schließen") { choosing = false }
            }
        }
    }
}
