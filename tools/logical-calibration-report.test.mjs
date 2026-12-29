import { test } from 'node:test';
import assert from 'node:assert/strict';
import { report } from './logical-calibration-report.mjs';
const row = (nominal, seed, status, band) =>
  `CALIBRATION_V1 maze ${nominal} ${seed} ${status} ${band} depth=0 decisive=0 effort=7 operations=70`;

test('measurement is not a supported tier matrix; duplicates do not inflate coverage', () => {
  const r = row('beginner','4','measured','easy');
  const summary = report([r,r,row('expert','5','outsideProofBudget','none')].join('\n'));
  assert.equal(summary.samples, 2);
  assert.deepEqual(summary.families.maze.observedBands, ['easy']);
  assert.equal(summary.families.maze.isApprovedSupportMatrix, false);
  assert.equal(summary.families.maze.needsMoreEvidence, true);
});

test('fail closed on missing or contradictory sample evidence', () => {
  const r = row('beginner','4','measured','easy');
  assert.throws(() => report(r, {expectedFamilies: 24}));
  assert.throws(() => report(r, {expectedFamilies: 1, expectedPerTier: 2}));
  assert.throws(() => report([r,row('beginner','4','measured','expert')].join('\n')));
  assert.throws(() => report(row('beginner','4','outsideProofBudget','expert')));
});
