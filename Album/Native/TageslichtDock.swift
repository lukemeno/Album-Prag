import SwiftUI

struct TageslichtDock: View {
    @Binding var selection: NativeTripSection
    var ideasCount: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .caption2) private var tabWidth: CGFloat = 56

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
    }

    private var compactTabs: some View {
        tabs(labels: false)
    }

    private func tabs(labels: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach([NativeTripSection.plan, .ideas, .day, .album]) { tab in
                let selected = selection == tab
                Button { selection = tab } label: {
                    VStack(spacing: Stitch.Space.xxs) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 20, weight: selected ? .bold : .medium))
                            .frame(height: 24)
                            .overlay {
                                if tab == .ideas && (1...9).contains(ideasCount) {
                                    countBadge.offset(x: 16, y: -11)
                                }
                            }
                            .offset(x: labels && tab == .ideas && ideasCount >= 10 ? -Stitch.Space.xs : 0)
                        if labels { Text(tab.rawValue).font(.caption2.weight(.semibold)) }
                    }
                    .frame(minWidth: labels ? tabWidth : TageslichtMetrics.hit, maxWidth: .infinity, minHeight: 56)
                    .foregroundStyle(selected ? ReiseStil.tinte : ReiseStil.sekundaer)
                    .overlay(alignment: .topTrailing) {
                        if tab == .ideas && ideasCount >= 10 {
                            countBadge.offset(y: -Stitch.Space.xxs)
                        }
                    }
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

    private var countBadge: some View {
        Text(ideasCount > 99 ? "99+" : String(ideasCount))
            .font(.caption2.weight(.bold).monospacedDigit())
            .dynamicTypeSize(.large ... .xxLarge)
            .lineLimit(1)
            .foregroundStyle(ReiseStil.papier)
            .padding(.horizontal, Stitch.Space.xxs)
            .frame(minWidth: 18, minHeight: 18)
            .background(ReiseStil.tinte, in: Capsule())
            .background(ReiseStil.papier, in: Capsule().inset(by: -1))
            .fixedSize()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
