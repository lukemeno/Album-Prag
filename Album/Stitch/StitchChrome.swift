import SwiftUI
import UIKit

// Gemeinsame Bausteine der Hauptansichten (Welle A): Kopf, Umschalter, Aktionszeile, Chips, Leerzustand.

/// Druckzustand für Karten und Fotos als Knopf: gibt leicht nach und dunkelt kaum ab.
/// Für Zeilen und Text bleibt `.plain`.
struct KartenDruck: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.03 : 0)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.975 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

/// Runder weißer Knopf mit Symbol, als Label für `Menu` (gleiche Optik wie `HeaderIconButton`).
struct HeaderIconLabel: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold)).foregroundStyle(Stitch.ink)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: Stitch.Size.touch, height: Stitch.Size.touch)
            .background(Stitch.card, in: Circle())
            .stitchElevation(.pinned)
    }
}

/// Kopf jeder Registerkarte, überall an derselben Stelle: runder Zurück-Knopf, Titel mit Unterzeile, rechts höchstens zwei Dinge.
struct TabHeader<Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    let title: String
    var subtitle: String?
    let onBack: () -> Void
    var backLabel = "Deine Reisen"
    @ViewBuilder var trailing: Trailing

    private var stacked: Bool { type >= .xxLarge }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).schrift(.titel).foregroundStyle(Stitch.ink)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle).schrift(.klein).foregroundStyle(ReiseStil.sekundaer).monospacedDigit()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xs) {
            HStack(spacing: Stitch.Space.s) {
                Button(action: onBack) { Image(systemName: "chevron.left") }
                    .buttonStyle(HeaderIconButton())
                    .accessibilityLabel(backLabel)
                    .accessibilityIdentifier("trip-back-library")
                if !stacked { heading }
                Spacer(minLength: 0)
                trailing
            }
            .frame(minHeight: 50)
            if stacked { heading }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.top, Stitch.Space.xs)
        .padding(.bottom, Stitch.Space.m)
    }
}

/// Die Mitreisenden im Kopf; Tippen öffnet Gruppe und Einladung.
struct KopfPersonen: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            StudioPeople().frame(minWidth: Stitch.Size.touch, minHeight: Stitch.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(RundDruck())
        .accessibilityLabel("Reisegruppe und Einladungen")
        // Die Kreise wachsen im Kopf nur begrenzt, langes Drücken zeigt sie bei großer Schrift groß.
        .accessibilityShowsLargeContentViewer { Label("Reisegruppe", systemImage: "person.2") }
        .accessibilityIdentifier("trip-people")
    }
}

/// Weißer Knopf mit Wort im Kopf, so hoch wie die runden Knöpfe.
struct KopfTextButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .schrift(.neben.semibold).foregroundStyle(Stitch.ink)
            .padding(.horizontal, Stitch.Space.m)
            .frame(minHeight: Stitch.Size.touch)
            .background(Stitch.card, in: Capsule())
            .stitchElevation(.pinned)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Der eine runde Knopf rechts neben der Leiste.
struct PlusKreis: View {
    var body: some View {
        Image(systemName: "plus")
            .font(.title2.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: TageslichtMetrics.plus, height: TageslichtMetrics.plus)
            .foregroundStyle(ReiseStil.papier)
            .background(ReiseStil.tinte, in: Circle())
            .stitchElevation(.floating)
            .contentShape(Circle())
    }
}

/// Bei großer Schrift wandern die drei Bereiche untereinander.
struct SegmentPair: View {
    let titles: [String]
    let identifiers: [String]
    @Binding var selection: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.dynamicTypeSize) private var type
    @Namespace private var auswahl

    var body: some View {
        Group {
            if type.isAccessibilitySize {
                VStack(spacing: 2) { options }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 2) { options }
                    ScrollViewReader { reader in
                        ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 2) { options } }
                            .onChange(of: selection, initial: true) { _, value in
                                reader.scrollTo(value, anchor: .center)
                            }
                    }
                }
            }
        }
        .padding(Stitch.Space.xxs)
        .background(ReiseStil.auswahl, in: RoundedRectangle(cornerRadius: type.isAccessibilitySize ? 28 : 100))
    }

    private var options: some View {
        ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
            Button {
                guard selection != index else { return }
                Haptik.auswahl()
                withAnimation(reduceMotion ? nil : Stitch.Motion.press) { selection = index }
            } label: {
                Text(title)
                    .schrift(.neben.semibold)
                    .fixedSize(horizontal: !type.isAccessibilitySize, vertical: true)
                    .padding(.horizontal, Stitch.Space.s)
                    .padding(.vertical, Stitch.Space.xs)
                    .foregroundStyle(selection == index ? Stitch.ink : Stitch.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        if selection == index {
                            Capsule().fill(Stitch.card).matchedGeometryEffect(id: "auswahl", in: auswahl)
                        }
                    }
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(identifiers[index])
            .id(index)
            .accessibilityAddTraits(selection == index ? .isSelected : [])
        }
    }
}

