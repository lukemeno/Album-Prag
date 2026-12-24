import SwiftUI
import SceneKit
import Metal

struct TripWorld: Hashable, Sendable {
    enum Landscape: String, Sendable {
        case prague, lisbon, paris, japan, ice, coast, mountain, city
        var model: String? {
            switch self {
            case .prague: "Prague"
            case .lisbon: "Lisbon"
            default: nil
            }
        }

        static func resolve(_ destination: String, places: [Place]) -> Self {
            let city = words(destination)
            func has(_ terms: String) -> Bool { !city.isDisjoint(with: terms.split(separator: " ").map(String.init)) }
            if has("prag prague praha") { return .prague }
            if has("lisboa lisbon lissabon") { return .lisbon }
            if has("paris") { return .paris }
            if has("japan tokio tokyo 東京 日本 kioto kyoto osaka") { return .japan }
            if has("island iceland reykjavik akureyri") { return .ice }
            if has("mallorca palma amalfi amalfikuste ibiza kreta sardinien sizilien balearen madeira bali malediven santorini malta sylt strand meer coast beach meeresrauschen dubrovnik nizza barcelona venedig teneriffa hawaii korfu") { return .coast }
            if has("alpen dolomiten tirol schweiz innsbruck berge zermatt allgau sudtirol ski wanderurlaub zugspitze") { return .mountain }
            if places.contains(where: { !$0.deleted && $0.coordinate != nil }) { return .city }
            let hints = Set(places.flatMap { words($0.title + " " + $0.category) })
            if !hints.isDisjoint(with: ["strand","playa","beach","hafen","port","bucht","marina","insel"]) { return .coast }
            if !hints.isDisjoint(with: ["gipfel","gletscher","alm","hutte","berg","mountain","wandern"]) { return .mountain }
            return .city
        }

        private static func words(_ name: String) -> Set<String> {
            Set(name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                .split { !$0.isLetter }.map(String.init))
        }
    }

    struct Spot: Hashable, Identifiable, Sendable {
        let id: String
        let title: String
        let visited: Bool
        let votes: Int
        let category: String
        let bearing: Double
    }

    let landscape: Landscape
    let seed: Int
    let spots: [Spot]
    /// Compact plan from stored coordinates. Drawn for an unknown city; finished models and motifs leave it unused.
    let geography: WorldGeography
    let flight: Bool
    let hour: Int
    let rain: Bool
    var night: Bool { hour < 6 || hour >= 20 }
    var twilight: Bool { hour == 6 || hour == 7 || hour == 18 || hour == 19 }
    var url: URL? { landscape.model.flatMap { Bundle.main.url(forResource: $0, withExtension: "usdz") } }

    init(data: AlbumData, now: Date = Date(), weather: AlbumWeather? = nil, keepsake: Bool = false, guestVotes: [String:Int] = [:]) {
        let trip = data.trip
        let destination = trip.destination?.nilIfEmpty ?? trip.title ?? ""
        let chosen = data.places.filter {
            !$0.deleted && ($0.visited || $0.franked || $0.plannedDate != nil || (!$0.deferred && (!$0.approvals.isEmpty || guestVotes[$0.id, default: 0] > 0)))
        }
        let linked = Set(data.tripMemories.compactMap { !$0.deleted ? $0.placeID : nil })
        let all = chosen + data.places.filter { p in !p.deleted && linked.contains(p.id) && !chosen.contains(where: { $0.id == p.id }) }
        let geo = all.compactMap(\.coordinate)
        let lat = geo.reduce(0) { $0 + $1.latitude } / Double(max(1, geo.count))
        let lon = geo.reduce(0) { $0 + $1.longitude } / Double(max(1, geo.count))
        let points = all.map { p -> Spot in
            let bearing = p.coordinate.map { atan2($0.latitude - lat, $0.longitude - lon) } ?? 0
            return Spot(id: p.id, title: p.title, visited: p.visited || linked.contains(p.id),
                        votes: Set(p.approvals).count + guestVotes[p.id, default: 0], category: p.category, bearing: bearing)
        }
        spots = points.sorted {
            if $0.visited != $1.visited { return $0.visited }
            if $0.votes != $1.votes { return $0.votes > $1.votes }
            return $0.id < $1.id
        }
        geography = WorldGeography.layout(all)
        landscape = Landscape.resolve(destination, places: all)
        seed = destination.lowercased().utf8.reduce(17) { ($0 &* 31 &+ Int($1)) & 0x7fffffff }
        flight = !(trip.flights ?? []).isEmpty || !trip.flightNumber.isEmpty
        var clock = Calendar(identifier: .gregorian)
        clock.timeZone = TimeZone(identifier: trip.timeZoneIdentifier ?? "") ?? weather?.timeZone ?? .current
        hour = keepsake ? 15 : clock.component(.hour, from: now)
        rain = !keepsake && weather?.isRaining == true
    }

