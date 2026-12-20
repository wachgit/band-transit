import test from 'node:test'
import assert from 'node:assert'
import fs from 'node:fs'
const src = fs.readFileSync(new URL('../src/common/route.js', import.meta.url), 'utf8')
const { current, rows, sample } = await import('data:text/javascript,' + encodeURIComponent(src))
const t0 = new Date(2026, 11, 20, 23, 55, 0).getTime(), M = 60000
const legs = sample(t0)
test('行動が順番に進む', () => {
  const s = [0, 2, 4, 6, 8].map(m => current(legs, t0 + m * M))
  assert.deepEqual(s.map(x => x.step), [0, 1, 2, 3, 4])
  assert.deepEqual(s.map(x => x.title), ['乗る', '降りる', '乗り換え', '降りる', '到着'])
})
test('残り時間は切り捨て', () => {
  assert.equal(current(legs, t0).remain, 'あと2分')
  assert.equal(current(legs, t0 + 1000).remain, 'あと1分')
  assert.equal(current(legs, t0 + 61000).remain, 'まもなく')
})
test('日付をまたいでも続く', () => {
  assert.deepEqual(rows(legs).map(r => r.time), ['23:57', '23:59', '0:01', '0:03'])
})
