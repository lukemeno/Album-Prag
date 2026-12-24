import Foundation
import CoreLocation

#if ALBUM_PERSONAL_WEATHER
enum PersonalForecast {
    private struct Forecast: Decodable {
        let current: Current
        let hourly: Hourly

        struct Current: Decodable {
            let time: TimeInterval
            let temperature_2m: Double
            let weather_code: Int
            let rain: Double?
            let showers: Double?
        }
        struct Hourly: Decodable {
            let time: [TimeInterval]
            let precipitation_probability: [Int?]
            let weather_code: [Int?]
        }
    }

    private struct Locations: Decodable {
        let results: [Location]?
        struct Location: Decodable {
            let latitude: Double
            let longitude: Double
            let timezone: String?
        }
    }

    static func fetch(city: String) async throws -> AlbumWeather {
        let coordinate: CLLocationCoordinate2D
        let zone: TimeZone?
        if let place = try? await CLGeocoder().geocodeAddressString(city).first, let location = place.location {
            coordinate = location.coordinate
            zone = place.timeZone
        } else {
            try Task.checkCancellation()
            var query = URLComponents()
            query.scheme = "https"
            query.host = "geocoding-api.open-meteo.com"
            query.path = "/v1/search"
            query.queryItems = [URLQueryItem(name:"name",value:city), URLQueryItem(name:"language",value:"de"),
                                URLQueryItem(name:"count",value:"1")]
            let locations = try JSONDecoder().decode(Locations.self, from: await data(from:query.url))
            guard let match = locations.results?.first else { throw URLError(.cannotFindHost) }
            coordinate = CLLocationCoordinate2D(latitude:match.latitude, longitude:match.longitude)
            zone = match.timezone.flatMap(TimeZone.init(identifier:))
        }
        return try await weather(at:coordinate, timeZone:zone, city:city)
    }

    static func url(for coordinate: CLLocationCoordinate2D) throws -> URL {
        guard CLLocationCoordinate2DIsValid(coordinate) else { throw URLError(.badURL) }
        var query = URLComponents()
        query.scheme = "https"
        query.host = "api.open-meteo.com"
        query.path = "/v1/forecast"
        func rounded(_ number: Double) -> String {
            String(format:"%.2f",locale:Locale(identifier:"en_US_POSIX"),number)
        }
        query.queryItems = [
            URLQueryItem(name:"latitude",value:rounded(coordinate.latitude)),
            URLQueryItem(name:"longitude",value:rounded(coordinate.longitude)),
            URLQueryItem(name:"current",value:"temperature_2m,weather_code,rain,showers"),
            URLQueryItem(name:"hourly",value:"precipitation_probability,weather_code"),
            URLQueryItem(name:"forecast_hours",value:"7"),
            URLQueryItem(name:"timeformat",value:"unixtime")
        ]
        guard let url = query.url else { throw URLError(.badURL) }
        return url
    }

    private static let session = URLSession(configuration:.ephemeral)

    private static func data(from url: URL?) async throws -> Data {
        guard let url else { throw URLError(.badURL) }
        let (data, response) = try await session.data(for: URLRequest(url:url, timeoutInterval:12))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    static func weather(at coordinate: CLLocationCoordinate2D, timeZone:TimeZone?, city:String) async throws -> AlbumWeather {
        let bytes = try await data(from:url(for:coordinate))
        return try decode(bytes, timeZone:timeZone, city:city)
    }

    static func decode(_ data:Data, timeZone:TimeZone?, city:String) throws -> AlbumWeather {
        let forecast = try JSONDecoder().decode(Forecast.self,from:data)
        let current = forecast.current
        let hourly = forecast.hourly
        guard hourly.time.count == hourly.precipitation_probability.count,
              hourly.time.count == hourly.weather_code.count,
              (-110...70).contains(current.temperature_2m) else { throw URLError(.cannotParseResponse) }
        let rainCodes: Set<Int> = [51,53,55,56,57,61,63,65,66,67,80,81,82,95,96,99]
        let wet = rainCodes.contains(current.weather_code) || (current.rain ?? 0) + (current.showers ?? 0) > 0
        let soon = hourly.time.indices.contains { i in
            let delta = hourly.time[i] - current.time
            guard delta >= 0, delta <= 21600 else { return false }
            let code = hourly.weather_code[i] ?? -1
            if (71...77).contains(code) || (85...86).contains(code) { return false }
            return rainCodes.contains(code) || (hourly.precipitation_probability[i] ?? 0) >= 55
        }
        let description: (String,String) = switch current.weather_code {
        case 0: ("Klar","sun.max.fill")
        case 1,2: ("Leicht bewölkt","cloud.sun.fill")
        case 3: ("Bedeckt","cloud.fill")
        case 45,48: ("Nebel","cloud.fog.fill")
        case 51...57: ("Nieselregen","cloud.drizzle.fill")
        case 61...67: ("Regen","cloud.rain.fill")
        case 71...77,85,86: ("Schnee","cloud.snow.fill")
        case 80...82: ("Schauer","cloud.heavyrain.fill")
        case 95...99: ("Gewitter","cloud.bolt.rain.fill")
        default: ("Wetter am Reiseziel","thermometer.medium")
        }
        return AlbumWeather(isRaining:wet, temperature:current.temperature_2m, symbol:description.1,
                            summary:description.0, rainExpected:soon, timeZone:timeZone, attribution:nil, city:city)
    }
}
#endif