/// Filter-Chip: waagerecht scrollbar, nie abgeschnitten. Gewählt ist Tinte mit Kartenschrift.
struct FilterChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button {
            Haptik.auswahl()
            action()
        } label: {
            Text(title)
                .schrift(.neben.semibold)
                .foregroundStyle(selected ? Stitch.card : Stitch.ink)
                .padding(.horizontal, Stitch.Space.m)
                .padding(.vertical, Stitch.Space.xs)
                .frame(minHeight: Stitch.Size.touch)
                .background(selected ? Stitch.ink : Stitch.card, in: Capsule())
                .overlay(Capsule().strokeBorder(Stitch.line, lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(KartenDruck())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Leerzustand nach Muster: ein Symbol, ein Satz, ein Knopf (der Knopf kommt vom Aufrufer).
/// Dunkelt das untere Drittel eines Fotos ab, damit weiße Schrift auch auf hellen Bildern lesbar bleibt (mindestens 4,5:1).
/// In beiden Modi dunkel, deshalb `scrim` und nicht `ink`. Bei Bedienhilfe-Größen füllt die Schrift das Foto, dann deckt der Verlauf alles ab.
struct PhotoTextScrim: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        LinearGradient(stops: [
            .init(color: dynamicTypeSize.isAccessibilitySize ? Stitch.scrim.opacity(0.55) : .clear, location: dynamicTypeSize.isAccessibilitySize ? 0 : 0.3),
            .init(color: Stitch.scrim.opacity(0.55), location: 0.62),
            .init(color: Stitch.scrim.opacity(0.8), location: 1)
        ], startPoint: .top, endPoint: .bottom)
        .accessibilityHidden(true)
    }
}

struct EmptyStateCard: View {
    let symbol: String
    let title: String
    let message: String
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Image(systemName: symbol).font(.title2).foregroundStyle(Stitch.inkSoft)
                .padding(.bottom, Stitch.Space.xs)
            Text(title).schrift(.abschnitt).foregroundStyle(Stitch.ink)
            Text(message).schrift(.neben).foregroundStyle(Stitch.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Stitch.Space.l)
        .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.card, style: .continuous))
        .stitchElevation(.pinned)
    }
}

/// Aktionszeile in einer Karte: Symbol in Markenfarbe, Titel, Zusatzzeile, Pfeil. Mindestens 44 hoch.
struct ActionRow: View {
    let title: String
    let subtitle: String
    let symbol: String
    var mat: Color = Stitch.paper
    var symbolColor: Color? = nil
    let action: () -> Void

    private var resolvedSymbolColor: Color {
        symbolColor ?? (mat == Stitch.paper ? Stitch.ink : Stitch.Stamp.ink)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Stitch.Space.s) {
                Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(resolvedSymbolColor)
                    .frame(width: 40, height: 40).background(mat, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).schrift(.text.semibold).foregroundStyle(Stitch.ink)
                    Text(subtitle).schrift(.neben).foregroundStyle(Stitch.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Stitch.Space.xs)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
            }
            .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ZeilenDruck())
    }
}

// MARK: Löschen bestätigen (Figma 36) und Änderungen verwerfen (Welle B)

private let deleteConfirmDestructiveTint = Stitch.dynamic(light: (178, 56, 31), dark: (255, 176, 133))

/// Bestätigung im Briefmarke-Stil: Kopfzeile mit Titel und Schließen, Vorschau, Papierkorb-Symbol, „<Name>“ löschen?, Hauptknopf „Behalten“ und ruhige Aktion „Löschen“.
struct DeleteConfirmSheet<Preview: View>: View {
    let title: String
    let message: String
    let onDelete: () -> Void
    let onKeep: () -> Void
    @ViewBuilder var preview: Preview

