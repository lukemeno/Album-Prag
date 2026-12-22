import SwiftUI

enum NativeFABAction {
    case memories
    case camera
    case expenses
    case documents
    case idea
    case assistant(String?)

    static let rainPrompt = "Was können wir heute bei Regen unternehmen?"
}

struct NativeArcFAB: View {
    @Binding var isOpen: Bool
    let contextLabel: String
    let onAction: (NativeFABAction) -> Void
    let onOpenStateChanged: (Bool) -> Void

    @Environment(\.tageslichtPalette) private var palette
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var focus: String?
    @State private var frame = CGRect.zero
    @State private var submenu = false
    @State private var candidate: String?
    @State private var dwellTask: Task<Void, Never>?
    @GestureState private var tracking = false

    private struct Item: Identifiable {
        let id: String
        let title: String
        let shortTitle: String
        let symbol: String
        let offset: CGSize
        let action: NativeFABAction?

        init(_ id: String, _ title: String, _ shortTitle: String, _ symbol: String,
             _ x: CGFloat, _ y: CGFloat, _ action: NativeFABAction?) {
            self.id = "native-fan-" + id
            self.title = title
            self.shortTitle = shortTitle
            self.symbol = symbol
            self.offset = CGSize(width: x, height: y)
            self.action = action
        }
    }

    private static let main = [
        Item("ai", "Reisehilfe", "Reisehilfe", "sparkles", -24, -218, nil),
        Item("camera", "Foto machen", "Foto", "camera", -126, -190, .camera),
        Item("rain", "Regenplan", "Regenplan", "cloud.rain", -210, -108, .assistant(NativeFABAction.rainPrompt)),
        Item("exp", "Ausgabe erfassen", "Ausgabe", "eurosign", -204, -10, .expenses),
        Item("idea", "Idee hinzufügen", "Neue Idee", "lightbulb", -46, -100, .idea),
        Item("doc", "Unterlagen", "Unterlagen", "doc.text", -103, -10, .documents)
    ]
    private static let questions = [
        Item("sub-ai", "Reisehilfe", "Reisehilfe", "sparkles", -24, -218, .assistant(nil)),
        Item("sub-plan", "Plan für heute", "Tagesplan", "calendar", -126, -190, .assistant("Plane den heutigen Tag für uns.")),
        Item("sub-food", "Essen in der Nähe", "Essen", "fork.knife", -210, -108, .assistant("Welche Essenstipps aus unseren Ideen passen heute?")),
        Item("sub-rain", "Falls es regnet", "Regenplan", "cloud.rain", -204, -10, .assistant(NativeFABAction.rainPrompt))
    ]

    private var items: [Item] { submenu ? Self.questions : Self.main }
    private var useList: Bool {
        reduceMotion || type > .large || heightClass == .compact || frame.maxX < 312 || frame.minY < 380
    }
    private var motion: Animation? { useList ? nil : .spring(response: 0.34, dampingFraction: 0.8) }

