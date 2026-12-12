import ArgumentParser
import CoreLocation

/// `lat,lon` in degrees, or "" to clear.
package struct Geo: Equatable, ExpressibleByArgument {
    package let coordinate: CLLocationCoordinate2D?

    package init?(argument: String) {
        if argument.isEmpty { coordinate = nil; return }
        let p = argument.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard p.count == 2, let lat = p[0], let lon = p[1], abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    package static func == (a: Geo, b: Geo) -> Bool {
        a.coordinate?.latitude == b.coordinate?.latitude && a.coordinate?.longitude == b.coordinate?.longitude
    }

    package static func describe(_ c: CLLocationCoordinate2D) -> String { "\(c.latitude),\(c.longitude)" }
}
