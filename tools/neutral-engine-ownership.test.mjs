import assert from 'node:assert/strict';
import test from 'node:test';
import {existsSync,readFileSync} from 'node:fs';
const src=(file)=>readFileSync(new URL(`../PuzzallKit/Sources/PuzzallKit/${file}`,import.meta.url),'utf8');

test('qualified generation, replay and the difficulty catalogue have a single neutral owner',()=>{
  const generator=src('CalibratedPuzzleGenerator.swift');
  for(const method of ['availableDifficulties','supports','generate','prepare','replay']){
    assert.match(generator,new RegExp(`PuzzleMechanics\\.CalibratedPuzzleGenerator\\.${method}\\(`));
  }
  assert.doesNotMatch(generator,/private static let profile|CertifiedCandidateSearch|private enum Source/);
});
test('actual reasoning and validation go to the neutral engine, not a parallel product proof',()=>{
  const proof=src('LogicalDifficultyCalibration.swift');
  assert.match(proof,/PuzzleMechanics\.LogicalDifficultyCalibration\.boundedAssess\(/);
  assert.match(proof,/PuzzleMechanics\.LogicalDifficultyCalibration\.boundedAssessSingular\(/);
  assert.doesNotMatch(proof,/private struct Model|private static func solve/);
  for(const file of ['SpatialDifficultyProof.swift','MoveDifficultyProof.swift']){
    assert.equal(existsSync(new URL(`../PuzzallKit/Sources/PuzzallKit/${file}`,import.meta.url)),false,`${file} belongs in PuzzleCore`);
  }
  const source=src('PuzzleGenerator.swift');
  const validator=source.split('public enum PuzzleValidator')[1].split('public enum Rules')[0];
  assert.match(validator,/PuzzleMechanics\.PuzzleValidator\.validate\(shared\)/);
  assert.doesNotMatch(validator,/var issues|calibrated difficulty certificate|solvableByLogic/);
  assert.match(source,/PuzzleMechanics\.PuzzleGenerator\.generate\(/);
});
