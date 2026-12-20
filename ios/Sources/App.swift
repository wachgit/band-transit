import SwiftUI

@main
struct BandTransitApp: App {
    @StateObject private var store = Store()
    var body: some Scene { WindowGroup { HomeView(store: store) } }
}

struct Search: Hashable {
    var trip: Trip
    var at: Date
}

struct HomeView: View {
    @ObservedObject var store: Store
    @State private var from: Station?
    @State private var to: Station?
    @State private var later = false
    @State private var when = Date()
    @State private var picking: Side?
    @State private var results: Search?
    @State private var locating = false
    @State private var message: String?
    @State private var locator = Locator()

    enum Side: String, Identifiable {
        case from = "出発駅", to = "到着駅"
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let r = store.current {
                    Section("選んだ電車") {
                        RouteDetail(route: r)
                        Button("やめる（通知も消す）", role: .destructive) { store.cancel() }
                    }
                }
                Section {
                    row(.from, from)
                    row(.to, to)
                    HStack {
                        Button { (from, to) = (to, from) } label: { Label("入れ替え", systemImage: "arrow.up.arrow.down") }
                        Spacer()
                        Button { Task { await locate() } } label: { Label(locating ? "確認中" : "最寄り駅", systemImage: "location") }
                            .disabled(locating)
                    }
                    .buttonStyle(.borderless).font(.subheadline)
                }
                Section {
                    Toggle("時刻を指定", isOn: $later)
                    if later { DatePicker("出発", selection: $when, in: Date()...) }
                    Button("電車を探す") { if let t = trip { results = .init(trip: t, at: later ? when : .now) } }
                        .frame(maxWidth: .infinity).bold().disabled(trip == nil)
                }
                if !store.favorites.isEmpty {
                    Section("お気に入り（今から出る電車）") {
                        ForEach(store.favorites, id: \.self) { t in
                            Button("\(t.from.name) → \(t.to.name)") { results = .init(trip: t, at: .now) }
                        }
                        .onDelete { store.favorites.remove(atOffsets: $0) }
                    }
                }
                Section {
                    Button("試しの通知を10秒後に出す") {
                        Task { message = await store.testNotice() ? "今すぐiPhoneの画面をロックしてください。" : "設定アプリで「乗換メモ」の通知をオンにしてください。" }
                    }
                    Link("時刻データの出典：Transitous", destination: URL(string: "https://transitous.org/sources/")!).font(.footnote)
                }
            }
            .navigationTitle("乗換メモ")
            .navigationDestination(item: $results) { ResultsView(store: store, search: $0) }
            .sheet(item: $picking) { s in
                StationPicker(title: s.rawValue) { if s == .from { from = $0 } else { to = $0 } }
            }
            .alert(message ?? "", isPresented: .init(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
            .task { demo() }
        }
    }

    private var trip: Trip? {
        guard let from, let to, from.id != to.id else { return nil }
        return Trip(from: from, to: to)
    }

    private func row(_ s: Side, _ v: Station?) -> some View {
        Button { picking = s } label: {
            HStack {
                Text(s.rawValue).foregroundStyle(.secondary)
                Spacer()
                Text(v?.name ?? "選ぶ").bold(v != nil)
            }
        }
        .foregroundStyle(.primary)
    }

    private func locate() async {
        locating = true
        defer { locating = false }
        do {
            let l = try await locator.once()
            if let s = try await Transitous.nearest(lat: l.coordinate.latitude, lon: l.coordinate.longitude).first {
                from = s
            } else {
                message = "近くの駅が見つかりませんでした。"
            }
        } catch {
            message = "最寄り駅を調べられませんでした。位置情報の許可と通信を確かめてください。"
        }
    }

    /// シミュレータでの画面確認用。
    private func demo() {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        guard a.contains("-demo"), from == nil else { return }
        from = Station(id: "jp-tokyo-rail_Shibuya", name: "渋谷", area: "東京都")
        to = Station(id: "jp-tokyo-rail_Yokohama", name: "横浜", area: "神奈川県")
        if a.contains("-search") { results = .init(trip: trip!, at: .now) }
        #endif
    }
}

struct RouteDetail: View {
    var route: Route
    var body: some View {
        ForEach(route.legs, id: \.self) { l in
            VStack(alignment: .leading, spacing: 4) {
                Text("\(l.dep.hhmm) \(l.from)").bold()
                Text("\(l.line) \(l.headsign)").font(.subheadline).foregroundStyle(.secondary)
                Text("\(l.arr.hhmm) \(l.to)").bold()
            }
        }
    }
}

struct StationPicker: View {
    var title: String
    var done: (Station) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var found: [Station] = []
    @State private var state = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(found) { s in
                    Button { done(s); dismiss() } label: {
                        VStack(alignment: .leading) {
                            Text(s.name)
                            Text(s.area).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
                if !state.isEmpty { Text(state).foregroundStyle(.secondary) }
            }
            .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "駅名")
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("閉じる") { dismiss() } }
            .task(id: text) { await search() }
        }
    }

    private func search() async {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { found = []; state = ""; return }
        // 打ち終わるのを待ち、無料サービスへの問い合わせを減らす
        try? await Task.sleep(for: .milliseconds(500))
        if Task.isCancelled { return }
        do {
            let r = try await Transitous.search(q)
            if Task.isCancelled { return }
            found = r
            state = r.isEmpty ? "駅が見つかりません。" : ""
        } catch {
            if !Task.isCancelled { found = []; state = "通信できませんでした。" }
        }
    }
}

struct ResultsView: View {
    @ObservedObject var store: Store
    var search: Search
    @Environment(\.dismiss) private var dismiss
    @State private var routes: [Route]?
    @State private var failed = false
    @State private var denied = false

    var body: some View {
        List {
            if failed {
                Text("通信できませんでした。")
                Button("もう一度") { Task { await load() } }
            } else if let routes {
                if routes.isEmpty { Text("電車が見つかりませんでした。") }
                ForEach(routes) { r in
                    Section {
                        RouteDetail(route: r)
                        Button("この電車にする") {
                            Task { if await store.choose(r) { dismiss() } else { denied = true } }
                        }
                    } header: {
                        Text("\(r.dep.hhmm) → \(r.arr.hhmm)　\(r.minutes)分　" + (r.transfers == 0 ? "乗換なし" : "乗換\(r.transfers)回"))
                    }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("\(search.trip.from.name) → \(search.trip.to.name)").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            let on = store.favorites.contains(search.trip)
            Button {
                if on { store.favorites.removeAll { $0 == search.trip } } else { store.favorites.append(search.trip) }
            } label: { Image(systemName: on ? "star.fill" : "star") }
                .accessibilityLabel(on ? "お気に入りから外す" : "お気に入りに入れる")
        }
        .alert("通知が許可されていません。設定アプリで「乗換メモ」の通知をオンにしてください。", isPresented: $denied) { Button("OK") { dismiss() } }
        .task { if routes == nil { await load() } }
    }

    private func load() async {
        failed = false
        do {
            routes = try await Transitous.plan(search.trip, at: search.at).filter { $0.dep > search.at.addingTimeInterval(-60) }
        } catch {
            failed = true
        }
    }
}