    var skyline: [Color] {
        if night { return [Color(red: 0.13, green: 0.13, blue: 0.31), Color(red: 0.29, green: 0.31, blue: 0.61)] }
        if rain { return [Color(red: 0.78, green: 0.84, blue: 0.92), Color(red: 0.69, green: 0.75, blue: 0.87)] }
        if twilight { return [Color(red: 1, green: 0.86, blue: 0.77), Color(red: 0.97, green: 0.76, blue: 0.79)] }
        return [Color(red: 0.88, green: 0.88, blue: 1), Color(red: 0.79, green: 0.81, blue: 1)]
    }
}

/// Compact plan built only from stored coordinates and categories. Shapes are abstract silhouettes, never named landmarks.
struct WorldGeography: Hashable, Sendable {
    struct Plot: Hashable, Sendable {
        let id: String
        let x: Float
        let z: Float
        let kind: Kind
        let planned: Bool
    }

    enum Kind: String, Hashable, Sendable {
        case stay, table, lookout, shop, mark, garden, house
    }

    let plots: [Plot]
    /// Planned places that received a plot, ordered by day and then day order. A path needs two.
    let route: [String]

    static let empty = WorldGeography(plots: [], route: [])

    static func layout(_ places: [Place]) -> WorldGeography {
        var seen = Set<String>()
        var located: [Located] = []
        for place in places {
            guard !place.deleted, let coordinate = place.coordinate, seen.insert(place.id).inserted else { continue }
            located.append(Located(place: place, latitude: coordinate.latitude, longitude: coordinate.longitude))
        }
        let planned = located.filter { $0.place.plannedDate != nil }.sorted(by: Self.earlier)
        let other = located.filter { $0.place.plannedDate == nil }.sorted { left, right in
            if left.place.visited != right.place.visited { return left.place.visited && !right.place.visited }
            let votes = Set(left.place.approvals).count
            let otherVotes = Set(right.place.approvals).count
            if votes != otherVotes { return votes > otherVotes }
            return left.place.id < right.place.id
        }
        let chosen = Array((planned + other).prefix(limit))
        guard !chosen.isEmpty else { return .empty }
        let route = chosen.filter { $0.place.plannedDate != nil }.map(\.place.id)
        return WorldGeography(plots: project(chosen), route: route)
    }

    private static let limit = 12
    private static let width = 3.0
    private static let depth = 2.2
    private static let gap: Float = 0.66

    private struct Located {
        let place: Place
        let latitude: Double
        let longitude: Double
    }

    private struct Draft {
        var id: String
        var x: Float
        var z: Float
        var kind: Kind
        var planned: Bool
    }

    private static func earlier(_ left: Located, _ right: Located) -> Bool {
        let leftDay = left.place.plannedDate
        let rightDay = right.place.plannedDate
        if leftDay != rightDay {
            guard let leftDay, let rightDay else { return leftDay != nil }
            return leftDay < rightDay
        }
        let leftOrder = left.place.dayOrder ?? Int.max
        let rightOrder = right.place.dayOrder ?? Int.max
        if leftOrder != rightOrder { return leftOrder < rightOrder }
        return left.place.id < right.place.id
    }

    private static func kind(for category: String) -> Kind {
        let words = Set(category.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .split { !$0.isLetter }.map(String.init))
        if !words.isDisjoint(with: ["unterkunft", "hotel", "hostel", "pension", "lodging"]) { return .stay }
        if !words.isDisjoint(with: ["essen", "trinken", "cafe", "restaurant", "bar"]) { return .table }
        if !words.isDisjoint(with: ["aussicht", "lookout", "viewpoint"]) { return .lookout }
        if !words.isDisjoint(with: ["shopping", "shop", "laden", "markt", "market"]) { return .shop }
        if !words.isDisjoint(with: ["park", "garten", "garden"]) { return .garden }
        if !words.isDisjoint(with: ["sehenswert", "museum", "galerie", "gallery", "kirche", "kultur"]) { return .mark }
        return .house
    }

