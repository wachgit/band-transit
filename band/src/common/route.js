// 経路の計算だけを置く。画面やバンドの機能には触れない（Macでテストするため）。
// 時刻はすべてミリ秒。legs は乗る順。
const MIN = 60000

export function hhmm(ms) {
  const d = new Date(ms)
  const m = d.getMinutes()
  return d.getHours() + ':' + (m < 10 ? '0' + m : m)
}

// 端数は切り捨て。発車まで59秒なら「まもなく」になり、余裕を多く見せない。
function remain(ms) {
  const m = Math.floor(ms / MIN)
  return m < 1 ? 'まもなく' : 'あと' + m + '分'
}

// 今なにをすべきかを1つ返す。step が変わったら次の行動に移った合図。
export function current(legs, now) {
  for (let i = 0; i < legs.length; i++) {
    const g = legs[i]
    if (now < g.dep) {
      return {
        step: i * 2,
        title: i === 0 ? '乗る' : '乗り換え',
        remain: remain(g.dep - now),
        time: hhmm(g.dep) + '発',
        place: g.from,
        detail: g.line,
        platform: g.platform,
        color: '#4cc2ff'
      }
    }
    if (now < g.arr) {
      return {
        step: i * 2 + 1,
        title: '降りる',
        remain: remain(g.arr - now),
        time: hhmm(g.arr) + '着',
        place: g.to,
        detail: i + 1 < legs.length ? '次は ' + legs[i + 1].line : '目的地',
        platform: '',
        color: '#ffb84c'
      }
    }
  }
  const last = legs[legs.length - 1]
  return {
    step: legs.length * 2,
    title: '到着',
    remain: '到着',
    time: hhmm(last.arr) + '着',
    place: last.to,
    detail: '',
    platform: '',
    color: '#5fd38a'
  }
}

export function rows(legs) {
  const out = []
  legs.forEach((g, i) => {
    out.push({ time: hhmm(g.dep), text: g.from, sub: g.line + ' ' + g.platform })
    out.push({ time: hhmm(g.arr), text: g.to, sub: i + 1 < legs.length ? '乗り換え' : '到着' })
  })
  return out
}

// 動作確認用の架空の経路。開いた時刻から数分で全部の表示を一巡する。
export function sample(now) {
  const t = Math.ceil(now / MIN) * MIN
  return [
    { line: '中央線', platform: '3番線', from: 'A駅', to: 'B駅', dep: t + 2 * MIN, arr: t + 4 * MIN },
    { line: '山手線', platform: '1番線', from: 'B駅', to: 'C駅', dep: t + 6 * MIN, arr: t + 8 * MIN }
  ]
}
