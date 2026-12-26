import SwiftUI

/// Wann ein Ort abgehakt wurde. Bleibt auf diesem iPhone; geteilt wird nur, dass er besucht ist.
enum VisitTimes {
    private static let key = "album.visitTimes"

    private static func scopedKey(placeID: String, albumID: String) -> String {
        "\(albumID)|\(placeID)"
    }

    static func date(for placeID: String) -> Date? {
        (UserDefaults.standard.dictionary(forKey: key)?[placeID] as? Double).map(Date.init(timeIntervalSince1970:))
    }

    static func set(_ date: Date?, for placeID: String) {
        var times = UserDefaults.standard.dictionary(forKey: key) ?? [:]
        times[placeID] = date?.timeIntervalSince1970
        UserDefaults.standard.set(times, forKey: key)
    }

    static func date(for placeID: String, albumID: String) -> Date? {
        let dict = UserDefaults.standard.dictionary(forKey: key)
        if let scoped = dict?[scopedKey(placeID: placeID, albumID: albumID)] as? Double {
            return Date(timeIntervalSince1970: scoped)
        }
        // Fallback auf ältere, nicht nach Reise getrennte Einträge.
        return (dict?[placeID] as? Double).map(Date.init(timeIntervalSince1970:))
    }

    static func record(_ placeID: String, albumID: String, at date: Date = .now) {
        var times = UserDefaults.standard.dictionary(forKey: key) ?? [:]
        times[scopedKey(placeID: placeID, albumID: albumID)] = date.timeIntervalSince1970
        UserDefaults.standard.set(times, forKey: key)
    }

    static func clear(_ placeID: String, albumID: String) {
        var times = UserDefaults.standard.dictionary(forKey: key) ?? [:]
        times.removeValue(forKey: scopedKey(placeID: placeID, albumID: albumID))
        UserDefaults.standard.set(times, forKey: key)
    }
}

/// „Besucht“ auf Mint; ein Tippen hakt den Ort ab.
struct BesuchtKnopf: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label("Besucht", systemImage: "checkmark")
                .schrift(.text.semibold)
                .foregroundStyle(Stitch.Stamp.ink)
                .padding(.horizontal, Stitch.Space.m)
                .frame(maxWidth: .infinity, minHeight: Stitch.Size.button)
                .background(Stitch.Stamp.mint, in: RoundedRectangle(cornerRadius: Stitch.Size.button / 2, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(KartenDruck())
        .accessibilityLabel("Als besucht markieren")
        .accessibilityIdentifier("Besucht-Spur")
    }
}

struct VisitedStamp: View {
    @ScaledMetric(relativeTo: .footnote) private var labelSize: CGFloat = 12
    @ScaledMetric(relativeTo: .title2) private var iconSize: CGFloat = 24

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: "checkmark").font(.system(size: min(iconSize, 30), weight: .bold))
            Text("Besucht")
                .font(.system(size: min(labelSize, 16), weight: .bold))
                .minimumScaleFactor(0.8)
                .lineLimit(1)
        }
            .foregroundStyle(Stitch.Stamp.ink)
            .frame(width: 96, height: 96)
            .background(Stitch.Stamp.mint, in: Circle())
            .background(Circle().inset(by: -4).fill(ReiseStil.papier))
            .overlay(Circle().inset(by: 7).stroke(Stitch.Stamp.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
            .rotationEffect(.degrees(-9))
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
