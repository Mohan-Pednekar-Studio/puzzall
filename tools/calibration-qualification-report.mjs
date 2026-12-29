import fs from 'node:fs';
import { pathToFileURL } from 'node:url';

const tiers = ['beginner','easy','medium','hard','expert'];
const singularStatuses = ['certified','ordinaryAdequate','outsideProofBudget','unsupportedFamily','invalidBoard','insufficientEndurance'];

export function qualify(log, {expectedRecipeRows, expectedSingularRows, expectedTrialsPerBand = 2} = {}) {
  const recipe = new Map(), singular = new Map();
  function add(map, key, entry) {
    if (map.has(key) && JSON.stringify(map.get(key)) !== JSON.stringify(entry)) throw Error('Conflicting observation: ' + key);
    map.set(key, entry);
  }
  for (const line of log.split(/\r?\n/)) {
    const r = line.match(/CALIBRATION_RECIPE (\w+) (\w+) (\d+) (\w+) attempts=(\d+) accepted=(\w+)/);
    if (r) {
      const [,family,band,seed,status,count,accepted] = r;
      const attempts = Number(count);
      if (!tiers.includes(band) || !['certified','unavailable'].includes(status) ||
          !Number.isInteger(attempts) || attempts < 1 || attempts > 32 ||
          (status === 'certified' ? !/^\d+$/.test(accepted) : accepted !== 'none')) throw Error('Malformed recipe: ' + line);
      add(recipe, [family,band,seed].join('|'), {family,band,seed,status,attempts,accepted});
    }
    const s = line.match(/CALIBRATION_SINGULAR (\w+) (\w+) (\d+) (\w+) (\w+) depth=(-?\d+) decisive=(\d+) effort=(\d+) operations=(\d+)/);
    if (s) {
      const [,family,nominal,seed,status,ordinary,depthRaw,decisiveRaw,effortRaw,operationsRaw] = s;
      const depth = Number(depthRaw), decisive = Number(decisiveRaw), effort = Number(effortRaw), operations = Number(operationsRaw);
      if (!tiers.includes(nominal) || !singularStatuses.includes(status) ||
          (status === 'ordinaryAdequate' ? !tiers.includes(ordinary) : ordinary !== 'none') ||
          (status === 'certified' && (depth !== 3 || decisive < 3 || effort < 20))) throw Error('Malformed Singular proof: ' + line);
      add(singular, [family,nominal,seed].join('|'), {family,nominal,seed,status,ordinary,depth,decisive,effort,operations});
    }
  }
  if (recipe.size !== expectedRecipeRows || singular.size !== expectedSingularRows) throw Error('Incomplete qualification sample');
  const families = {}, singularStatusCounts = {}, singularAnchors = [];
  for (const r of recipe.values()) {
    const f = families[r.family] ??= {};
    const band = f[r.band] ??= {trials:0, certified:0, maxAttempts:0, failedSeeds:[], acceptedSeeds:[]};
    band.trials++;
    band.maxAttempts = Math.max(band.maxAttempts,r.attempts);
    if (r.status === 'certified') { band.certified++; band.acceptedSeeds.push(r.accepted); }
    else band.failedSeeds.push(r.seed);
  }
  for (const f of Object.values(families)) for (const band of Object.values(f)) {
    if (band.trials !== expectedTrialsPerBand) throw Error('Incomplete band trial');
    band.passedSample = band.certified === band.trials;
  }
  for (const s of singular.values()) {
    singularStatusCounts[s.status] = (singularStatusCounts[s.status] ?? 0)+1;
    if (s.status === 'certified') singularAnchors.push(s);
  }
  return {recipeRows:recipe.size,singularRows:singular.size,families,singularStatusCounts,singularAnchors,
    productionApproved:false};
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [file, recipe, singular] = process.argv.slice(2);
  console.log(JSON.stringify(qualify(fs.readFileSync(file,'utf8'), {expectedRecipeRows:Number(recipe),expectedSingularRows:Number(singular)}),null,2));
}