    private static func project(_ places: [Located]) -> [Plot] {
        let longitudes = unwrap(places.map(\.longitude))
        let latitudes = places.map(\.latitude)
        let midLat = latitudes.reduce(0, +) / Double(latitudes.count)
        let midLon = longitudes.reduce(0, +) / Double(longitudes.count)
        let metersLat = 111_320.0
        let metersLon = 111_320.0 * max(cos(midLat * .pi / 180), 0)
        var east = [Double]()
        var north = [Double]()
        east.reserveCapacity(places.count)
        north.reserveCapacity(places.count)
        for index in places.indices {
            east.append((longitudes[index] - midLon) * metersLon)
            north.append((places[index].latitude - midLat) * metersLat)
        }
        let widthM = max((east.max() ?? 0) - (east.min() ?? 0), 0)
        let depthM = max((north.max() ?? 0) - (north.min() ?? 0), 0)
        let scale = fit(width: widthM, depth: depthM)
        var drafts = places.enumerated().map { index, item in
            Draft(id: item.place.id, x: Float(east[index] * scale), z: Float(-north[index] * scale),
                  kind: kind(for: item.place.category), planned: item.place.plannedDate != nil)
        }
        separate(&drafts)
        return drafts.map { Plot(id: $0.id, x: $0.x, z: $0.z, kind: $0.kind, planned: $0.planned) }
    }

    /// Fits the longer geographic side into the island. A sub-meter cluster stays put and is fanned out later.
    private static func fit(width: Double, depth: Double) -> Double {
        if width < 1, depth < 1 { return 0 }
        let fitX = width < 1 ? Double.greatestFiniteMagnitude : Self.width / width
        let fitZ = depth < 1 ? Double.greatestFiniteMagnitude : Self.depth / depth
        return min(fitX, fitZ)
    }

    /// Shortest arc, so a plan that crosses 180° does not stretch around the world.
    private static func unwrap(_ longitudes: [Double]) -> [Double] {
        guard !longitudes.isEmpty else { return [] }
        let radians = longitudes.map { $0 * .pi / 180 }
        let count = Double(radians.count)
        let mean = atan2(radians.reduce(0) { $0 + sin($1) } / count, radians.reduce(0) { $0 + cos($1) } / count) * 180 / .pi
        return longitudes.map { longitude in
            var delta = longitude - mean
            if delta > 180 { delta -= 360 }
            else if delta < -180 { delta += 360 }
            return mean + delta
        }
    }

    private static func separate(_ points: inout [Draft]) {
        guard points.count > 1 else { return }
        let stacked = points.allSatisfy { hypot($0.x - points[0].x, $0.z - points[0].z) < 0.02 }
        if stacked {
            let radius = min(Float(0.78), 0.34 * Float(max(points.count - 1, 1)))
            for index in points.indices {
                let angle = Float(index) / Float(points.count) * 2 * .pi - .pi / 2
                points[index].x = cos(angle) * radius
                points[index].z = sin(angle) * radius
            }
            return
        }
        let halfX = Float(width / 2)
        let halfZ = Float(depth / 2)
        for _ in 0..<6 {
            var moved = false
            for i in points.indices {
                for j in (i + 1)..<points.count {
                    var dx = points[j].x - points[i].x
                    var dz = points[j].z - points[i].z
                    let distance = hypot(dx, dz)
                    guard distance < gap else { continue }
                    if distance < 0.000_1 { dx = gap; dz = 0 }
                    let span = distance < 0.000_1 ? gap : distance
                    let push = (gap - min(distance, gap)) / 2
                    points[i].x -= dx / span * push
                    points[i].z -= dz / span * push
                    points[j].x += dx / span * push
                    points[j].z += dz / span * push
                    moved = true
                }
            }
            for index in points.indices {
                points[index].x = min(max(points[index].x, -halfX), halfX)
                points[index].z = min(max(points[index].z, -halfZ), halfZ)
            }
            if !moved { break }
        }
    }
}

private final class WorldBuilder {
    let world: TripWorld
    let scene: SCNScene
    let root: SCNNode
    let ink = 0x233359, teal = 0x148b87, ivory = 0xfff0cc, red = 0xed593e, gold = 0xffba39
    let rose = 0xf59789, sky = 0x7fc4ee, leaf = 0x55b589
    var materials = [Int: SCNMaterial]()

    init(_ world: TripWorld) {
        self.world = world
        let loaded = world.url.flatMap { try? SCNScene(url: $0, options: [.convertToYUp: true]) }
        scene = loaded ?? SCNScene()
        root = scene.rootNode
        if loaded == nil { buildIsland() }
        decorate()
    }

    func color(_ rgb: Int) -> UIColor {
        UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }

