import XCTest
@testable import BandTransit

final class Tests: XCTestCase {
    func file(_ n: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: n, withExtension: "json")))
    }

    func testPlan() throws {
        let r = try Transitous.routes(from: file("plan"))
        XCTAssertFalse(r.isEmpty)
        for x in r {
            print("ROUTE", x.legs.map { "\($0.dep.hhmm)\($0.from)[\($0.line) \($0.headsign)]\($0.arr.hhmm)\($0.to)" })
            XCTAssertEqual(x.legs.first?.from, "渋谷")
            XCTAssertEqual(x.legs.last?.to, "横浜")
            for l in x.legs {
                XCTAssertLessThan(l.dep, l.arr)
                XCTAssertFalse(l.line.allSatisfy(\.isNumber))
            }
            for (a, b) in zip(x.legs, x.legs.dropFirst()) { XCTAssertLessThanOrEqual(a.arr, b.dep) }
        }
    }

    func testStations() throws {
        let s = try Transitous.stations(from: file("geocode"))
        XCTAssertEqual(s.first?.name, "横浜")
        XCTAssertEqual(s.filter { $0.name == "横浜" }.count, 1)
    }

    func testStationName() throws {
        let j = #"[{"name":"東京 Tōkyō","id":"a","country":"JP","modes":["SUBWAY"]},{"name":"神田(東京都)","id":"b","country":"JP","modes":["REGIONAL_RAIL"]},{"name":"東京駅前","id":"c","country":"JP","modes":["BUS"]}]"#
        XCTAssertEqual(try Transitous.stations(from: Data(j.utf8)).map(\.name), ["東京", "神田"])
    }

    func testNotices() {
        let t = Date(timeIntervalSince1970: 1_800_000_000), m = 60.0
        let r = Route(legs: [
            Leg(line: "A線", headsign: "甲", from: "東京", to: "品川", dep: t + 10 * m, arr: t + 20 * m),
            Leg(line: "B線", headsign: "乙", from: "品川", to: "横浜", dep: t + 25 * m, arr: t + 26 * m)
        ])
        XCTAssertEqual(r.notices(now: t).map { $0.at.timeIntervalSince(t) / m }, [5, 18, 25.5])
        XCTAssertEqual(r.notices(now: t).map(\.title).last, "次の横浜で降りる")
        XCTAssertEqual(r.notices(now: t + 6 * m).count, 2)
    }
}
