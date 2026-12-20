import Foundation
import UserNotifications
import CoreLocation

@MainActor
final class Store: ObservableObject {
    @Published var favorites: [Trip] { didSet { save(favorites, "favorites") } }
    @Published var current: Route? { didSet { save(current, "current") } }

    init() {
        favorites = Self.load("favorites") ?? []
        current = Self.load("current")
    }

    private func save<T: Encodable>(_ v: T, _ k: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(v), forKey: k)
    }
    private static func load<T: Decodable>(_ k: String) -> T? {
        UserDefaults.standard.data(forKey: k).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    /// 選んだ電車の通知を入れ直す。通知が許可されていなければ false。
    func choose(_ r: Route) async -> Bool {
        current = r
        let c = UNUserNotificationCenter.current()
        c.removeAllPendingNotificationRequests()
        guard (try? await c.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        for (i, n) in r.notices(now: .now).enumerated() {
            let b = UNMutableNotificationContent()
            b.title = n.title
            b.body = n.body
            b.sound = .default
            let t = UNTimeIntervalNotificationTrigger(timeInterval: max(1, n.at.timeIntervalSinceNow), repeats: false)
            try? await c.add(UNNotificationRequest(identifier: "leg-\(i)", content: b, trigger: t))
        }
        return true
    }

    /// バンドに届くかを確かめる。画面をロックする時間をとって10秒後に出す。
    func testNotice() async -> Bool {
        let c = UNUserNotificationCenter.current()
        guard (try? await c.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let b = UNMutableNotificationContent()
        b.title = "次の品川で乗換"
        b.body = "18:22発 東海道線 熱海（試しの通知）"
        b.sound = .default
        try? await c.add(UNNotificationRequest(identifier: "test", content: b, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)))
        return true
    }

    func cancel() {
        current = nil
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}

@MainActor
final class Locator: NSObject, CLLocationManagerDelegate {
    private let m = CLLocationManager()
    private var wait: CheckedContinuation<CLLocation, Error>?

    func once() async throws -> CLLocation {
        if wait != nil { throw CancellationError() }
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyHundredMeters
        return try await withCheckedThrowingContinuation { c in
            wait = c
            proceed(ask: true)
        }
    }

    private func proceed(ask: Bool) {
        guard wait != nil else { return }
        switch m.authorizationStatus {
        case .notDetermined: if ask { m.requestWhenInUseAuthorization() }
        case .denied, .restricted: finish(.failure(CLError(.denied)))
        default: m.requestLocation()
        }
    }

    private func finish(_ r: Result<CLLocation, Error>) {
        wait?.resume(with: r)
        wait = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ x: CLLocationManager) {
        Task { @MainActor in proceed(ask: false) }
    }
    nonisolated func locationManager(_ x: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        Task { @MainActor in if let v = l.last { finish(.success(v)) } }
    }
    nonisolated func locationManager(_ x: CLLocationManager, didFailWithError e: Error) {
        Task { @MainActor in finish(.failure(e)) }
    }
}
