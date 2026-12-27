import SwiftUI

struct TageslichtDock: View {
    @Binding var selection: NativeTripSection
    var ideasCount: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .caption2) private var tabWidth: CGFloat = 56
    /// Zählt hoch, wenn eine Idee dazukommt: Das Symbol hüpft und zeigt, wo sie gelandet ist.
    @State private var arrivals = 0

    var body: some View {
        Group {
            if type.isAccessibilitySize {
                compactTabs
            } else {
                ViewThatFits(in: .horizontal) {
                    tabs(labels: true)
                    compactTabs
                }
            }
        }
        .frame(maxWidth: 288)
        .onChange(of: ideasCount) { old, new in if new > old { arrivals += 1 } }
    }

    private var compactTabs: some View {
        tabs(labels: false)
    }

    private func tabs(labels: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach([NativeTripSection.plan, .ideas, .day, .album]) { tab in
                let selected = selection == tab
                Button { selection = tab } label: {
                    VStack(spacing: 3) {
                        icon(for: tab)
                            .font(.system(size: 20, weight: selected ? .bold : .medium))
                            .frame(height: 24)
                        if labels { Text(tab.rawValue).font(.caption2.weight(.semibold)) }
                    }
                    .frame(minWidth: labels ? tabWidth : TageslichtMetrics.hit, maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(selected ? ReiseStil.tinte : ReiseStil.sekundaer)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.rawValue)
                .accessibilityShowsLargeContentViewer { Label(tab.rawValue, systemImage: tab.icon) }
                .accessibilityValue(tab == .ideas && ideasCount > 0 ? "\(ideasCount) offen" : "")
                .accessibilityIdentifier(tab.accessibilityID)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .anchorPreference(key: TabBounds.self, value: .bounds) { [tab: $0] }
            }
        }
        .backgroundPreferenceValue(TabBounds.self) { bounds in
            GeometryReader { proxy in
                if let anchor = bounds[selection] {
                    let target = proxy[anchor]
                    let indicator = DockIndicator(x: target.midX, width: target.width, height: target.height)
                    indicator
                        .fill(ReiseStil.auswahl)
                        .overlay {
                            if contrast == .increased { indicator.stroke(ReiseStil.tinte, lineWidth: 2) }
                        }
                        .animation(reduceMotion ? nil : .smooth(duration: 0.32), value: selection)
                }
            }
            .allowsHitTesting(false)
        }
        .padding(Stitch.Space.xxs)
        .background {
            Capsule().fill(.regularMaterial)
                .overlay(Capsule().fill(Stitch.card.opacity(opaque || contrast == .increased ? 1 : TageslichtPalette.glassOpacity)))
                .overlay(Capsule().strokeBorder(contrast == .increased ? ReiseStil.tinte : ReiseStil.tinte.opacity(0.09)))
                .stitchElevation(.floating)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    @ViewBuilder private func icon(for tab: NativeTripSection) -> some View {
        if tab == .ideas && ideasCount > 0 {
            HStack(spacing: 2) {
                Image(systemName: tab.icon)
                    .resizable()
                    .scaledToFit()
                    .symbolEffect(.bounce, options: .speed(1.2), value: arrivals)
                    .symbolEffectsRemoved(reduceMotion)
                    .frame(maxWidth: 22, maxHeight: 20)
                Text(ideasCount > 99 ? "99+" : String(ideasCount))
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .lineLimit(1)
                    .contentTransition(reduceMotion ? .identity : .numericText(value: Double(ideasCount)))
                    .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: ideasCount)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(ReiseStil.papier)
                    .padding(.horizontal, Stitch.Space.xxs)
                    .frame(minWidth: 18, minHeight: 18)
                    .background(ReiseStil.tinte, in: Capsule())
                    .background(ReiseStil.papier, in: Capsule().inset(by: -1))
                    .fixedSize()
                    .padding(.bottom, Stitch.Space.xxs)
            }
            .padding(.horizontal, 2)
        } else {
            Image(systemName: tab.icon)
        }
    }
}

private struct TabBounds: PreferenceKey {
    static var defaultValue: [NativeTripSection: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [NativeTripSection: Anchor<CGRect>],
                       nextValue: () -> [NativeTripSection: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// Die Kapsel dehnt sich zwischen den Tab-Mitten. Ein neuer Tipp übernimmt die laufende Position.
private struct DockIndicator: Shape {
    var x: CGFloat
    let width: CGFloat
    let height: CGFloat

    var animatableData: CGFloat {
        get { x }
        set { x = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let travel = min(x - width / 2, rect.width - width / 2 - x)
        let stretch = max(0, min(width * 0.22, travel, abs(sin(.pi * (x / max(1, width) - 0.5))) * 12))
        return Capsule().path(in: CGRect(x: x - width / 2 - stretch, y: 0,
                                         width: width + stretch * 2, height: height))
    }
}