    var body: some View {
        VStack(spacing: 0) {
            PlaceSheetHeader(title: "Löschen bestätigen", onClose: onKeep)
            ScrollView {
                VStack(spacing: Stitch.Space.m) {
                    preview
                    VStack(alignment: .leading, spacing: Stitch.Space.s) {
                        Image(systemName: "trash").font(.title2).foregroundStyle(deleteConfirmDestructiveTint).accessibilityHidden(true)
                        Text(title).schrift(.abschnitt).foregroundStyle(Stitch.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(message).schrift(.neben).foregroundStyle(Stitch.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .stitchCard(.pinned, padding: Stitch.Space.m)
                }
                .padding(Stitch.Space.page)
            }
            .scrollBounceBehavior(.basedOnSize)
            .festeAktion {
                Button("Löschen", role: .destructive, action: onDelete)
                    .buttonStyle(TextActionButton(tint: deleteConfirmDestructiveTint))
                    .accessibilityIdentifier("delete-confirm")
                Button("Behalten", action: onKeep)
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("delete-keep")
            }
        }
        .background(PaperBackground())
        .presentationDetents([.large])
    }
}

extension View {
    /// Fragt vor dem Löschen nach. „Behalten“ und Wegwischen lassen alles, wie es war.
    func deleteConfirmation<Preview: View>(
        isPresented: Binding<Bool>, name: String, message: String,
        onDelete: @escaping () -> Void,
        @ViewBuilder preview: @escaping () -> Preview = { EmptyView() }
    ) -> some View {
        sheet(isPresented: isPresented) {
            DeleteConfirmSheet(title: "„\(name)“ löschen?", message: message,
                               onDelete: { isPresented.wrappedValue = false; onDelete() },
                               onKeep: { isPresented.wrappedValue = false },
                               preview: preview)
        }
    }

    /// Schützt ein Formular mit Eingaben: kein Wegwischen, Abbrechen fragt „Änderungen verwerfen?“.
    /// Ein leeres Formular schließt ohne Rückfrage. `requestClose` ist die Abbrechen-Aktion des Formulars.
    func discardGuard(hasChanges: Bool, isPresented: Binding<Bool>, onDiscard: @escaping () -> Void) -> some View {
        self
            .interactiveDismissDisabled(hasChanges)
            .background(DismissAttemptObserver(isActive: hasChanges) { isPresented.wrappedValue = true })
            .confirmationDialog("Änderungen verwerfen?", isPresented: isPresented, titleVisibility: .visible) {
                Button("Verwerfen", role: .destructive, action: onDiscard)
                // Ohne .cancel-Rolle: Als Popover blendet SwiftUI Abbrechen-Schaltflächen sonst aus.
                Button("Weiter bearbeiten") {}
            }
    }
}

/// Meldet den Versuch, ein gesperrtes Sheet nach unten wegzuwischen (SwiftUI selbst bietet dafür keinen Rückruf).
struct DismissAttemptObserver: UIViewControllerRepresentable {
    let isActive: Bool
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.onAttempt = isActive ? onAttempt : nil
        probe.attachIfNeeded()
    }

    final class Probe: UIViewController {
        var onAttempt: (() -> Void)?
        private var proxy: Proxy?
        override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); attachIfNeeded() }
        func attachIfNeeded() {
            var top: UIViewController = self
            while let parent = top.parent { top = parent }
            guard let controller = top.presentationController, proxy == nil || controller.delegate !== proxy else { return }
            let new = Proxy(original: controller.delegate) { [weak self] in self?.onAttempt?() }
            proxy = new
            controller.delegate = new
        }
    }

    /// Leitet alles an den SwiftUI-eigenen Delegate weiter, fängt nur den Wisch-Versuch ab.
    final class Proxy: NSObject, UIAdaptivePresentationControllerDelegate {
        weak var original: UIAdaptivePresentationControllerDelegate?
        let attempt: () -> Void
        init(original: UIAdaptivePresentationControllerDelegate?, attempt: @escaping () -> Void) {
            self.original = original; self.attempt = attempt
        }
        func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
            attempt()
            original?.presentationControllerDidAttemptToDismiss?(presentationController)
        }
        override func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || (original as AnyObject?)?.responds(to: selector) == true
        }
        override func forwardingTarget(for selector: Selector!) -> Any? {
            (original as AnyObject?)?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
        }
    }
}

