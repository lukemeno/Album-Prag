import SwiftUI

/// Als Schaltfläche bedienbar, alternativ bis zur Markierung ziehen und loslassen.
struct VisitedTrack: View {
    let visited: Bool
    let onComplete: () -> Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tageslichtPalette) private var palette
    @GestureState(resetTransaction: Transaction(animation: .spring(response: 0.32, dampingFraction: 0.8)))
    private var fraction: CGFloat = 0
    @State private var confirmations = 0

    private let knob: CGFloat = 50
    private let inset: CGFloat = 5
    private let threshold: CGFloat = 0.8
    private var armed: Bool { fraction >= threshold }

    var body: some View {
        Button(action: complete) {
            title
                .foregroundStyle(palette.ink)
                .background(palette.page)
                .overlay {
                    GeometryReader { geo in
                        let progress: CGFloat = visited ? 1 : fraction
                        let offset = travel(geo.size.width) * progress
                        title
                            .foregroundStyle(Stitch.Stamp.ink)
                            .background(Stitch.Stamp.mint)
                            .mask(alignment: .leading) {
                                Capsule().frame(width: offset + knob + inset * 2)
                            }
                        Circle()
                            .fill(visited ? Stitch.Stamp.ink : Stitch.Stamp.mint)
                            .frame(width: knob, height: knob)
                            .overlay {
                                Image(systemName: visited ? "checkmark" : "chevron.right.2")
                                    .font(.body.bold())
                                    .foregroundStyle(visited ? Stitch.Stamp.mint : Stitch.Stamp.ink)
                            }
                            .frame(maxHeight: .infinity)
                            .offset(x: inset + offset)
                    }
                    .accessibilityHidden(true)
                }
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(palette.outline, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // Nicht `disabled`: Die Abblendung ließe das Erledigte kaputt aussehen; `complete` prüft selbst.
        .allowsHitTesting(!visited)
        .accessibilityLabel(visited ? "Besucht" : "Als besucht markieren")
        .accessibilityIdentifier("Besucht-Spur")
        .overlay {
            if !visited {
                GeometryReader { geo in
                    Color.clear
                        .contentShape(Capsule())
                        .simultaneousGesture(slide(width: geo.size.width).exclusively(before: TapGesture().onEnded { complete() }))
                }
                .accessibilityHidden(true)
            }
        }
        .sensoryFeedback(.selection, trigger: armed) { _, isArmed in isArmed }
        .sensoryFeedback(.success, trigger: confirmations)
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.8), value: visited)
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
    }

    private var title: some View {
        Text(visited ? "Besucht" : armed ? "Loslassen" : "Als besucht markieren")
            .schrift(.neben.semibold)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, knob + inset * 2)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: knob + inset * 2)
    }

    private func travel(_ width: CGFloat) -> CGFloat { max(1, width - knob - 2 * inset) }

    private func slide(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .updating($fraction) { value, progress, _ in
                let dx = value.translation.width
                progress = dx > abs(value.translation.height) ? min(1, dx / travel(width)) : 0
            }
            .onEnded { value in
                guard value.translation.width > abs(value.translation.height),
                      value.translation.width >= threshold * travel(width) else { return }
                complete()
            }
    }

    private func complete() {
        guard !visited, onComplete() else { return }
        confirmations += 1
    }
}

struct VisitedStamp: View {
    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: "checkmark").font(.system(size: 24, weight: .bold))
            Text("BESUCHT").font(.system(size: 11, weight: .heavy)).tracking(1)
        }
            .foregroundStyle(Stitch.Stamp.ink)
            .frame(width: 92, height: 92)
            .background(Stitch.Stamp.mint, in: Circle())
            .overlay(Circle().strokeBorder(Stitch.Stamp.ink, lineWidth: 2))
            .overlay(Circle().inset(by: 7).stroke(Stitch.Stamp.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
            .rotationEffect(.degrees(-14))
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
