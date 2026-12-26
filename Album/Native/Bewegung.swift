import SwiftUI
import UIKit

// Gemeinsame Rückmeldung für Hände und Augen. Jede Bewegung sagt etwas: woher etwas kommt, wohin es geht, was sich geändert hat.

/// Spürbare Rückmeldung. Auswahl ist leise, Ablegen deutlich, Stempeln schwer.
/// Direkt am Auslöser statt am Zustand, damit sie auch kommt, wenn sich das Blatt dabei schließt.
@MainActor
enum Haptik {
    static func auswahl() { UISelectionFeedbackGenerator().selectionChanged() }
    static func ablegen() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func erfolg() { UINotificationFeedbackGenerator().notificationOccurred(.success) }

    /// Der Stempel fällt erst, dann schlägt er auf. Ohne Bewegung kommt der Schlag sofort.
    static func stempel(reduceMotion: Bool) {
        let schlag = UIImpactFeedbackGenerator(style: .heavy)
        schlag.prepare()
        guard !reduceMotion else { schlag.impactOccurred(); return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(170))
            schlag.impactOccurred()
        }
    }
}

/// Druckzustand für Zeilen: Die Fläche hinter der Zeile wird sichtbar, der Text bleibt ruhig stehen.
struct ZeilenDruck: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: Stitch.Radius.small, style: .continuous)
                    .fill(ReiseStil.auswahl)
                    .padding(.horizontal, -Stitch.Space.xs)
                    .opacity(configuration.isPressed ? 0.7 : 0)
                    // Kommt sofort und geht weich, wie bei einer Systemliste.
                    .animation(configuration.isPressed ? nil : .easeOut(duration: 0.25), value: configuration.isPressed)
            }
    }
}

/// Druckzustand für runde Knöpfe, zum Beispiel das Plus.
struct RundDruck: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.92 : 1)
            .animation(reduceMotion ? nil : Stitch.Motion.press, value: configuration.isPressed)
    }
}

// MARK: Tage wechseln

/// Der Inhalt eines Tages. Der neue Tag kommt aus der Richtung, in der er im Kalender liegt.
struct TagesInhalt<Content: View>: View {
    let day: TripDay
    let forward: Bool
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Im ZStack, damit alter und neuer Tag kurz übereinander liegen, statt sich zu verschieben.
        ZStack(alignment: .top) {
            content
                .id(day)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .offset(x: forward ? 44 : -44).combined(with: .opacity),
                    removal: .opacity.animation(.easeOut(duration: 0.1))
                ))
        }
    }
}

extension View {
    /// Seitlich wischen blättert zum nächsten oder vorigen Tag. Die Tagesleiste bleibt der sichtbare Weg.
    @ViewBuilder func wischtTage(_ days: [TripDay], selected: TripDay, choose: @escaping (TripDay) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            modifier(TagesWisch(days: days, selected: selected, choose: choose))
        } else {
            // Unter iOS 17 lässt sich die Geste nicht sicher vom Scrollen trennen.
            self
        }
    }
}

@available(iOS 18.0, *)
private struct TagesWisch: ViewModifier {
    let days: [TripDay]
    let selected: TripDay
    let choose: (TripDay) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pull: CGFloat = 0

    private func neighbor(_ width: CGFloat) -> TripDay? {
        guard width != 0, let index = days.firstIndex(of: selected) else { return nil }
        let target = index + (width < 0 ? 1 : -1)
        return days.indices.contains(target) ? days[target] : nil
    }

    func body(content: Content) -> some View {
        content
            .offset(x: pull)
            .contentShape(Rectangle())
            .gesture(SeitlicherZug(changed: { width in
                guard !reduceMotion else { return }
                // Am ersten und letzten Tag gibt die Seite nur wenig nach.
                pull = width * (neighbor(width) == nil ? 0.12 : 0.35)
            }, ended: { width, predicted in
                let target = abs(predicted) > 90 && predicted * width > 0 ? neighbor(width) : nil
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86)) {
                    pull = 0
                    if let target { choose(target) }
                }
            }))
    }
}

/// Beginnt nur bei einem klar seitlichen Zug, sonst gehört die Bewegung dem Scrollen.
@available(iOS 18.0, *)
private struct SeitlicherZug: UIGestureRecognizerRepresentable {
    let changed: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: nil)
            return abs(v.x) > abs(v.y) * 1.8 && abs(v.x) > 35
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
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let x = recognizer.translation(in: nil).x
        switch recognizer.state {
        case .began, .changed: changed(x)
        case .ended: ended(x, x + 0.18 * recognizer.velocity(in: nil).x)
        case .failed, .cancelled: ended(0, 0)
        default: break
        }
    }
}

// MARK: Reise öffnen

/// Merkt sich, wo die angetippte Reisekarte steht. Die Reise wächst daraus und geht beim Schließen dorthin zurück.
/// Bewusst nicht beobachtbar: Beim Scrollen soll sich nichts neu zeichnen.
final class KartenRahmen {
    var frames: [UUID: CGRect] = [:]

    @MainActor func anker(_ id: UUID) -> UnitPoint {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        guard let frame = frames[id], let size = window?.bounds.size, size.width > 0, size.height > 0 else { return .center }
        return UnitPoint(x: min(1, max(0, frame.midX / size.width)), y: min(1, max(0, frame.midY / size.height)))
    }
}

extension EnvironmentValues {
    /// Meldet der App, von welcher Stelle aus sich die nächste Reise öffnet.
    @Entry var reiseOeffnetVon: (UnitPoint) -> Void = { _ in }
}
