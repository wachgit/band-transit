import Foundation

struct Station: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var area: String
}

/// 乗り続ける1区間。直通で列車名だけ変わる場合もまとめて1つにする。
struct Leg: Codable, Hashable {
    var line: String
    var headsign: String
    var from: String
    var to: String
    var dep: Date
    var arr: Date
}

struct Route: Codable, Hashable, Identifiable {
    var legs: [Leg]
    var id: Self { self }
    var dep: Date { legs.first!.dep }
    var arr: Date { legs.last!.arr }
    var transfers: Int { legs.count - 1 }
    var minutes: Int { Int(arr.timeIntervalSince(dep) / 60) }
}

struct Trip: Codable, Hashable {
    var from: Station
    var to: Station
}

struct Notice: Equatable {
    var at: Date
    var title: String
    var body: String
}

extension Date {
    /// 端末の設定によらず日本時間で出す。
    var hhmm: String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let p = c.dateComponents([.hour, .minute], from: self)
        return String(format: "%d:%02d", p.hour!, p.minute!)
    }
}

extension Route {
    /// バンドは小さいので、題だけ読めば動ける文にする。過ぎた時刻の分は作らない。
    func notices(now: Date) -> [Notice] {
        var out: [Notice] = []
        out.append(.init(at: dep.addingTimeInterval(-5 * 60), title: "\(dep.hhmm)発 \(legs[0].from)", body: "\(legs[0].line) \(legs[0].headsign)"))
        for (i, l) in legs.enumerated() {
            let at = max(l.arr.addingTimeInterval(-2 * 60), l.dep.addingTimeInterval(30))
            if i + 1 < legs.count {
                let n = legs[i + 1]
                out.append(.init(at: at, title: "次の\(l.to)で乗換", body: "\(n.dep.hhmm)発 \(n.line) \(n.headsign)"))
            } else {
                out.append(.init(at: at, title: "次の\(l.to)で降りる", body: "\(l.arr.hhmm)着"))
            }
        }
        return out.filter { $0.at > now }
    }
}
