import { test } from 'node:test';
import assert from 'node:assert/strict';
import { qualify } from './calibration-qualification-report.mjs';
const a = 'CALIBRATION_RECIPE maze easy 1 certified attempts=3 accepted=18446744073709551614';
const b = 'CALIBRATION_RECIPE maze easy 2 unavailable attempts=32 accepted=none';
const c = 'CALIBRATION_SINGULAR takuzu expert 3 ordinaryAdequate expert depth=2 decisive=9 effort=100 operations=2000';
const d = 'CALIBRATION_SINGULAR takuzu expert 4 certified none depth=3 decisive=4 effort=100 operations=20000';

test('qualification sample never promotes unavailable or ordinary proof and retains exact seed', () => {
  const result = qualify([a,b,c,d].join('\n'), {expectedRecipeRows:2,expectedSingularRows:2});
  assert.equal(result.families.maze.easy.passedSample,false);
  assert.deepEqual(result.families.maze.easy.acceptedSeeds,['18446744073709551614']);
  assert.equal(result.singularAnchors.length,1);
  assert.equal(result.singularAnchors[0].seed,'4');
  assert.equal(result.productionApproved,false);
});
test('reject incomplete reports or a purported Singular result with no deeper proof', () => {
  assert.throws(() => qualify([a,c].join('\n'), {expectedRecipeRows:2,expectedSingularRows:2}));
  assert.throws(() => qualify([a,b,c,d.replace('depth=3','depth=2')].join('\n'), {expectedRecipeRows:2,expectedSingularRows:2}));
});
