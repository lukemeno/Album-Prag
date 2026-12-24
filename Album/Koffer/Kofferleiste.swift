import SwiftUI

/// Vier Bereiche in einer ruhigen Leiste aus Stoff. In der Mitte ist Platz für den Knopf „Dazulegen“.
struct Kofferleiste<Mitte: View>: View {
    @Binding var selection: NativeTripSection
    var ideasCount: Int
    var verdeckt = false
    @ViewBuilder var mitte: Mitte
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @Namespace private var naht

    var body: some View {
        HStack(spacing: 0) {
            taste(.plan); taste(.ideas)
            mitte
                .frame(minWidth: 0)
                .zIndex(1)
            taste(.day); taste(.album)
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle().fill(Stitch.card)
                .overlay(alignment: .top) { Rectangle().fill(contrast == .increased ? Stitch.ink : Stitch.line).frame(height: contrast == .increased ? 1 : 0.5) }
                .ignoresSafeArea(edges: .bottom)
                .opacity(verdeckt ? 0 : 1)
        }
        .sensoryFeedback(.selection, trigger: selection)
        .animation(reduceMotion ? nil : Feder.ruhig, value: verdeckt)
    }

    private func taste(_ tab: NativeTripSection) -> some View {
        let gewaehlt = selection == tab
        return Button { selection = tab } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .symbolVariant(gewaehlt ? .fill : .none)
                    .font(.system(size: 20))
                    .frame(height: 26)
                    .overlay(alignment: .topTrailing) {
                        if tab == .ideas && ideasCount > 0 {
                            Text(ideasCount > 99 ? "99+" : String(ideasCount))
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
                                .background(Stitch.actionFill, in: Capsule())
                                .fixedSize()
                                .offset(x: 13, y: -5)
                        }
                    }
                if !type.isAccessibilitySize {
                    Text(tab.titel).font(Stitch.Face.caption.weight(gewaehlt ? .semibold : .regular))
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Group {
                    if gewaehlt {
                        Capsule().fill(Stitch.actionFill).matchedGeometryEffect(id: "naht", in: naht)
                    } else { Color.clear }
                }
                .frame(width: 18, height: 2.5)
            }
            .foregroundStyle(gewaehlt ? Stitch.ink : Stitch.inkSoft)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: selection)
        .opacity(verdeckt ? 0 : 1)
        .allowsHitTesting(!verdeckt)
        .accessibilityHidden(verdeckt)
        .accessibilityLabel(tab.titel)
        .accessibilityShowsLargeContentViewer { Label(tab.titel, systemImage: tab.icon) }
        .accessibilityValue(tab == .ideas && ideasCount > 0 ? "\(ideasCount) offen" : "")
        .accessibilityIdentifier(tab.accessibilityID)
        .accessibilityAddTraits(gewaehlt ? .isSelected : [])
    }
}

extension Kofferleiste where Mitte == EmptyView {
    init(selection: Binding<NativeTripSection>, ideasCount: Int) {
        self.init(selection: selection, ideasCount: ideasCount) { EmptyView() }
    }
}

/// Der Packwürfel wächst aus seinem Platz im Koffer zum ganzen Tag, dann gibt er ihn frei.
@MainActor @Observable final class Wuerfeloeffnung {
    fileprivate var rahmen: CGRect?
    fileprivate var gross = false
    fileprivate var frei = false

    func zeigen(aus rahmen: CGRect) {
        guard rahmen.width > 0 else { return }
        self.rahmen = rahmen
        gross = false
        frei = false
    }
    fileprivate func fertig() { rahmen = nil }
}

struct Wuerfeldecke: View {
    let oeffnung: Wuerfeloeffnung
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            if let rahmen = oeffnung.rahmen, !reduceMotion {
                let ganz = geo.frame(in: .global)
                let ziel = oeffnung.gross ? ganz : rahmen
                Stoff(form: RoundedRectangle(cornerRadius: oeffnung.gross ? 0 : 16, style: .continuous),
                      farbe: scheme == .dark ? Color(red: 0.30, green: 0.28, blue: 0.245) : Color(red: 0.925, green: 0.905, blue: 0.86))
                    .frame(width: ziel.width, height: ziel.height)
                    .offset(x: ziel.minX - ganz.minX, y: ziel.minY - ganz.minY)
                    .opacity(oeffnung.frei ? 0 : 1)
                    .task {
                        withAnimation(.smooth(duration: 0.26)) { oeffnung.gross = true } completion: {
                            withAnimation(.easeOut(duration: 0.24)) { oeffnung.frei = true } completion: { oeffnung.fertig() }
                        }
                    }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