    @discardableResult func node(_ geometry: SCNGeometry, _ x: Float, _ y: Float, _ z: Float, _ tint: Int, on parent: SCNNode? = nil) -> SCNNode {
        let item = SCNNode(geometry: geometry)
        let material: SCNMaterial
        if let shared = materials[tint] { material = shared }
        else {
            material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.roughness.contents = 0.55
            material.diffuse.contents = color(tint)
            if world.night && tint == gold { material.emission.contents = color(0xff9f40) }
            materials[tint] = material
        }
        geometry.materials = [material]
        item.position = SCNVector3(x, y, z)
        (parent ?? root).addChildNode(item)
        return item
    }

    @discardableResult func block(_ x: Float, _ y: Float, _ z: Float, _ w: Float, _ h: Float, _ d: Float, _ tint: Int, on parent: SCNNode? = nil) -> SCNNode {
        let shape = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(d), chamferRadius: min(0.055, CGFloat(min(w,h,d)) * 0.28))
        shape.chamferSegmentCount = 2
        return node(shape, x,y,z,tint,on: parent)
    }

    @discardableResult func orb(_ x: Float, _ y: Float, _ z: Float, _ r: Float, _ tint: Int, on parent: SCNNode? = nil) -> SCNNode {
        let shape = SCNSphere(radius: CGFloat(r))
        shape.segmentCount = 18
        return node(shape,x,y,z,tint,on:parent)
    }

    @discardableResult func cone(_ x: Float, _ y: Float, _ z: Float, _ base: Float, _ cap: Float, _ height: Float, _ tint: Int, sides: Int = 24, on parent: SCNNode? = nil) -> SCNNode {
        let shape = SCNCone(topRadius: CGFloat(cap), bottomRadius: CGFloat(base), height: CGFloat(height))
        shape.radialSegmentCount = sides
        return node(shape,x,y,z,tint,on:parent)
    }

    func tower(_ x: Float, _ z: Float, height: Float, tone: Int) {
        let h = height
        block(x,h/2+0.12,z,0.78,h,0.76,tone)
        block(x,h+0.12,z,0.84,0.095,0.83,ivory)
        cone(x,h+0.32,z,0.64,0.22,0.36,red,sides:4).eulerAngles.y = .pi/4
        block(x-0.18,h+0.43,z-0.08,0.13,0.36,0.13,ivory)
        for row in 0..<max(1,Int(h/0.43)) {
            for dx: Float in [-0.17,0.17] {
                let y = h - Float(row)*0.43 - 0.12
                block(x+dx,y,z+0.385,0.145,0.229,0.056,world.night ? gold : ink)
                block(x+dx,y-0.124,z+0.4,0.2,0.041,0.085,ivory)
                block(x+0.39,y,z+dx,0.04,0.2,0.13,world.night ? gold : ink)
            }
        }
    }

    func tree(_ x: Float, _ z: Float, blossom: Bool = false) {
        block(x,0.51,z,0.10,0.75,0.1,ink)
        if blossom {
            orb(x,1.05,z,0.43,0xffaaca)
            orb(x-0.29,0.91,z,0.28,0xffcada)
            orb(x+0.26,0.84,z+0.08,0.29,0xf78cb9)
        } else {
            orb(x,0.83,z,0.27,leaf).scale.y = 1.65
        }
    }

    func buildIsland() {
        let kind = world.landscape
        let ice = kind == .ice || kind == .mountain
        let coast = kind == .coast
        let seed = world.seed
        let colors = [ivory,rose,0x88caba,0xffbd63,0x91b6f1]
        cone(0,-0.36,0,3.09,3.25,0.32,ink,sides:80)
        cone(0,-0.19,0,3.257,3.257,0.06,gold,sides:80)
        cone(0,-0.077,0,3.25,3.2,0.15,ice ? 0x68b7db : 0x34c7cf,sides:80)
        cone(0,0.068,-0.39,2.81,2.62,0.19,coast ? 0xffdca1 : (ice ? 0xd8eff9 : 0x97cf9c),sides:72)
        for i in 0..<16 {
            let a = Float(i)*0.39
            block(sin(a)*2.95,0.012,cos(a)*2.95,0.17,0.019,0.042,0xe5ffff).eulerAngles.y = a
        }
        if ice || kind == .japan {
            for (i,x) in [Float(-1.45),0,1.45].enumerated() {
                let h: Float = i == 1 ? 3.42 : 2.18
                let y: Float = i == 1 ? -1.42 : -1.01
                cone(x,h/2,y,1.41,0.14,h,ice ? 0x779fcd : 0x81a8de,sides:12)
                cone(x,h*0.85,y,0.54,0.148,h*0.30,0xf2fbff,sides:12)
            }
        }
        switch kind {
        case .paris:
            for i: Float in [-1,1] {
                for j: Float in [-1,1] {
                    block(i*0.46,0.84,-0.8+j*0.46,0.22,1.60,0.22,ink).eulerAngles = SCNVector3(-j*0.29,0,i*0.29)
                }
                for k in 0...5 {
                    let orientation: Float = k % 2 == 0 ? 1 : -1
                    block(0,1.69+Float(k)*0.22,-0.8+i*0.14,0.051,0.49,0.046,gold).eulerAngles.z = orientation*0.99
                }
                block(i*0.14,2.34,-0.8,0.135,1.78,0.17,ink).eulerAngles.z = i*0.12
            }
            for (y,width) in [(Float(1.09),Float(1.43)),(1.56,0.94),(3.17,0.41)] {
                block(0,y,-0.8,width,0.114,width,ink)
                block(0,y+0.084,-0.8,width,0.043,width,gold)
            }
            cone(0,3.51,-0.8,0.079,0.016,0.53,ink)
            for x: Float in [-1.89,-1.03,1.04,1.91] {
                tower(x,0.34,height:abs(x)<1.5 ? 1.52:1.04,tone:x<0 ? ivory:rose)
            }
        case .japan:
            for j in 0..<3 {
                let y = Float(j)*0.57+0.48
                block(-0.9,y,0.14,0.97,0.52,0.98,red)
                cone(-0.9,y+0.35,0.14,1.05,0.45,0.29,ink,sides:4).eulerAngles.y = .pi/4
                for i: Float in [-1,0,1] { block(-0.9+i*0.29,y,0.645,0.14,0.22,0.061,ivory) }
            }
            cone(-0.9,2.34,0.14,0.093,0,0.69,gold)
            tree(1.21,-0.09,blossom:true); tree(-1.93,0.33,blossom:true)
            for x: Float in [0.58,1.59] { block(x,0.91,0.94,0.129,1.54,0.14,red) }
            block(1.08,1.64,0.94,1.66,0.15,0.22,ink)
            block(1.08,1.36,0.94,1.4,0.09,0.13,red)
            block(0,0.37,1.59,2.38,0.38,0.45,ivory)
            block(0,0.37,1.59,2.39,0.093,0.46,0x386aca)
            for i in -3...3 { block(Float(i)*0.29,0.45,1.821,0.17,0.103,0.04,ink) }
        case .ice, .mountain:
            block(-0.82,1.09,-0.27,0.53,2.11,0.28,sky).eulerAngles.x = -0.29
            orb(-0.82,0.16,0.13,0.41,0xf5ffff).scale.y = 0.3
            if kind == .ice {
                cone(1.37,0.79,0.02,0.97,0.35,1.45,ink)
                cone(1.37,1.44,0.02,0.413,0.34,0.15,red)
                for i in 0...3 { orb(1.37+Float(i)*0.095,1.79+Float(i)*0.26,0,0.14+Float(i)*0.044,0xf4f4ff) }
            } else { tower(1.31,0.45,height:0.91,tone:rose) }
            block(-0.24,0.65,1.16,1.69,0.76,0.75,ivory)
            block(-0.24,0.53,1.16,1.7,0.21,0.758,red)
            for x: Float in [-0.73,0.23] {
                block(x,0.81,1.54,0.42,0.25,0.04,ink)
                orb(x,0.29,1.49,0.17,ink)
            }
        case .coast:
            for (i,x) in [Float(-1.61),-0.73,0.16,1.05].enumerated() {
                tower(x,-0.75,height:1.1 + Float((seed+i*3)%7)*0.15,tone:colors[(seed+i)%5])
            }
            cone(2,1.21,-0.22,0.34,0.19,2.11,ivory)
            for i in 0...2 { cone(2,0.57+Float(i)*0.61,-0.22,0.337-Float(i)*0.043,0.322-Float(i)*0.043,0.21,red) }
            orb(2,2.31,-0.22,0.20,gold)
            cone(2,2.55,-0.22,0.39,0.01,0.34,red)
            for x: Float in [-1.75,-1.04,1.33] {
                let y: Float = x == -1.04 ? 1.18 : 0.51
                block(x,0.84,y,0.1,1.34,0.10,0xa06c44)
                for i in 0..<6 {
                    let a = Float(i)*1.047
                    let frond = orb(x+sin(a)*0.28,1.51,y+cos(a)*0.28,0.156,teal)
                    frond.scale = SCNVector3(0.76,0.59,2.29)
                    frond.eulerAngles = SCNVector3(0.39,a,0)
                }
            }
        default:
            if world.landscape == .city, !world.geography.plots.isEmpty {
                buildDistrict()
            } else {
                for i in 0..<9 {
                    let x = Float(i%5)*0.95 - (i < 5 ? 1.9 : 1.44)
                    let height = 0.96 + Float(((seed >> (i*2)) % 11))*0.108 + (i < 5 ? 0.48 : 0)
                    tower(x,i<5 ? -0.88:0.17,height:height,tone:colors[(seed+i)%colors.count])
                }
                let dome = colors[(seed+2)%5]
                cone(0,1.78,-1.65,0.64,0.57,2.73,ivory)
                orb(0,3.08,-1.65,0.63,dome)
                cone(0,3.71,-1.65,0.085,0.03,0.33,gold)
            }
        }
        for x: Float in [-2.26,2.22,-1.52,1.54] { tree(x,abs(x)>2 ? 0.32:1.22) }
        if !ice {
            orb(-0.41,0.14,2.66,0.38,red).scale = SCNVector3(1.32,0.32,0.45)
            block(-0.44,0.59,2.66,0.04,0.89,0.04,ink)
            let sail = SCNShape(path: Self.sailPath(), extrusionDepth: 0.03)
            node(sail,-0.4,0.31,2.66,ivory)
        }
        if !world.night { orb(1.76,3.0,-0.88,0.42,gold).name = "sky-disc" }
        for x: Float in [-1.91,1.45] {
            for j in -1...1 {
                orb(x+Float(j)*0.23,2.76,-0.50, j == 0 ? 0.27 : 0.17,0xf9fcff)
            }
        }
    }

    func buildDistrict() {
        // Keep the decorative skyline behind the mapped area, even for a single stop.
        let facades = [0xffc15c, 0x7bc2b1, 0xf18a71, ivory, 0x89b3ec]
        for i in 0..<5 {
            let x = Float(i - 2) * 0.81
            let z = -2.13 + abs(x) * 0.27
            let height = 0.97 + unit("roof-\(world.seed)-\(i)") * 0.83 + (i == 2 ? 0.44 : 0)
            tower(x,z,height:height,tone:facades[(world.seed + i) % facades.count])
            if i == 2 {
                let top = height + 0.51
                cone(x,top + 0.27,z,0.22,0.16,0.61,ivory,sides:8)
                orb(x,top + 0.62,z,0.23,teal).scale.y = 1.34
                orb(x,top + 0.98,z,0.067,gold)
            }
        }
        let plots = Dictionary(uniqueKeysWithValues: world.geography.plots.map { ($0.id, $0) })
        let stops = world.geography.route.compactMap { plots[$0] }
        for (from, to) in zip(stops, stops.dropFirst()) { lane(from, to) }
        for plot in world.geography.plots { dwelling(plot) }
    }

    func lane(_ from: WorldGeography.Plot, _ to: WorldGeography.Plot) {
        let dx = to.x - from.x
        let dz = to.z - from.z
        let length = hypot(dx, dz)
        guard length > 0.08 else { return }
        let road = block((from.x + to.x) / 2, 0.174, (from.z + to.z) / 2, length, 0.022, 0.154, ivory)
        road.eulerAngles.y = atan2(-dz, dx)
        let count = max(1, Int(length / 0.22))
        for i in 0..<count {
            let t = (Float(i) + 0.5) / Float(count)
            orb(from.x + t * dx, 0.184, from.z + t * dz, 0.042, world.night ? gold : red).scale.y = 0.5
        }
    }

    func dwelling(_ plot: WorldGeography.Plot) {
        let vary = 0.86 + 0.28 * unit(plot.id)
        let shell = SCNNode()
        shell.name = "place:" + plot.id
        shell.position = SCNVector3(plot.x, 0, plot.z)
        shell.eulerAngles.y = (unit(plot.id + "*") - 0.5) * 0.42
        root.addChildNode(shell)
        let pane = world.night ? gold : ink
        if plot.kind != .garden {
            cone(0,0.187,0,0.37,0.36,0.06,ivory,on:shell)
        }
        switch plot.kind {
        case .stay:
            let h = 1.15 * vary
            block(0, 0.14 + h / 2, 0, 0.66, h, 0.5, ivory, on: shell)
            block(0, 0.14 + h + 0.05, 0, 0.74, 0.09, 0.56, red, on: shell)
            block(0.22, 0.14 + h + 0.14, -0.08, 0.07, 0.12, 0.07, ink, on: shell)
            for f: Float in [0.41,0.64,0.87] {
                for x: Float in [-0.19,0,0.19] {
                    block(x,0.14+h*f,0.256,0.092,0.145,0.025,pane,on:shell)
                }
                block(0.33,0.14+h*f,0,0.026,0.145,0.13,pane,on:shell)
            }
            block(0,0.31,0.26,0.12,0.21,0.025,teal,on:shell)
        case .table:
            let h = 0.66 * vary
            block(0,0.14+h/2,0,0.54,h,0.4,rose,on:shell)
            block(0,0.16+h,0,0.58,0.065,0.44,ink,on:shell)
            for i in -3...3 {
                block(Float(i)*0.08,0.12+h*0.68,0.26,0.082,0.065,0.19,i.isMultiple(of:2) ? ivory : red,on:shell).eulerAngles.x = 0.27
            }
            block(0,0.32,0.2,0.34,0.17,0.025,pane,on:shell)
        case .lookout:
            let h = 1.42 * vary
            cone(0,0.14+h/2,0,0.155,0.08,h,ivory,sides:10,on:shell)
            cone(0,h+0.12,0,0.12,0.29,0.21,teal,on:shell)
            cone(0,h+0.28,0,0.265,0.265,0.13,pane,on:shell)
            cone(0,h+0.4,0,0.31,0.06,0.14,red,on:shell)
            orb(0,h+0.5,0,0.069,gold,on:shell)
        case .shop:
            let h = 0.44 * vary
            block(0, 0.14 + h / 2, 0, 0.5, h, 0.34, 0xffbd63, on: shell)
            block(0, 0.14 + h + 0.04, 0, 0.52, 0.07, 0.36, ink, on: shell)
            block(0, 0.14 + h * 0.45, 0.18, 0.22, 0.14, 0.02, pane, on: shell)
        case .mark:
            let h = 0.99 * vary
            block(0, 0.14 + h / 2, 0, 0.46, h, 0.4, ivory, on: shell)
            cone(0, 0.14 + h + 0.16, 0, 0.32, 0.02, 0.3, red, sides: 4, on: shell).eulerAngles.y = .pi / 4
            block(0, 0.14 + h * 0.4, 0.21, 0.1, 0.16, 0.02, pane, on: shell)
            orb(0,0.14+h*0.74,0.203,0.089,teal,on:shell).scale.z = 0.14
            for x: Float in [-0.23,0.23] { block(x,0.14+h*0.6,0,0.025,0.18,0.105,pane,on:shell) }
        case .garden:
            cone(0,0.19,0,0.38,0.37,0.065,leaf,on:shell)
            for x: Float in [-0.16,0.15] {
                block(x,0.39,0,0.045,0.4,0.045,ink,on:shell)
                orb(x,x < 0 ? 0.64 : 0.49,0,0.178,x < 0 ? teal : 0xf7a4aa,on:shell).scale.y = 1.54
            }
        case .house:
            let h = 0.56 * vary
            let walls = [ivory, rose, 0x88caba, 0xffbd63, 0x91b6f1]
            let wall = walls[min(walls.count - 1, Int(unit(plot.id + "#") * Float(walls.count)))]
            block(0, 0.14 + h / 2, 0, 0.36, h, 0.32, wall, on: shell)
            cone(0, 0.14 + h + 0.14, 0, 0.26, 0.015, 0.26, red, sides: 4, on: shell).eulerAngles.y = .pi / 4
            block(0, 0.14 + h * 0.62, 0.17, 0.1, 0.12, 0.02, pane, on: shell)
        }
    }

    func unit(_ text: String) -> Float {
        let hash = text.utf8.reduce(UInt32(2166136261)) { ($0 ^ UInt32($1)) &* 16777619 }
        return Float(hash % 997) / 997
    }

    static func sailPath() -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to:.zero)
        path.addLine(to:CGPoint(x:0.44,y:0))
        path.addLine(to:CGPoint(x:0,y:0.68))
        path.close()
        return path
    }

    func decorate() {
        if world.night {
            orb(-1.82,3.36,-0.75,0.32,0xfff4d0).name = "sky-disc"
            for i in 0..<11 {
                let a = Float(i)*2.4
                orb(2.42*sin(a),3.18+0.36*cos(Float(i)*2),1.32*cos(a),0.032,gold)
            }
            if world.landscape.model != nil {
                root.enumerateChildNodes { node, _ in
                    for mat in node.geometry?.materials ?? [] where ["Slate","Midnight"].contains(mat.name ?? "") {
                        mat.emission.contents = self.color(0xaf6428)
                    }
                }
            }
        }
        let foreground = world.spots.prefix(7).sorted { $0.bearing < $1.bearing }
        for (i,spot) in foreground.enumerated() {
            let t = Float(i) / Float(max(1,foreground.count-1))
            let a = foreground.count == 1 ? 0.88 : -1.23 + 2.71*t
            let token = SCNNode()
            token.position = SCNVector3(2.61*sin(a),0.08,2.61*cos(a))
            token.name = "place:" + spot.id
            root.addChildNode(token)
            let tint = spot.visited ? gold : (spot.votes > 1 ? red : 0x7758d7)
            let h: Float = spot.visited ? 0.87 : 0.58
            block(0,h/2,0,0.048,h,0.048,ink,on:token)
            orb(0,h,0,0.185,tint,on:token)
            orb(0,h,0.124,0.076,ivory,on:token)
            if spot.visited {
                block(0,0.13,0,0.43,0.29,0.35,ivory,on:token)
                block(0,0.33,0,0.49,0.13,0.39,red,on:token)
            }
        }
        if world.flight {
            let plane = SCNNode()
            plane.name = "arrival"
            root.addChildNode(plane)
            plane.position = SCNVector3(-1.42,3.54,0.50)
            plane.eulerAngles = SCNVector3(0,0.18,0.12)
            orb(0,0,0,0.13,ivory,on:plane).scale = SCNVector3(4.5,1,1)
            block(0,0,0,0.21,0.051,1.23,sky,on:plane)
            block(-0.41,0.115,0,0.17,0.22,0.068,red,on:plane)
            block(-0.41,0.013,0,0.14,0.046,0.5,red,on:plane)
        }
    }

    static func scene(_ world: TripWorld) -> SCNScene {
        let builder = WorldBuilder(world)
        let camera = SCNNode()
        camera.name = "orbit"
        let lens = SCNCamera()
        lens.projectionDirection = .horizontal
        lens.fieldOfView = 24
        camera.camera = lens
        camera.position = SCNVector3(0,1.46,0)
        camera.pivot = SCNMatrix4MakeTranslation(0,0,-18.95)
        builder.root.addChildNode(camera)
        for (type,intensity,x,y) in [(SCNLight.LightType.ambient,world.night ? 166:305,0.0,0.0),
                                    (.directional,world.night ? 335:710,-0.85,-0.6),
                                    (.directional,world.twilight ? 560:350,-0.35,2.3)] {
            let light = SCNLight()
            light.type = type
            light.intensity = CGFloat(intensity)
            if world.night { light.color = builder.color(0xacc5ff) }
            else if world.twilight { light.color = builder.color(0xffd1ab) }
            if type == .directional && y < 0 {
                light.castsShadow = true
                light.shadowColor = UIColor(red:0.05, green:0.045, blue:0.17, alpha:0.32)
                light.shadowRadius = 3
                light.shadowMapSize = CGSize(width:1024,height:1024)
            }
            let source = SCNNode()
            source.light = light
            source.eulerAngles = SCNVector3(Float(x),Float(y),0)
            camera.addChildNode(source)
        }
        return builder.scene
    }
}

enum AlbumWorldArtwork {
    static func scene(for world: TripWorld) async -> SCNScene {
        await Task.detached(priority: .userInitiated) { WorldBuilder.scene(world) }.value
    }

    @MainActor static func frames(for store: AlbumStore) async -> [UIImage] {
        await images(TripWorld(data:store.data, keepsake:true), count:48)
    }

    @MainActor static func images(_ world: TripWorld, count: Int) async -> [UIImage] {
        guard let device = MTLCreateSystemDefaultDevice() else { return [] }
        let scene = await scene(for: world)
        guard let camera = scene.rootNode.childNode(withName:"orbit", recursively:false) else { return [] }
        let renderer = SCNRenderer(device:device, options:nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        var frames: [UIImage] = []
        for i in 0..<count {
            guard !Task.isCancelled else { return [] }
            camera.eulerAngles = SCNVector3(-0.47, 0.34 + Float(i)*2*Float.pi/Float(count),0)
            let side = count > 1 ? 608 : 540
            let frame = renderer.snapshot(atTime:0, with:CGSize(width:side,height:side), antialiasingMode:.multisampling2X)
            frames.append(frame)
            await Task.yield()
        }
        return frames
    }
}
