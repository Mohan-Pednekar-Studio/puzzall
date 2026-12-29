import fs from 'node:fs';
import { pathToFileURL } from 'node:url';

const names = ['beginner', 'easy', 'medium', 'hard', 'expert'];
const statuses = ['measured', 'notInstrumented', 'outsideProofBudget', 'invalidBoard'];

// Deliberately refuse incomplete and conflicting artifacts. An absent band or
// an unobserved family is not a certified single-tier exception.
export function report(lines, { expectedFamilies, expectedPerTier } = {}) {
  for (const [name, expected] of Object.entries({expectedFamilies, expectedPerTier})) {
    if (expected !== undefined && (!Number.isSafeInteger(expected) || expected <= 0)) throw Error('Invalid expected count: ' + name);
  }
  const rows = new Map();
  for (const line of lines.split(/\r?\n/)) {
    const match = line.match(/CALIBRATION_V1 (\w+) (\w+) (\d+) (\w+) (\w+) depth=(-?\d+) decisive=(\d+) effort=(\d+) operations=(\d+)/);
    if (!match) continue;
    const [, family, requested, seed, status, band, depth, decisive, effort, operations] = match;
    if (!names.includes(requested) || !statuses.includes(status) ||
        (status === 'measured' ? !names.includes(band) : band !== 'none')) {
      throw Error('Malformed evidence row: ' + line);
    }
    const key = [family, requested, seed].join('|');
    const row = {family, requested, seed, status, band, depth: Number(depth), decisive: Number(decisive), effort: Number(effort), operations: Number(operations)};
    if (rows.has(key) && JSON.stringify(rows.get(key)) !== JSON.stringify(row)) throw Error('Conflicting evidence: ' + key);
    rows.set(key, row);
  }
  if (!rows.size) throw Error('No calibration evidence');
  const families = {};
  for (const row of rows.values()) {
    const f = families[row.family] ??= {
      samples: 0,
      counts: Object.fromEntries(names.map(name => [name, 0])),
      unresolved: {},
      requested: Object.fromEntries(names.map(name => [name, 0])),
      anchors: {},
      unresolvedExamples: {}
    };
    f.samples++;
    f.requested[row.requested]++;
    if (row.status === 'measured') {
      f.counts[row.band]++;
      // Deterministic representatives, preserving the exact 64-bit seed as a
      // string. The reviewer can regenerate these boards to inspect necessary
      // techniques; the longest-effort example exposes misleading length.
      const example = {seed: row.seed, requested: row.requested, depth: row.depth, decisive: row.decisive, effort: row.effort, operations: row.operations};
      const anchors = f.anchors[row.band] ??= {smallestProof: example, longestEffort: example};
      if (row.operations < anchors.smallestProof.operations ||
          (row.operations === anchors.smallestProof.operations && row.seed < anchors.smallestProof.seed)) anchors.smallestProof = example;
      if (row.effort > anchors.longestEffort.effort ||
          (row.effort === anchors.longestEffort.effort && row.seed < anchors.longestEffort.seed)) anchors.longestEffort = example;
    } else {
      f.unresolved[row.status] = (f.unresolved[row.status] ?? 0) + 1;
      if (!f.unresolvedExamples[row.status] || row.seed < f.unresolvedExamples[row.status].seed) {
        f.unresolvedExamples[row.status] = {seed: row.seed, requested: row.requested, operations: row.operations};
      }
    }
  }
  if (expectedFamilies && Object.keys(families).length !== expectedFamilies) throw Error('Incomplete family coverage');
  for (const [family, f] of Object.entries(families)) {
    if (expectedPerTier && names.some(tier => f.requested[tier] !== expectedPerTier)) {
      throw Error('Incomplete nominal-tier coverage: ' + family);
    }
    f.observedBands = names.filter(tier => f.counts[tier] > 0);
    f.needsMoreEvidence = f.observedBands.length < 2 || Object.keys(f.unresolved).length > 0;
    f.isApprovedSupportMatrix = false;
  }
  return {samples: rows.size, families};
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [file, families, samplesPerTier] = process.argv.slice(2);
  console.log(JSON.stringify(report(fs.readFileSync(file, 'utf8'), {
    expectedFamilies: families === undefined ? undefined : Number(families),
    expectedPerTier: samplesPerTier === undefined ? undefined : Number(samplesPerTier)
  }), null, 2));
}