    init(isOpen: Binding<Bool>, contextLabel: String, onAction: @escaping (NativeFABAction) -> Void,
         onOpenStateChanged: @escaping (Bool) -> Void = { _ in }) {
        _isOpen = isOpen
        self.contextLabel = contextLabel
        self.onAction = onAction
        self.onOpenStateChanged = onOpenStateChanged
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if isOpen {
                if useList {
                    actionList.offset(y: -66)
                } else {
                    arc
                }
            }
            trigger
        }
        .frame(width: 56, height: 56, alignment: .bottomTrailing)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .sensoryFeedback(.selection, trigger: candidate) { _, value in value != nil }
        .sensoryFeedback(.impact(weight: .light), trigger: isOpen)
        .onChange(of: tracking) { _, active in if !active { clearHover() } }
        .onChange(of: isOpen) { _, open in
            if !open {
                clearHover()
                submenu = false
            }
            onOpenStateChanged(open)
            focus = open ? items.first?.id : "native-fab"
        }
        .onChange(of: submenu) { _, _ in if isOpen { focus = items.first?.id } }
        .onDisappear {
            clearHover()
            if isOpen {
                isOpen = false
                submenu = false
                onOpenStateChanged(false)
            }
        }
    }

    private var trigger: some View {
        Button(action: toggle) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .rotationEffect(.degrees(isOpen ? 135 : 0))
                .frame(width: 56, height: 56)
                .foregroundStyle(ReiseStil.papier)
                .background(ReiseStil.tinte, in: Circle())
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Aktionen schließen" : "Aktionen öffnen")
        .accessibilityIdentifier("native-fab")
        .accessibilityFocused($focus, equals: "native-fab")
        .accessibilityAction(.escape) { close() }
        .simultaneousGesture(holdAndDrag, including: useList ? .subviews : .all)
    }

    private var arc: some View {
        ZStack(alignment: .topTrailing) {
            if submenu {
                Text(contextLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(palette.card, in: Capsule())
                    .allowsHitTesting(false)
            }
            ForEach(items) { item in
                actionButton(item)
                    .position(x: 280 + item.offset.width, y: 294 + item.offset.height)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .frame(width: 308, height: 322)
    }

    private var actionList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                if submenu {
                    Text(contextLabel)
                        .font(.caption)
                        .foregroundStyle(palette.secondaryInk)
                        .padding(.horizontal, 12)
                }
                ForEach(items) { item in actionButton(item) }
            }
            .padding(8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: min(338, max(180, frame.maxX - 18)),
               height: min(max(112, frame.minY - 80), type.isAccessibilitySize ? 530 : (submenu ? 302 : 344)))
        .background(palette.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
    }

    private func actionButton(_ item: Item) -> some View {
        let active = candidate == item.id
        return Button {
            select(item)
        } label: {
            if useList {
                Label(item.title, systemImage: item.symbol)
                    .font(.body.weight(.medium))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .contentShape(Rectangle())
            } else {
                VStack(spacing: 3) {
                    Image(systemName: item.symbol)
                        .font(.title3.weight(.semibold))
                        .frame(width: 50, height: 50)
                        .foregroundStyle(active ? ReiseStil.papier : ReiseStil.tinte)
                        .background(active ? ReiseStil.tinte : Stitch.card, in: Circle())
                        .shadow(color: .black.opacity(0.16), radius: 9, y: 5)
                    Text(item.shortTitle)
                        .font(Stitch.Face.caption.weight(.semibold))
                        .foregroundStyle(palette.ink)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(palette.card, in: Capsule())
                }
                .frame(width: 90, height: 74)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityIdentifier(item.id)
        .accessibilityFocused($focus, equals: item.id)
        .accessibilityAction(.escape) { close() }
    }

    private var holdAndDrag: some Gesture {
        LongPressGesture(minimumDuration: 0.35, maximumDistance: 12)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($tracking) { _, tracking, _ in tracking = true }
            .onChanged { phase in
                guard case .second(true, let drag) = phase else { return }
                if !isOpen { withAnimation(motion) { isOpen = true } }
                if let drag { hover(at: drag.location) }
            }
            .onEnded { phase in
                defer { clearHover() }
                guard case .second(true, let drag?) = phase, isOpen,
                      let item = nearest(to: drag.location), item.id == candidate else { return }
                select(item)
            }
    }

    private func nearest(to location: CGPoint) -> Item? {
        func distance(_ item: Item) -> CGFloat {
            hypot(location.x - frame.midX - item.offset.width, location.y - frame.midY - item.offset.height)
        }
        guard let item = items.min(by: { distance($0) < distance($1) }), distance(item) < 52 else { return nil }
        return item
    }

    private func hover(at point: CGPoint) {
        let item = nearest(to: point)
        guard candidate != item?.id else { return }
        clearHover()
        candidate = item?.id
        if let item, item.action == nil {
            dwellTask = Task { @MainActor in
                do { try await Task.sleep(for: .milliseconds(480)) } catch { return }
                guard isOpen, tracking, candidate == item.id else { return }
                select(item)
            }
        }
    }

    private func clearHover() {
        dwellTask?.cancel()
        dwellTask = nil
        candidate = nil
    }

    private func select(_ item: Item) {
        guard isOpen else { return }
        if let action = item.action {
            close()
            onAction(action)
        } else {
            clearHover()
            withAnimation(motion) { submenu = true }
        }
    }

    private func toggle() {
        if isOpen { close() }
        else { withAnimation(motion) { isOpen = true } }
    }

    private func close() {
        clearHover()
        withAnimation(motion) { isOpen = false }
    }
}
