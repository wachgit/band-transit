# 乗換メモ

Xiaomi Smart Band 10（国際版 `miwear.watch.o66gl`）で、次に乗る電車・乗り換え・降りる駅を表示するアプリ。

## 構成

- `band/` バンドのアプリ（Vela JS）。時刻の計算は `src/common/route.js`、画面は `src/pages/index/index.ux`
- `ios/` iPhoneアプリ（SwiftUI）。駅を検索 → 電車を選ぶ → 発車・乗換・降車の前に通知。`cd ios && xcodegen` でプロジェクトを作る
- `tools/` USBでつないだAndroidの画面を読む・押す補助（`tap.py ラベル …`）
- `secret/`（git管理外）認証キーとバンドのアドレス
- `band/sign/`（git管理外）署名鍵。なくすと同じアプリとして更新できない

## 作る

    cd band && npm install && npm test && npx aiot release

`dist/*.release.*.rpk` ができる。

## バンドに入れる

1. iPhoneのBluetoothを設定アプリからオフにする。Mi Fitnessのバンド登録は解除しない（認証キーが無効になる）
2. バンドで「新しいスマホに接続」を開く。これをしないと呼び出しに応答しない（PAGE_TIMEOUT）
3. AndroidのGadgetbridge（F-Droid版）でつなぐ。機種 Xiaomi Smart Band 10、認証キーは `0x`＋32桁
4. アプリの管理 → インストール → rpk を選ぶ

Gadgetbridgeの「Do not archive activity data」はオンのままにする。オフだと健康記録が同期済みになり、Mi Fitnessに届かなくなる恐れがある。

## わかっていること（2026-12-20）

- インストールと日本語表示は実機で確認済み
- アプリから通信（fetch）と位置情報は使えない。閉じると止まるので、閉じている間の通知はiPhone側で出す
- iPhoneアプリはシミュレータで検索まで確認済み。バンドへ経路を送る部分はまだない
- 未確認: 実機のiPhoneでの動作と通知、バンドの振動、iPhoneにつなぎ直した後もアプリが開けるか、iPhoneから経路を送れるか

## 経路データ

[Transitous](https://transitous.org/) のAPIを使う（非営利・コード公開が条件）。データの出典は <https://transitous.org/sources/>。

2026-12-21に東京駅の平日1日分をJR東日本の公式時刻表と照合し、中央線快速・山手線・京浜東北線・東海道線の発車時刻がすべて一致した。東海道線の一部は常磐線（JJ）からの直通として入っている。番線は入っていない。

例やテストには、東京・横浜など個人の生活に関係しない駅だけを使う。