/// Kurze Bestätigung oben („Idee hinzugefügt“), verschwindet nach etwa zwei Sekunden.
struct ConfirmationToast: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .schrift(.neben.semibold)
            .foregroundStyle(Stitch.card)
            .padding(.horizontal, Stitch.Space.m)
            .frame(minHeight: Stitch.Size.touch)
            .background(Stitch.ink, in: Capsule())
            .stitchElevation(.floating)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            .accessibilityIdentifier("idea-added-toast")
    }
}

/// „Neu“-Marke an frisch gespeicherten Ideen.
struct NewBadge: View {
    var body: some View {
        Text("Neu")
            .schrift(.klein.semibold).foregroundStyle(Stitch.onAction)
            .padding(.horizontal, Stitch.Space.xs).padding(.vertical, Stitch.Space.xxs)
            .background(Stitch.actionFill, in: Capsule())
            .accessibilityLabel("Neu")
            .accessibilityIdentifier("idea-new-badge")
    }
}

// MARK: Orte-Seiten (Welle B, Figma 10–18)

/// Kopf der Orte-Seiten: runder Zurück-Knopf, Titel, runder Schließen-Knopf. `dark` für die Galerie auf Scrim.
struct PlaceSheetHeader: View {
    let title: String
    var dark = false
    var closeLabel = "Schließen"
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: Stitch.Space.s) {
            Text(title)
                .schrift(.titel).foregroundStyle(dark ? Stitch.onAction : Stitch.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Stitch.Space.xs)
            Button(action: onClose) { Image(systemName: "xmark") }
                .buttonStyle(HeaderIconButton())
                .accessibilityLabel(closeLabel)
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, Stitch.Space.xs)
    }
}

extension Text {
    /// Platzhalter im Eingabefeld. Das Grau des Systems ist auf unserem Papier zu blass zum Lesen.
    static func platzhalter(_ text: String) -> Text { Text(text).foregroundColor(ReiseStil.sekundaer) }
}

/// Feld mit kleiner Beschriftung oben, weißer Fläche, feiner Linie, Radius 16 (Figma 13, 14, 15).
struct LabeledFieldBox<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).schrift(.klein).foregroundStyle(Stitch.inkSoft)
            content.schrift(.text).foregroundStyle(Stitch.ink)
        }
        .frame(maxWidth: .infinity, minHeight: Stitch.Size.button, alignment: .leading)
        .padding(.horizontal, Stitch.Space.s).padding(.vertical, Stitch.Space.xs)
        .background(Stitch.paper, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous).strokeBorder(Stitch.line, lineWidth: 1))
    }
}

/// Kleine Nebenaktion im Raster: Symbol und Wort nebeneinander auf Weiß.
struct Kachel: View {
    let title: String
    let symbol: String
    var body: some View {
        Label(title, systemImage: symbol)
            .labelStyle(.titleAndIcon)
            .schrift(.neben.semibold)
            .foregroundStyle(Stitch.ink)
            .padding(.horizontal, Stitch.Space.xs)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Stitch.card, in: RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            .contentShape(Rectangle())
    }
}

