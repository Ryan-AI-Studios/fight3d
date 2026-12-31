// Runs every check, locally and in CI: node tools/verify.mjs [--setup]
import { existsSync, mkdirSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { findGodot, VERSION } from './godot.mjs';
import { missedSuites, problems, run, skipped } from './process.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const local = join(root, '.local');
const logs = join(local, 'logs');
mkdirSync(logs, {recursive: true});

// Godot gets private folders, so tests never touch real saves or editor settings.
function privateFolders(user) {
  const env = {...process.env};
  for (const name of ['APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME']) {
    env[name] = join(local, user, name.toLowerCase());
    mkdirSync(env[name], {recursive: true});
  }
  return env;
}
const env = privateFolders('user');

// Looked for here rather than asked of Godot, where art that does not load reads
// as no art.
const fighters = join(root, 'godot', 'art', 'fighters');
const artHere = existsSync(fighters)
  && readdirSync(fighters).some(name => existsSync(join(fighters, name, 'fighter.json')));
// What the suites say they did not check, filled in by the test run.
let skips = null;

// The simulation tests run in shares: together on a build machine, one after
// another on a desk, where memory is short. A desk takes one share more, so that
// none comes near its time limit.
const together = Boolean(process.env.CI);
const PARTS = together ? 4 : 5;

const timings = [];
async function phase(name, work) {
  const start = performance.now();
  try { return await work(); }
  finally { timings.push([name, (performance.now() - start) / 1000]); }
}

function judge(name, result, required) {
  writeFileSync(join(logs, name.replaceAll(' ', '-') + '.log'), result.output);
  console.log(`\n--- ${name} ---\n${result.output.trimEnd()}`);
  const found = problems(result, required);
  if (found.length) throw Error(`${name} failed:\n  ${found.join('\n  ')}`);
}

const node = (name, args) => phase(name, async () =>
  judge(name, await run(process.execPath, args, {cwd: root})));

// Each share has its own private folders, since suites write settings files.
async function simulationTests(godot) {
  const outputs = [];
  const share = part => phase(`tests ${part} of ${PARTS}`, async () => {
    const result = await run(godot, ['--headless', '--path', 'godot', '--script', 'res://tests/run.gd',
      '--', `--part=${part}/${PARTS}`], {cwd: root, env: privateFolders(`user-${part}`), timeout: 600000});
    outputs.push(result.output);
    judge(`simulation tests ${part}`, result, /^Checks: [1-9]\d*, failures: 0$/);
  });
  const failed = [];
  const parts = Array.from({length: PARTS}, (_, i) => i + 1);
  if (together) {
    for (const end of await Promise.allSettled(parts.map(share))) {
      if (end.status === 'rejected') failed.push(end.reason.message);
    }
  } else {
    // A failure does not hide what the later shares would have found.
    for (const part of parts) await share(part).catch(error => failed.push(error.message));
  }
  skips = skipped(outputs, artHere);
  failed.push(...skips.failures);
  if (failed.length) throw Error(failed.join('\n'));
  const missed = missedSuites(outputs);
  if (missed) throw Error(missed);
}

async function main() {
  // None of these starts Godot, so they can overlap.
  const early = await Promise.allSettled([
    node('source checks', ['tools/check-source.mjs']),
    node('tool tests', ['--test', 'tools/tests/*.test.mjs']),
    phase('engine setup', () => findGodot(root, process.argv.includes('--setup')))
  ]);
  const failed = early.filter(result => result.status === 'rejected');
  if (failed.length) throw Error(failed.map(result => result.reason.message).join('\n'));
  const godot = early[2].value;

  // One Godot process at a time, except for the simulation tests on a build machine.
  const engine = (name, args, required, timeout) => phase(name, async () =>
    judge(name, await run(godot, ['--headless', ...args], {cwd: root, env, timeout}), required));
  await engine('engine version', ['--version'], new RegExp('^' + VERSION.replaceAll(/[.-]/g, '\\.') + '\\.official\\.'), 60000);
  await engine('import', ['--path', 'godot', '--import'], null, 600000);
  // The limits are there to stop a run that hangs, not a slow one.
  await simulationTests(godot);
  await engine('main scene', ['--path', 'godot', '--quit-after', '30'], /^Main scene ready$/, 120000);
  // It says ready once its effects are warmed up, which takes over 100 frames.
  await engine('effects scene', ['--path', 'godot', '--quit-after', '400', 'res://view/effects/effects_lab.tscn'],
    /^Effects lab ready$/, 120000);
}

let passed = false;
try {
  await main();
  passed = true;
} catch (error) {
  console.error('\n' + error.message);
}
if (skips) {
  console.log(`\nSkipped: ${skips.report.length} (${artHere ? 'the art is here' : 'no art here'})`);
  for (const line of skips.report) console.log('  ' + line);
}
console.log('\nPhase timings (the first three overlap, as do the tests on a build machine):');
for (const [name, seconds] of timings) console.log(`  ${name.padEnd(18)} ${seconds.toFixed(1)}s`);
console.log(passed ? 'VERIFY PASSED' : 'VERIFY FAILED');
process.exitCode = passed ? 0 : 1;
