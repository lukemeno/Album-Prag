import CoreLocation
import Foundation

/// Lokale Minuten ab Mitternacht. Ohne sichere Ortszeit bleibt der feste Farbverlauf erhalten.
enum TripSolarTimes: Equatable, Sendable {
    case normal(sunrise: Int, sunset: Int)
    case polarDay
    case polarNight
    case unavailable

    private static let referenceSunrise = 7 * 60 + 36
    private static let referenceSunset = 19 * 60 + 12

    func isDaylight(at minute: Int) -> Bool {
        switch self {
        case .normal(let sunrise, let sunset): return (sunrise..<sunset).contains(minute)
        case .polarDay: return true
        case .polarNight: return false
        case .unavailable: return (Self.referenceSunrise..<Self.referenceSunset).contains(minute)
        }
    }

    /// Die drei Abschnitte des lokalen Tages werden an den Farbverlauf des Entwurfs angepasst.
    func referenceMinute(for minute: Int) -> Double {
        let local = Double(min(1440, max(0, minute)))
        switch self {
        case .polarDay: return 13 * 60
        case .polarNight: return 0
        case .unavailable: return local
        case .normal(let sunrise, let sunset):
            let start = Double(sunrise), end = Double(sunset)
            let dawn = Double(Self.referenceSunrise), dusk = Double(Self.referenceSunset)
            if local < start { return dawn * local / start }
            if local < end { return dawn + (dusk - dawn) * (local - start) / (end - start) }
            return dusk + (1440 - dusk) * (local - end) / (1440 - end)
        }
    }

    private final class Entry {
        let times: TripSolarTimes
        init(_ times: TripSolarTimes) { self.times = times }
    }
    private static let cache: NSCache<NSString, Entry> = {
        let cache = NSCache<NSString, Entry>()
        cache.countLimit = 128
        return cache
    }()

    static func resolve(day: TripDay, timeZone: TimeZone?, coordinate: CLLocationCoordinate2D?) -> TripSolarTimes {
        guard let timeZone, let coordinate, CLLocationCoordinate2DIsValid(coordinate) else { return .unavailable }
        let key = "\(day.rawValue)|\(timeZone.identifier)|\(coordinate.latitude)|\(coordinate.longitude)" as NSString
        if let entry = cache.object(forKey: key) { return entry.times }
        let times = calculate(day: day, timeZone: timeZone, coordinate: coordinate)
        cache.setObject(Entry(times), forKey: key)
        return times
    }

    private static func calculate(day: TripDay, timeZone: TimeZone, coordinate: CLLocationCoordinate2D) -> TripSolarTimes {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        var local = utc
        local.timeZone = timeZone
        let date = DateComponents(year: Int(day.rawValue.prefix(4)), month: Int(day.rawValue.dropFirst(5).prefix(2)),
                                  day: day.dayOfMonth)
        guard let midnight = utc.date(from: date), let target = local.date(from: date) else { return .unavailable }
        let actual = local.dateComponents([.year, .month, .day], from: target)
        guard actual.year == date.year, actual.month == date.month, actual.day == date.day else { return .unavailable }

        let latitude = coordinate.latitude * .pi / 180
        let zenithCosine = cos(90.833 * Double.pi / 180)
        var sunrise: Int?, sunset: Int?
        var polarDays = 0, polarNights = 0

        // Die UTC-Ereignisse können jenseits der Datumsgrenze zum benachbarten Ortstag gehören.
        for offset in -1...1 {
            let base = midnight.addingTimeInterval(Double(offset) * 86400)
            guard let ordinal = utc.ordinality(of: .day, in: .year, for: base),
                  let length = utc.range(of: .day, in: .year, for: base)?.count else { continue }

            // NOAA General Solar Position Calculations, Sonnenstand zur Tagesmitte.
            // https://gml.noaa.gov/grad/solcalc/solareqns.PDF
            let gamma = 2 * Double.pi * Double(ordinal - 1) / Double(length)
            let correction = 229.18 * (0.000075 + 0.001868 * cos(gamma) - 0.032077 * sin(gamma)
                                       - 0.014615 * cos(2 * gamma) - 0.040849 * sin(2 * gamma))
            let declination = 0.006918 - 0.399912 * cos(gamma) + 0.070257 * sin(gamma)
                - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma)
                - 0.002697 * cos(3 * gamma) + 0.00148 * sin(3 * gamma)
            let cosine = (zenithCosine - sin(latitude) * sin(declination)) / (cos(latitude) * cos(declination))
            if cosine < -1 { polarDays += 1; continue }
            if cosine > 1 { polarNights += 1; continue }
            let halfDay = 4 * acos(cosine) * 180 / .pi
            let noon = 720 - 4 * coordinate.longitude - correction

            func localMinute(_ utcMinute: Double) -> Int? {
                let event = base.addingTimeInterval(utcMinute.rounded() * 60)
                guard local.isDate(event, inSameDayAs: target) else { return nil }
                return local.component(.hour, from: event) * 60 + local.component(.minute, from: event)
            }
            if let rise = localMinute(noon - halfDay) { sunrise = rise }
            if let set = localMinute(noon + halfDay) { sunset = set }
        }
        if polarDays == 3 { return .polarDay }
        if polarNights == 3 { return .polarNight }
        guard let sunrise, let sunset, sunrise < sunset else { return .unavailable }
        return .normal(sunrise: sunrise, sunset: sunset)
    }
}