/// Graue Kapsel in einer weißen Karte, für eine Aktion neben dem Text.
struct LeiserKnopf: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .schrift(.neben.semibold)
            .foregroundStyle(Stitch.ink)
            .padding(.horizontal, Stitch.Space.m)
            .frame(minHeight: Stitch.Size.touch)
            .background(ReiseStil.auswahl, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

// MARK: Weiche Ränder, feste Aktion, Blattkopf

/// Weicher Auslauf: Inhalt verschwindet unter festen Bereichen, statt hart abzubrechen.
struct WeicherRand: View {
    var color = Stitch.paper
    /// Die Kante, an der der Verlauf deckend ist.
    var edge: VerticalEdge = .bottom
    var height: CGFloat = 24

    var body: some View {
        LinearGradient(colors: [color.opacity(0), color],
                       startPoint: edge == .bottom ? .top : .bottom, endPoint: edge == .bottom ? .bottom : .top)
            .frame(height: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Hauptaktion fest unten, auch über der Tastatur.
    func festeAktion<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let buttons = content()
        return safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Stitch.Space.s) { buttons }
                .padding(.horizontal, Stitch.Space.page).padding(.top, Stitch.Space.xs)
                // Auf jedem Blatt an derselben Stelle: 12 pt über dem unteren sicheren Rand.
                .padding(.bottom, Stitch.Space.s)
                .frame(maxWidth: .infinity)
                .background { PaperBackground() }
                .overlay(alignment: .top) { WeicherRand().offset(y: -24) }
        }
    }

    /// Die eine Hauptaktion eines Tabs, immer an derselben Stelle direkt über der Leiste.
    /// Eine leise Textaktion darf darüber stehen, damit der Knopf nicht verrutscht.
    func tabAktion<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let buttons = content()
        return safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Stitch.Space.xxs) { buttons }
                .padding(.horizontal, Stitch.Space.page)
                .padding(.top, Stitch.Space.xs)
                .frame(maxWidth: .infinity)
                .background(ReiseStil.papier)
                .overlay(alignment: .top) { WeicherRand(color: ReiseStil.papier).offset(y: -24) }
                .meldetFesteHoehe()
        }
    }

    /// Der Blattkopf in einer Navigationsleiste, wie `PlaceSheetHeader`: Titel links, X rechts.
    /// Weitere Aktionen der Seite stehen als eigene `toolbar` danach, dann bleibt das X ganz rechts.
    func blattKopf(_ title: String, closeLabel: String = "Schließen", closeIdentifier: String? = nil,
                   showsClose: Bool = true, onClose: @escaping () -> Void) -> some View {
        navigationTitle(title)
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                if showsClose {
                    ToolbarItem(placement: .topBarTrailing) {
                        if let closeIdentifier, !closeIdentifier.isEmpty {
                            Button(closeLabel, systemImage: "xmark", action: onClose)
                                .accessibilityIdentifier(closeIdentifier)
                        } else {
                            Button(closeLabel, systemImage: "xmark", action: onClose)
                        }
                    }
                }
            }
    }

    /// Ein Ortsname wird kleiner, statt mitten im Wort zu brechen.
    func ohneWortbruch(_ name: String) -> some View {
        lineLimit(max(1, name.split(separator: " ").count)).minimumScaleFactor(0.5)
    }
}

// MARK: Ortszeile und „Besucht“

/// Bild 64 × 64, Name, eine Unterzeile: der Kern jeder Ortszeile.
struct OrtInhalt: View {
    @Environment(\.dynamicTypeSize) private var type
    let place: Place
    let root: URL
    let subtitle: String
    var subtitleColor = Stitch.inkSoft
    var visited = false

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Stitch.Space.xs))
            : AnyLayout(HStackLayout(spacing: Stitch.Space.s))
        layout {
            ReiseOrtsbild(place: place, root: root)
                .frame(width: 64, height: 64)
                .background(place.mat)
                .clipShape(RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(place.title).schrift(.ort).foregroundStyle(Stitch.ink)
                    .ohneWortbruch(place.title)
                HStack(alignment: .firstTextBaseline, spacing: Stitch.Space.xxs) {
                    if visited { BesuchtMarke() }
                    if !subtitle.isEmpty {
                        Text(subtitle).schrift(.klein).foregroundStyle(subtitleColor).monospacedDigit()
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
    }
}

/// Ein Ort als Zeile; rechts Pfeil oder Menü. Tippen öffnet die Details.
struct OrtZeile<Trailing: View>: View {
    let place: Place
    let root: URL
    let subtitle: String
    var subtitleColor = Stitch.inkSoft
    var visited = false
    let onOpen: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Stitch.Space.xxs) {
            Button(action: onOpen) {
                OrtInhalt(place: place, root: root, subtitle: subtitle, subtitleColor: subtitleColor, visited: visited)
            }
            .buttonStyle(ZeilenDruck())
            trailing
        }
    }
}

/// Der Pfeil rechts in einer Ortszeile.
struct ZeilenPfeil: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Stitch.inkSoft)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
    }
}

/// Das eine Zeichen für „Besucht“: dunkler Haken auf Mint.
struct BesuchtMarke: View {
    var size: CGFloat = 18
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.55, weight: .bold))
            .foregroundStyle(Stitch.Stamp.ink)
            .frame(width: size, height: size)
            .background(Stitch.Stamp.mint, in: Circle())
            .accessibilityLabel("Besucht")
    }
}

/// Höhe der festen Knöpfe am unteren Rand eines Tabs; Meldungen erscheinen darüber.
/// Über die Umgebung statt über eine `PreferenceKey`: die kommt aus `NavigationStack` nicht zuverlässig heraus.
private struct MeldeFesteHoeheKey: EnvironmentKey {
    static let defaultValue: (CGFloat) -> Void = { _ in }
}

