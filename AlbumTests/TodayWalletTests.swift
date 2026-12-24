import XCTest
import UIKit
import PDFKit
@testable import Album

final class TodayWalletTests: XCTestCase {
    @MainActor func testOriginalRequiresTheCorrectLocalReadablePDF() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let doc = TravelDocument(name: "Zug", filename: "zug.pdf", extractedText: "Kopie")
        let path = root.appendingPathComponent(doc.filename)
        XCTAssertNil(LocalBookingPDF(doc, in: root))
        try Data("Kein PDF".utf8).write(to: path)
        XCTAssertNil(LocalBookingPDF(doc, in: root))
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 240, height: 100))
        let data = renderer.pdfData { context in
            context.beginPage()
            ("Augsburg" as NSString).draw(at: CGPoint(x: 10, y: 10), withAttributes: nil)
        }
        try data.write(to: path)
        let actual = try XCTUnwrap(LocalBookingPDF(doc, in: root))
        XCTAssertEqual(actual.url, path)
        XCTAssertTrue(actual.pdf.string?.contains("Augsburg") == true)
        let alias = TravelDocument(name: "Andere Reise", filename: "anderes.pdf", extractedText: "")
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent(alias.filename), withDestinationURL: path)
        XCTAssertNil(LocalBookingPDF(alias, in: root))
    }

    private func leg(_ number: String, _ date: String, _ direction: FlightLeg.Direction,
                     time: String = "12:00") -> FlightLeg {
        FlightLeg(direction: direction, number: number, from: "BER", to: "VIE",
                  date: date, departure: time, arrival: "14:00")
    }

    private func order(_ trip: TripInfo, on date: String, documents: [TravelDocument] = []) throws -> [String] {
        let day = try XCTUnwrap(TripDay(rawValue: date))
        return TodayWalletCard.ordered(for: day, trip: trip, documents: documents).map { card in
            switch card {
            case .flight(let flight): flight.number
            case .hotel(let name, _): name
            case .pdf(let document): document.id
            }
        }
    }

    func testArrivalStayAndReturnPrioritizeRelevantCardsAndPreservePDFIdentity() throws {
        var trip = TripInfo()
        trip.startDate = TripDay(rawValue: "2027-05-04")
        trip.hotel = "Pension am Park"
        trip.flights = [leg("Back", "2027-05-10", .inbound), leg("Out", "04.05.2027", .outbound)]
        let docs = ["one", "two"].map {
            TravelDocument(id: $0, name: "Ticket", filename: $0 + ".pdf", extractedText: "")
        }
        XCTAssertEqual(try order(trip, on: "2027-05-04", documents: docs),
                       ["Out", "Pension am Park", "Back", "one", "two"])
        XCTAssertEqual(try order(trip, on: "2027-05-08", documents: docs),
                       ["Back", "Pension am Park", "one", "two"])
        XCTAssertEqual(try order(trip, on: "2027-05-10"), ["Back", "Pension am Park"])
        XCTAssertEqual(try order(trip, on: "2027-05-11"), ["Pension am Park"])
    }

    func testArrivalWithoutOutboundFlightShowsHotelBeforeFutureReturn() throws {
        var trip = TripInfo()
        trip.startDate = TripDay(rawValue: "2027-05-04")
        trip.hotelDetails = HotelDetails(name: "Haus am See")
        trip.flights = [leg("Back", "10.05.2027", .inbound)]
        XCTAssertEqual(try order(trip, on: "2027-05-04"), ["Haus am See", "Back"])
    }

    func testSameDayLegsUseDepartureOrderAndRealMonth() throws {
        var trip = TripInfo()
        let early = leg("Early", "04.05.2027", .outbound, time: "9:00")
        trip.flights = [leg("Late", "2027-05-04", .outbound, time: "18:00"), early]
        XCTAssertEqual(try order(trip, on: "2027-05-04"), ["Early", "Late"])
        XCTAssertEqual(early.shortDate(in: TripCalendar(trip: trip)), "4. Mai")
    }

    func testNoFabricatedCardsForEmptyOrUnusableData() throws {
        var trip = TripInfo()
        XCTAssertTrue(try order(trip, on: "2027-05-04").isEmpty)
        trip.hotel = " "
        trip.hotelDetails = HotelDetails()
        let invalid = leg("Unknown", "31.02.2027", .inbound)
        trip.flights = [invalid]
        let unsafe = TravelDocument(name: "Ticket", filename: "../ticket.pdf", extractedText: "")
        XCTAssertTrue(try order(trip, on: "2027-05-04", documents: [unsafe]).isEmpty)
        XCTAssertEqual(invalid.shortDate(in: TripCalendar(trip: trip)), invalid.date)
    }
}
