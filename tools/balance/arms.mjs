// A changed reach moves a cut's poses, so the sword's planned turns are worked out
// again for those cuts, into a copy, and the arms are then checked on them.
import { copyFileSync, mkdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { findGodot } from '../godot.mjs';
import { problems, run } from '../process.mjs';

export const FILES = ['turns.gd', 'turns_more.gd'];
// Roughly what the generator takes for one cut on the owner's laptop.
const SECONDS = 20;
const model = root => join(root, 'godot', 'view', 'model');

// The changes that leave a planned cut's arms out of date.
export function reached(root, changes) {
  const texts = FILES.map(name => {
    try { return readFileSync(join(model(root), name), 'utf8'); }
    catch { return ''; }
  }).join('\n');
  return changes.filter(change => change.field === 'reach_cm' && change.file === 'moves/itsuki'
    && texts.includes(`\t"${change.key.split(', ').at(-1)}": [`));
}

async function godot(root, script, args, required, timeout) {
  const env = {...process.env};
  for (const name of ['APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME']) {
    env[name] = join(root, '.local', 'balance', 'user');
    mkdirSync(env[name], {recursive: true});
  }
  const result = await run(await findGodot(root, false), ['--headless', '--path', 'godot', '--script', script,
    '--', ...args], {cwd: root, env, timeout});
  const failed = problems(result, required);
  if (failed.length) throw Error(failed.join('\n'));
  return result.output;
}

// Returns {folder: where the new files are, or null if there is no art to work
// from, warnings}. data is the folder of the candidate numbers.
export async function arms(root, data, changes, say) {
  const into = join(root, '.local', 'balance', 'turns');
  mkdirSync(into, {recursive: true});
  for (const name of FILES) copyFileSync(join(model(root), name), join(into, name));
  const names = changes.map(change => change.key.split(', ').at(-1));
  for (const change of changes) {
    say(`${change.key}: working out the arms again, about ${SECONDS * changes.length} seconds`);
  }
  const paths = ['--data=' + data.replaceAll('\\', '/'), '--moves=' + names.join(',')];
  const folder = into.replaceAll('\\', '/');
  const made = await godot(root, 'res://tests/make_turns.gd', [...paths, '--into=' + folder],
    /^(wrote \d+ strikes|SKIPPED)/, 900000);
  if (/^SKIPPED/m.test(made)) {
    return {folder: null, warnings: ['The arms were not worked out again: the private art is not on this computer.']};
  }
  const checked = await godot(root, 'res://tests/check_arms.gd', [...paths, '--turns=' + folder],
    /^Arms checked/, 600000);
  // Whole lines: "Heel" is also the end of "Back Heel".
  const lines = new Set(checked.split(/\r?\n/));
  const warnings = changes.filter(change => lines.has('Arms fail: ' + change.key.split(', ').at(-1)))
    .map(change => `${change.key}: with this reach his arms can't follow cleanly. Try a value closer to ${change.old}.`);
  return {folder: into, warnings};
}
