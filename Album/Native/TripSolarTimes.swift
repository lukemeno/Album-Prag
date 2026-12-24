import Foundation
import CoreLocation

/// Offline NOAA sunrise and sunset approximation. Results are local minutes for the requested day.
struct TripSolarTimes: Equatable, Sendable {
    let sunriseMinute: Int?
    let sunsetMinute: Int?
    let isPolarDay: Bool
    let isPolarNight: Bool

    static func calculate(day: TripDay, coordinate: CLLocationCoordinate2D, timeZone: TimeZone) -> Self {
        guard let year = Int(day.rawValue.prefix(4)), let month = Int(day.rawValue.dropFirst(5).prefix(2)),
              let dayNumber = Int(day.rawValue.suffix(2)) else { return .init(sunriseMinute: nil, sunsetMinute: nil, isPolarDay: false, isPolarNight: false) }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        guard let localNoon = calendar.date(from: DateComponents(year: year, month: month, day: dayNumber, hour: 12)),
              let ordinal = calendar.ordinality(of: .day, in: .year, for: localNoon) else {
            return .init(sunriseMinute: nil, sunsetMinute: nil, isPolarDay: false, isPolarNight: false)
        }
        let latitude = coordinate.latitude * .pi / 180
        let longitude = coordinate.longitude
        func event(isSunrise: Bool) -> (Int?, Bool?) {
            let longitudeHour = longitude / 15
            let t = Double(ordinal) + ((isSunrise ? 6 : 18) - longitudeHour) / 24
            let meanAnomaly = 0.9856 * t - 3.289
            var trueLongitude = meanAnomaly + 1.916 * sin(meanAnomaly * .pi / 180) + 0.020 * sin(2 * meanAnomaly * .pi / 180) + 282.634
            trueLongitude = trueLongitude.truncatingRemainder(dividingBy: 360); if trueLongitude < 0 { trueLongitude += 360 }
            var rightAscension = atan(0.91764 * tan(trueLongitude * .pi / 180)) * 180 / .pi
            rightAscension = rightAscension.truncatingRemainder(dividingBy: 360); if rightAscension < 0 { rightAscension += 360 }
            let longitudeQuadrant = floor(trueLongitude / 90) * 90
            let raQuadrant = floor(rightAscension / 90) * 90
            rightAscension = (rightAscension + longitudeQuadrant - raQuadrant) / 15
            let sinDeclination = 0.39782 * sin(trueLongitude * .pi / 180)
            let cosDeclination = cos(asin(sinDeclination))
            let cosHourAngle = (cos(90.833 * .pi / 180) - sinDeclination * sin(latitude)) / (cosDeclination * cos(latitude))
            if cosHourAngle < -1 { return (nil, true) }
            if cosHourAngle > 1 { return (nil, false) }
            let hourAngle = (isSunrise ? 360 - acos(cosHourAngle) * 180 / .pi : acos(cosHourAngle) * 180 / .pi) / 15
            let localMeanTime = hourAngle + rightAscension - 0.06571 * t - 6.622
            var utcHour = (localMeanTime - longitudeHour).truncatingRemainder(dividingBy: 24)
            if utcHour < 0 { utcHour += 24 }
            var utcCalendar = Calendar(identifier: .gregorian)
            utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!
            guard let utcNoon = utcCalendar.date(from: DateComponents(year: year, month: month, day: dayNumber, hour: 12)),
                  let eventDate = utcCalendar.date(byAdding: .second, value: Int(((utcHour - 12) * 3600).rounded()), to: utcNoon) else { return (nil, nil) }
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: eventDate)
            guard parts.year == year, parts.month == month, parts.day == dayNumber,
                  let hour = parts.hour, let minute = parts.minute else { return (nil, nil) }
            return (hour * 60 + minute, nil)
        }
        let rise = event(isSunrise: true), set = event(isSunrise: false)
        if rise.1 == true && set.1 == true { return .init(sunriseMinute: nil, sunsetMinute: nil, isPolarDay: true, isPolarNight: false) }
        if rise.1 == false && set.1 == false { return .init(sunriseMinute: nil, sunsetMinute: nil, isPolarDay: false, isPolarNight: true) }
        return .init(sunriseMinute: rise.0, sunsetMinute: set.0, isPolarDay: false, isPolarNight: false)
    }
}