extension EnvironmentValues {
    var meldeFesteHoehe: (CGFloat) -> Void {
        get { self[MeldeFesteHoeheKey.self] }
        set { self[MeldeFesteHoeheKey.self] = newValue }
    }
}

@MainActor
private enum FesteHoeheRegistry {
    private final class FallbackScope {}
    private static let fallbackKey = ObjectIdentifier(FallbackScope.self)
    private static var active: [ObjectIdentifier: Set<UUID>] = [:]

    private static func key(for scope: ObjectIdentifier?) -> ObjectIdentifier {
        scope ?? fallbackKey
    }

    static func register(_ id: UUID, in scope: ObjectIdentifier?) {
        active[key(for: scope), default: []].insert(id)
    }

    static func move(_ id: UUID, from oldScope: ObjectIdentifier?, to newScope: ObjectIdentifier) {
        let oldKey = key(for: oldScope)
        guard oldKey != newScope else { return }
        unregister(id, in: oldScope)
        register(id, in: newScope)
    }

    static func unregister(_ id: UUID, in scope: ObjectIdentifier?) {
        let k = key(for: scope)
        active[k]?.remove(id)
        if active[k]?.isEmpty == true { active[k] = nil }
    }

    static func hasActive(in scope: ObjectIdentifier?) -> Bool {
        !(active[key(for: scope)]?.isEmpty ?? true)
    }
}

private struct FesteHoeheScopeProbe: UIViewControllerRepresentable {
    let onScope: (ObjectIdentifier) -> Void

    func makeUIViewController(context: Context) -> ProbeController {
        let controller = ProbeController()
        controller.onScope = onScope
        return controller
    }

    func updateUIViewController(_ controller: ProbeController, context: Context) {
        controller.onScope = onScope
        controller.report()
    }

    final class ProbeController: UIViewController {
        var onScope: ((ObjectIdentifier) -> Void)?
        private var reportedScope: ObjectIdentifier?

        override func loadView() {
            let empty = UIView()
            empty.isUserInteractionEnabled = false
            empty.backgroundColor = .clear
            view = empty
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            report()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            report()
        }

        func report() {
            var current: UIViewController? = self
            var root: UIViewController? = self
            var scope: UIViewController?
            while let vc = current {
                root = vc
                if let parent = vc.parent, parent is UITabBarController || parent is UIPageViewController {
                    scope = vc
                    break
                }
                current = vc.parent
            }
            guard let resolved = (scope ?? root).map(ObjectIdentifier.init), resolved != reportedScope else { return }
            reportedScope = resolved
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.onScope?(resolved)
            }
        }
    }
}

private struct FesteHoehe: ViewModifier {
    @Environment(\.meldeFesteHoehe) private var melde
    @State private var id = UUID()
    @State private var scope: ObjectIdentifier?
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .background {
                FesteHoeheScopeProbe { newScope in
                    FesteHoeheRegistry.move(id, from: scope, to: newScope)
                    scope = newScope
                }
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                height = $0
                FesteHoeheRegistry.register(id, in: scope)
                melde($0)
            }
            .onAppear {
                FesteHoeheRegistry.register(id, in: scope)
                if height > 0 { melde(height) }
            }
            .onDisappear {
                let capturedScope = scope
                FesteHoeheRegistry.unregister(id, in: capturedScope)
                guard !FesteHoeheRegistry.hasActive(in: capturedScope) else { return }
                Task { @MainActor in
                    guard !FesteHoeheRegistry.hasActive(in: capturedScope),
                          !FesteHoeheRegistry.hasActive(in: nil) else { return }
                    melde(0)
                }
            }
    }
}

extension View {
    func meldetFesteHoehe() -> some View { modifier(FesteHoehe()) }
}

extension EnvironmentValues {
    /// Zählt hoch, sobald der offene Tab noch einmal angetippt wird.
    @Entry var nachOben = 0
}

/// Lässt eine Scrollansicht beim zweiten Tippen auf ihren Tab an den Anfang gleiten.
/// Der Inhalt trägt dafür die Marke `NachOben.anfang`.
struct NachOben: ViewModifier {
    static let anfang = "nach-oben-anfang"
    @Environment(\.nachOben) private var taps
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        ScrollViewReader { reader in
            content.onChange(of: taps) { _, _ in
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { reader.scrollTo(Self.anfang, anchor: .top) }
            }
        }
    }
}
