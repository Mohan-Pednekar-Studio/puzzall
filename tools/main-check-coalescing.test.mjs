import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'

const format = (pattern, ...args) => pattern.replace(/\{(\d+)\}/g, (_, i) => String(args[Number(i)]))
// Evaluate the simple boolean/string/format subset actually used in the
// workflow group expressions. Unknown variables or invalid syntax fail.
function evaluate(template, github, inputs = {}) {
  return template.replace(/\$\{\{(.*?)\}\}/g, (_, expr) =>
    String(Function('github', 'inputs', 'format', 'return (' + expr.replace(/inputs\.swift-only/g, 'inputs["swift-only"]') + ')')(github, inputs, format)))
}
function policy(path) {
  const text = readFileSync(new URL('../.github/workflows/' + path, import.meta.url), 'utf8')
  const block = text.match(/^concurrency:\n  group: (.+)\n  cancel-in-progress: (.+)$/m)
  assert.ok(block, path + ' has an explicit concurrency policy')
  return (github, inputs) => ({
    key: evaluate(block[1], github, inputs),
    cancel: evaluate(block[2], github, inputs) === 'true',
  })
}
function context(i, overrides = {}) {
  return {event_name: 'push', ref: 'refs/heads/main', run_id: i, run_attempt: '1', sha: 'revision-' + i, ...overrides}
}
for (const file of ['ci.yml', 'codeql.yml']) test(file + ': latest pending main checks only', () => {
  const p = policy(file)
  const active = p(context(1))
  assert.equal(active.cancel, false)
  let pending
  const displaced = []
  for (let i = 2; i <= 10; i++) {
    const next = p(context(i))
    assert.deepEqual(next, active)
    if (pending !== undefined) displaced.push(pending)
    pending = i
  }
  assert.deepEqual(displaced, [2,3,4,5,6,7,8,9])
  assert.equal(pending, 10)
  const pr = p(context(20, {event_name: 'pull_request', ref: 'refs/pull/8/merge'}))
  assert.equal(pr.cancel, true)
  assert.notEqual(pr.key, active.key)
  assert.equal(pr.key, p(context(21, {event_name: 'pull_request', ref: 'refs/pull/8/merge'})).key)
  assert.notEqual(pr.key, p(context(22, {event_name: 'pull_request', ref: 'refs/pull/9/merge'})).key)
  const isolated = [
    p(context(10, {run_attempt: '2'})),
    p(context(11, {sha: 'revision-10', run_attempt: '2'})),
    p(context(23, {event_name: 'workflow_dispatch'})),
    p(context(24, {event_name: 'workflow_dispatch'})),
  ]
  if (file === 'codeql.yml') isolated.push(p(context(25), {'swift-only': true}), p(context(26), {'swift-only': true}))
  for (const entry of isolated) assert.equal(entry.cancel, false)
  assert.equal(new Set([active.key, ...isolated.map(x => x.key)]).size, isolated.length + 1)
})
