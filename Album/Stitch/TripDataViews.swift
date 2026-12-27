import SwiftUI
import MapKit

/// Ein Flug als Ticket: Strecke, Zeiten, Flugnummer, Buchungscode.
struct FlightCard: View {
    let flight: FlightLeg
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            HStack {
                Text(flight.direction == .outbound ? "Hinflug" : "Rückflug").schrift(.klein.semibold).foregroundStyle(Stitch.action)
                Spacer()
                Text(flight.date).schrift(.klein.semibold).monospacedDigit().foregroundStyle(Stitch.inkSoft)
            }
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    airport(flight.departure, flight.from, alignment: .leading)
                    Spacer()
                    Image(systemName: "airplane").font(.title3).foregroundStyle(Stitch.action)
                        .accessibilityHidden(true)
                    Spacer()
                    airport(flight.arrival, flight.to, alignment: .trailing)
                }
                VStack(alignment: .leading, spacing: Stitch.Space.s) {
                    airport(flight.departure, flight.from, alignment: .leading)
                    airport(flight.arrival, flight.to, alignment: .leading)
                }
            }
            .foregroundStyle(Stitch.ink)
            PerforationLine()
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Stitch.Space.l) { facts }
                VStack(alignment: .leading, spacing: Stitch.Space.s) { facts }
            }
        }
        .stitchCard()
    }

    @ViewBuilder private var facts: some View {
        fact("Flug", [flight.airline, flight.number].compactMap { $0 }.joined(separator: " "))
        if let arriveBy = flight.arriveBy { fact("Am Flughafen", "ab \(arriveBy)") }
        if let code = flight.bookingCode { fact("Buchungscode", code, copyable: true) }
    }

    private func airport(_ time: String, _ place: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: Stitch.Space.xxs) {
            Text(time).schrift(.seitentitel).monospacedDigit()
            Text(place).font(Stitch.Face.code(.subheadline))
        }
    }

    @ViewBuilder private func fact(_ label: String, _ value: String, copyable: Bool = false) -> some View {
        let base = VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(label).schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
            Text(value).font(Stitch.Face.code(.subheadline)).foregroundStyle(Stitch.ink)
                .textSelection(.enabled)
        }
        .contextMenu { if copyable { Button("Kopieren", systemImage: "doc.on.doc") { UIPasteboard.general.string = value } } }
        .accessibilityElement(children: .combine)
        if copyable {
            base.accessibilityAction(named: "Kopieren") { UIPasteboard.general.string = value }
        } else {
            base
        }
    }

}

/// Das Hotel: Adresse (öffnet Karten), Check-in, Check-out und was inklusive ist.
struct HotelCard: View {
    let name: String
    let details: HotelDetails
    var body: some View {
        VStack(alignment: .leading, spacing: Stitch.Space.s) {
            Text(name).schrift(.ort).foregroundStyle(Stitch.ink)
            if let address = details.address {
                Button {
                    let query = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                    if let url = URL(string: "maps://?q=\(query)") { UIApplication.shared.open(url) }
                } label: {
                    Label(address, systemImage: "mappin.and.ellipse").schrift(.neben).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: TageslichtMetrics.hit, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(Stitch.action)
            }
            if details.checkIn != nil || details.checkOut != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: Stitch.Space.l) { checkTimes }
                    VStack(alignment: .leading, spacing: Stitch.Space.s) { checkTimes }
                }
            }
            if !details.included.isEmpty {
                VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
                    Text("Inklusive").schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
                    ForEach(details.included, id: \.self) { item in
                        Label(item, systemImage: "checkmark").schrift(.neben).foregroundStyle(Stitch.ink)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .stitchCard()
    }
    @ViewBuilder private var checkTimes: some View {
        if let checkIn = details.checkIn { fact("Check-in", "ab \(checkIn)") }
        if let checkOut = details.checkOut { fact("Check-out", "bis \(checkOut)") }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Stitch.Space.xxs) {
            Text(label).schrift(.klein.semibold).foregroundStyle(Stitch.inkSoft)
            Text(value).schrift(.neben.semibold).monospacedDigit().foregroundStyle(Stitch.ink)
        }
    }
}

/// Nach dem Hochladen: was im PDF gefunden wurde, zum Übernehmen.
struct ExtractedTripSheet: View {
    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let extracted: ExtractedTrip
    @State private var applying = false
    @State private var applied = 0
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            Group {
                if extracted.isEmpty {
                    sheetContent
                } else {
                    sheetContent
                        .festeAktion {
                            if let saveError {
                                Label(saveError, systemImage: "exclamationmark.circle")
                                    .schrift(.klein)
                                    .foregroundStyle(Stitch.action)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Button(applying ? "Wird übernommen …" : "Übernehmen") {
                                apply()
                            }
                            .buttonStyle(StitchButton(primary: true))
                            .disabled(applying)
                        }
                }
            }
            .background(PaperBackground())
            .blattKopf("Aus dem PDF gelesen", closeLabel: "Nicht jetzt", onClose: { dismiss() })
            .sensoryFeedback(.success, trigger: applied)
        }
    }

    private var sheetContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.s) {
                Text("Das steht in deinen Unterlagen. Mit „Übernehmen“ kommt alles in die Reisedaten und das Hotel auf die Karte.")
                    .schrift(.neben).foregroundStyle(Stitch.inkSoft)
                ForEach(extracted.flights) { FlightCard(flight: $0) }
                if let name = extracted.hotel.name {
                    HotelCard(name: name, details: extracted.hotel)
                }
                if !extracted.travelers.isEmpty || extracted.bookingNumber != nil {
                    VStack(alignment: .leading, spacing: Stitch.Space.xs) {
                        if !extracted.travelers.isEmpty {
                            Label(extracted.travelers.joined(separator: " & "), systemImage: "person.2.fill")
                        }
                        if let number = extracted.bookingNumber {
                            Label("Buchungsnummer \(number)", systemImage: "number").textSelection(.enabled)
                        }
                    }
                    .schrift(.neben.semibold).foregroundStyle(Stitch.ink)
                }
                ForEach(extracted.notes, id: \.self) { note in
                    Label(note, systemImage: "info.circle").schrift(.klein).foregroundStyle(Stitch.inkSoft)
                }
                if extracted.isEmpty {
                    Text("In diesem PDF wurden keine Flüge oder Hoteldaten erkannt. Das Dokument bleibt trotzdem gespeichert.")
                        .schrift(.text).foregroundStyle(Stitch.inkSoft)
                }
            }
            .padding(Stitch.Space.page)
        }
    }

    private func apply() {
        saveError = nil
        applying = true
        Task {
            guard await store.applyExtraction(extracted) else {
                applying = false
                saveError = store.takeError() ?? "Die Daten konnten nicht gespeichert werden."
                return
            }
            applying = false
            applied += 1
            dismiss()
        }
    }
}
