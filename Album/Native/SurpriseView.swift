import SwiftUI

/// Kleiner Einstieg in der Reisebibliothek. Die neue Reise entsteht erst, wenn das Blatt geschlossen ist,
/// damit sich nicht zwei Blätter überlagern.
struct SurpriseLink: View {
    @Environment(TripLibrary.self) private var library
    @State private var presented = false
    @State private var chosen: TrendCity?

    var body: some View {
        if let catalog = TrendCatalog.current {
            Button("Noch kein Ziel? Finde eine Stadt") { presented = true }
                .buttonStyle(TextActionButton())
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("library-surprise")
                .sheet(isPresented: $presented, onDismiss: start) {
                    SurpriseView(cities: catalog.cities) { city in
                        chosen = city
                        presented = false
                    }
                }
        }
    }

    private func start() {
        guard let city = chosen else { return }
        chosen = nil
        library.startSurpriseTrip(to: city)
    }
}

/// Erst die Stimmung, dann Städte als Wischkarten, am Ende „Los nach …“.
struct SurpriseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let cities: [TrendCity]
    let onGo: (TrendCity) -> Void
    @State private var moods: Set<SurpriseMood> = []
    @State private var deck: SurpriseDeck?
    @State private var picked: String?
    @State private var drag: CGFloat = 0
    @State private var flying = false
    @GestureState private var trackingDrag = false
    @AccessibilityFocusState private var cardFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let deck {
                    if let current = deck.current {
                        swiping(current, in: deck)
                    } else {
                        result(deck)
                    }
                } else {
                    moodChoice
                }
            }
            .festeAktion { actions }
            .background(ReiseStil.papier.ignoresSafeArea())
            .foregroundStyle(ReiseStil.tinte)
            .blattKopf("Überraschung", closeIdentifier: "surprise-close", onClose: { dismiss() })
            .toolbar {
                if deck != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Stimmung", systemImage: "slider.horizontal.3") { restart(keepingDeck: false) }
                            .disabled(flying)
                            .accessibilityLabel("Zurück zur Stimmung")
                            .accessibilityIdentifier("surprise-back")
                    }
                }
            }
        }
        // Ein Zug nach unten soll die Antworten nicht aus Versehen verwerfen.
        .interactiveDismissDisabled(deck?.answers.isEmpty == false)
        .sensoryFeedback(.impact(weight: .medium), trigger: deck?.position ?? 0)
    }

    // MARK: Stimmung

    private var moodChoice: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.m) {
                VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                    Text("Worauf hast du Lust?")
                        .schrift(.ortGross)
                        .accessibilityAddTraits(.isHeader)
                    Text("Wähle eins oder mehreres. Städte mit dem größten Anteil solcher Orte kommen zuerst.")
                        .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                }
                .fixedSize(horizontal: false, vertical: true)
                ForEach(SurpriseMood.allCases) { mood in
                    moodRow(mood)
                }
            }
            .padding(Stitch.Space.page)
        }
    }

    private func moodRow(_ mood: SurpriseMood) -> some View {
        let selected = moods.contains(mood)
        return Button {
            Haptik.auswahl()
            withAnimation(reduceMotion ? nil : Stitch.Motion.press) { moods.formSymmetricDifference([mood]) }
        } label: {
            HStack(spacing: Stitch.Space.s) {
                // Bei großer Schrift braucht der Text die ganze Zeile, sonst bricht er mitten im Wort.
                if !type.isAccessibilitySize {
                    Image(systemName: mood.symbol).font(.body.weight(.semibold))
                        .frame(width: Stitch.Size.touch)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(mood.title).schrift(.text.semibold).ohneWortbruch(mood.title)
                    Text(mood.hint).schrift(.klein)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(selected ? ReiseStil.papier : ReiseStil.tinte)
            .padding(Stitch.Space.s)
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.button)
            .background(selected ? ReiseStil.tinte : Stitch.card,
                        in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(KartenDruck())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("surprise-mood-\(mood.rawValue)")
    }

    // MARK: Wischkarten

    private func swiping(_ current: SurpriseSuggestion, in deck: SurpriseDeck) -> some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                let height = max(0, geo.size.height - Stitch.Space.l)
                ScrollView {
                    ZStack(alignment: .top) {
                        if let upcoming = deck.upcoming {
                            StudioArtwork(destination: upcoming.city.name, variant: 1, portrait: true)
                                .frame(height: height)
                                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
                                .brightness(-0.12)
                                .scaleEffect(0.96)
                                .offset(y: 12)
                        }
                        front(current, position: deck.position + 1, total: deck.cards.count, height: height)
                    }
                    .padding(.horizontal, Stitch.Space.page)
                    .padding(.top, Stitch.Space.xs)
                    .padding(.bottom, Stitch.Space.m)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                // Jede Stadt beginnt oben, auch wenn man bei großer Schrift gescrollt hat.
                .id(current.id)
            }
            // Wer nicht wischen kann oder mag, tippt.
            HStack {
                Button { decide(false) } label: {
                    HStack(spacing: Stitch.Space.xs) { Image(systemName: "arrow.left"); Text("Nein") }
                        .padding(.trailing, Stitch.Space.m)
                        .frame(minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Nein")
                .accessibilityIdentifier("surprise-no")
                Spacer(minLength: Stitch.Space.m)
                Button { decide(true) } label: {
                    HStack(spacing: Stitch.Space.xs) { Text("Ja"); Image(systemName: "arrow.right") }
                        .padding(.leading, Stitch.Space.m)
                        .frame(minHeight: Stitch.Size.touch)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Ja")
                .accessibilityIdentifier("surprise-yes")
            }
            .buttonStyle(.plain)
            .disabled(flying)
            .schrift(.neben.semibold)
            .foregroundStyle(ReiseStil.tinte)
            .padding(.horizontal, Stitch.Space.page)
            .overlay(alignment: .top) {
                if type.isAccessibilitySize { WeicherRand(color: ReiseStil.papier).offset(y: -24) }
            }
            // Der weiche Rand der festen Aktionen beginnt 24 pt darüber und soll die Zeile nicht verblassen lassen.
            .padding(.bottom, Stitch.Space.l)
        }
        .onChange(of: trackingDrag) { _, tracking in
            if !tracking, !flying, drag != 0 { snapBack() }
        }
        .onChange(of: current.id) { _, _ in cardFocused = true }
    }

    private func front(_ suggestion: SurpriseSuggestion, position: Int, total: Int, height: CGFloat) -> some View {
        SurpriseCard(suggestion: suggestion, position: position, total: total, height: height)
            .overlay {
                if drag != 0 {
                    stamp(drag > 0 ? "JA" : "NEIN")
                        .opacity(reduceMotion ? 1 : min(1, Double(abs(drag)) / 90))
                }
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : Double(drag / 18)), anchor: .bottom)
            .offset(x: reduceMotion ? 0 : drag)
            .contentShape(Rectangle())
            .simultaneousGesture(swipe)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(suggestion.city.name), \(suggestion.city.country). \(suggestion.reason) Zum Beispiel \(suggestion.examples).")
            .accessibilityValue("\(position) von \(total)")
            .accessibilityHint("Ja oder Nein über die Aktionen wählen")
            .accessibilityFocused($cardFocused)
            .accessibilityAction(named: "Ja") { decide(true) }
            .accessibilityAction(named: "Nein") { decide(false) }
            .accessibilityIdentifier("surprise-card-\(suggestion.id)")
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .updating($trackingDrag) { _, tracking, _ in tracking = true }
            .onChanged { value in
                // Nur ein waagerechter Ansatz bewegt die Karte, senkrecht bleibt zum Lesen.
                let choice = IdeaChoice.direction(value.translation)
                guard !flying, drag != 0 || choice == .yes || choice == .no else { return }
                drag = value.translation.width
            }
            .onEnded { value in
                guard !flying, drag != 0 else { return }
                let choice = IdeaChoice.direction(value.translation)
                if let choice, choice != .later,
                   choice.commits(value.translation, predicted: value.predictedEndTranslation) {
                    decide(choice == .yes)
                } else {
                    snapBack()
                }
            }
    }

    private func stamp(_ text: String) -> some View {
        Text(text)
            .font(.title2.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(.black.opacity(0.75), in: Capsule())
            .overlay(Capsule().stroke(.white, lineWidth: 2))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func snapBack() {
        withAnimation(reduceMotion ? nil : Stitch.Motion.decisionReturn) { drag = 0 }
    }

    private func decide(_ yes: Bool) {
        guard !flying, deck?.current != nil else { return }
        guard !reduceMotion else {
            apply(yes)
            return
        }
        flying = true
        withAnimation(.easeOut(duration: 0.22)) {
            drag = yes ? 600 : -600
        } completion: {
            apply(yes)
            flying = false
        }
    }

    private func apply(_ yes: Bool) {
        drag = 0
        // Ein früher ausgewähltes Ziel weicht dem neuen Ja.
        if yes { picked = nil }
        deck?.answer(yes)
    }

    // MARK: Ergebnis

    private func result(_ deck: SurpriseDeck) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.m) {
                if deck.liked.isEmpty {
                    EmptyStateCard(symbol: "map", title: "Noch nichts dabei",
                                   message: "Sieh dir die Städte noch einmal an oder wähle eine andere Stimmung.")
                } else {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        Text("Deine Auswahl")
                            .schrift(.ortGross)
                            .accessibilityAddTraits(.isHeader)
                        Text("Tippe auf die Stadt, in die es gehen soll.")
                            .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    ForEach(deck.liked) { suggestion in
                        likedRow(suggestion, selected: suggestion.id == deck.destination(picked: picked)?.id)
                    }
                }
            }
            .padding(Stitch.Space.page)
        }
    }

    private func likedRow(_ suggestion: SurpriseSuggestion, selected: Bool) -> some View {
        Button { picked = suggestion.id } label: {
            let layout = type.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.s))
                : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
            layout {
                StudioArtwork(destination: suggestion.city.name, variant: 1)
                    .frame(width: 64, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(suggestion.city.name).schrift(.ort)
                    Text(suggestion.reason).schrift(.klein).foregroundStyle(ReiseStil.sekundaer)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .accessibilityHidden(true)
            }
            .stitchCard(.pinned, padding: Stitch.Space.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("surprise-pick-\(suggestion.id)")
    }

    // MARK: Aktionen

    @ViewBuilder private var actions: some View {
        if let deck {
            // Rückgängig und Ziel behalten ihren Platz, damit die Karte beim Wischen nicht springt.
            // Vor der ersten Antwort steht dort der Hinweis.
            Button("Rückgängig") { restart(keepingDeck: true) }
                .buttonStyle(TextActionButton())
                .disabled(flying || deck.answers.isEmpty)
                .opacity(deck.answers.isEmpty ? 0 : 1)
                .accessibilityHidden(deck.answers.isEmpty)
                .accessibilityIdentifier("surprise-undo")
                .frame(maxWidth: .infinity)
                .overlay {
                    // Bei großer Schrift bräuchte der Satz mehrere Zeilen, dort genügt der leere Knopf darunter.
                    if deck.answers.isEmpty, !type.isAccessibilitySize { likeHint }
                }
            if let target = deck.destination(picked: picked) {
                Button("Los nach \(target.city.name)") { onGo(target.city) }
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(flying)
                    .accessibilityIdentifier("surprise-go")
            } else if deck.current == nil {
                Button("Noch einmal ansehen") { self.deck = SurpriseDeck(cards: deck.cards) }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("surprise-again")
            } else {
                Button("Los nach …") {}
                    .buttonStyle(StitchButton(primary: true))
                    .disabled(true)
                    .accessibilityHidden(true)
            }
        } else {
            Button("Städte zeigen") {
                deck = SurpriseDeck(cards: SurpriseRanking.suggestions(for: moods, in: cities))
            }
            .buttonStyle(StitchButton(primary: true))
            .disabled(moods.isEmpty)
            .accessibilityIdentifier("surprise-show")
        }
    }

    private var likeHint: some View {
        Text("Mit Ja merkst du dir eine Stadt.")
            .schrift(.neben).foregroundStyle(ReiseStil.sekundaer)
            .multilineTextAlignment(.center)
    }

    /// Nimmt die letzte Antwort zurück oder führt zur Stimmung zurück.
    private func restart(keepingDeck: Bool) {
        drag = 0
        if keepingDeck {
            deck?.undo()
        } else {
            deck = nil
            picked = nil
        }
    }
}

/// Eine Stadt im Stapel: Ortsillustration, Name und warum sie passt.
private struct SurpriseCard: View {
    @Environment(\.dynamicTypeSize) private var type
    let suggestion: SurpriseSuggestion
    let position: Int
    let total: Int
    let height: CGFloat

    var body: some View {
        let ink = StudioArtwork.night
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                IdeaCounter(position: position, total: total)
            }
            .padding(Stitch.Space.m)
            Spacer(minLength: type.isAccessibilitySize ? 48 : 96)
            VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                Text(suggestion.city.country).schrift(.klein)
                Text(suggestion.city.name)
                    .schrift(.ortGross)
                Text(suggestion.reason).schrift(.neben.semibold)
                Text("Zum Beispiel \(suggestion.examples)").schrift(.neben)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Stitch.Space.page)
            .background {
                LinearGradient(colors: [ink.opacity(0), ink.opacity(0.73), ink],
                               startPoint: .top, endPoint: .bottom)
                    .padding(.top, -110)
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: height, alignment: .bottomLeading)
        .background {
            StudioArtwork(destination: suggestion.city.name, variant: 1, portrait: true)
                .overlay(ink.opacity(type.isAccessibilitySize ? 0.44 : 0.06))
        }
        .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.stage, style: .continuous))
    }
}
