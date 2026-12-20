import Foundation

/// https://transitous.org/api/ 非営利・コード公開が条件。連絡先としてリポジトリのURLを名乗る。
enum Transitous {
    static let userAgent = "band-transit/0.1 (+https://github.com/wachgit/band-transit)"

    struct Place: Decodable { var name: String; var departure: String?; var arrival: String? }
    struct RawLeg: Decodable {
        var mode: String
        var from: Place
        var to: Place
        var headsign: String?
        var agencyName: String?
        var routeShortName: String?
        var routeLongName: String?
        var displayName: String?
        var interlineWithPreviousLeg: Bool?
    }
    struct Itinerary: Decodable { var legs: [RawLeg] }
    struct Plan: Decodable { var itineraries: [Itinerary] }
    struct Match: Decodable {
        struct Area: Decodable { var name: String; var adminLevel: Double }
        var name: String
        var id: String
        var country: String?
        var areas: [Area]?
        var modes: [String]?
    }

    static let lineNames: [String: String] = [
        "JY": "山手線", "JK": "京浜東北線", "JC": "中央線快速", "JB": "中央・総武線", "JT": "東海道線",
        "JO": "横須賀・総武快速線", "JS": "湘南新宿ライン", "JA": "埼京線", "JU": "宇都宮・高崎線", "JJ": "常磐線",
        "JL": "常磐線各停", "JH": "横浜線", "JN": "南武線", "JM": "武蔵野線", "JE": "京葉線", "JI": "鶴見線",
        "TY": "東横線", "DT": "田園都市線", "OM": "大井町線", "MG": "目黒線", "IK": "池上線", "TM": "多摩川線",
        "SH": "新横浜線", "SG": "世田谷線", "IN": "井の頭線"
    ]
    static let metro: [String: String] = [
        "G": "銀座線", "M": "丸ノ内線", "H": "日比谷線", "T": "東西線", "C": "千代田線", "Y": "有楽町線",
        "Z": "半蔵門線", "N": "南北線", "F": "副都心線"
    ]

    static func lineName(_ l: RawLeg) -> String {
        let code = l.routeShortName ?? l.displayName ?? l.routeLongName ?? ""
        if l.agencyName == "東京メトロ", let n = metro[code] { return n }
        if let n = lineNames[code] { return n }
        // 列車番号だけの系統は読んでも分からないので会社名にする
        if code.isEmpty || code.allSatisfy(\.isNumber) { return l.agencyName ?? "電車" }
        return code
    }

    static func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        return ISO8601DateFormatter().date(from: s)
    }

    static func routes(from data: Data) throws -> [Route] {
        let plan = try JSONDecoder().decode(Plan.self, from: data)
        var named: [Route] = [], unnamed: [Route] = []
        for it in plan.itineraries {
            var legs: [Leg] = []
            var vague = false
            for l in it.legs where l.mode != "WALK" {
                guard let d = date(l.from.departure), let a = date(l.to.arrival) else { legs = []; break }
                if l.interlineWithPreviousLeg == true, !legs.isEmpty {
                    legs[legs.count - 1].to = l.to.name
                    legs[legs.count - 1].arr = a
                    continue
                }
                let code = l.routeShortName ?? l.displayName ?? ""
                if l.agencyName == "JR", code.allSatisfy(\.isNumber) { vague = true }
                legs.append(Leg(line: lineName(l), headsign: (l.headsign ?? "").replacingOccurrences(of: "【普通】", with: ""),
                                from: l.from.name, to: l.to.name, dep: d, arr: a))
            }
            guard !legs.isEmpty else { continue }
            let r = Route(legs: legs)
            if named.contains(r) || unnamed.contains(r) { continue }
            if vague { unnamed.append(r) } else { named.append(r) }
        }
        // 首都圏では同じ電車が2つのデータ元に重複して入っている。路線名が分かる方を優先する。
        return (named.isEmpty ? unnamed : named).sorted { ($0.arr, $1.dep) < ($1.arr, $0.dep) }
    }

    static func stations(from data: Data) throws -> [Station] {
        var seen = Set<String>()
        return try JSONDecoder().decode([Match].self, from: data).compactMap { m in
            let rail = (m.modes ?? []).contains { $0.contains("RAIL") || $0 == "SUBWAY" || $0 == "TRAM" || $0 == "LONG_DISTANCE" }
            guard m.country == "JP", rail else { return nil }
            let area = (m.areas ?? []).filter { (4...7).contains($0.adminLevel) }
                .sorted { $0.adminLevel < $1.adminLevel }.map(\.name)
            // 「神田(東京都)」「東京 Tōkyō」のような付け足しを外す
            let base = m.name.replacingOccurrences(of: #"\(.*$| \p{Latin}.*$"#, with: "", options: .regularExpression)
            guard seen.insert(base + (area.first ?? "")).inserted else { return nil }
            return Station(id: m.id, name: base, area: area.joined(separator: " "))
        }
    }

    static func get(_ path: String, _ q: [String: String]) async throws -> Data {
        var c = URLComponents(string: "https://api.transitous.org/api/\(path)")!
        c.queryItems = q.map { URLQueryItem(name: $0.key, value: $0.value) }
        var r = URLRequest(url: c.url!, timeoutInterval: 20)
        r.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (d, res) = try await URLSession.shared.data(for: r)
        guard (res as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return d
    }

    static func search(_ text: String) async throws -> [Station] {
        try stations(from: await get("v1/geocode", ["text": text, "language": "ja", "type": "STOP"]))
    }

    static func nearest(lat: Double, lon: Double) async throws -> [Station] {
        try stations(from: await get("v1/reverse-geocode", ["place": "\(lat),\(lon)", "language": "ja", "type": "STOP"]))
    }

    static func plan(_ t: Trip, at: Date) async throws -> [Route] {
        try routes(from: await get("v5/plan", ["fromPlace": t.from.id, "toPlace": t.to.id, "language": "ja",
                                               "time": ISO8601DateFormatter().string(from: at), "numItineraries": "6"]))
    }
}
