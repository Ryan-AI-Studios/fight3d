// Asks the game's own loader whether it would take the new data, on a copy.
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { findGodot } from '../godot.mjs';
import { problems, run } from '../process.mjs';

// Which column a word in the loader's message speaks of. The first that fits.
const SPOKEN = [['block advantage', 'on_block'], ['hit advantage', 'on_hit'], ['reach_cm', 'reach_cm'],
  ['on_hit', 'on_hit'], ['start', 'start'], ['live', 'live'], ['rest', 'rest'], ['damage_percent', 'damage_percent'],
  ['damage', 'damage'], ['health', 'health'], ['walk_percent', 'walk_percent'], ['dash', 'dash_percent'],
  ['run_percent', 'run_percent'], ['jump_height', 'jump_height_percent'], ['jump_length', 'jump_length_percent']];

// The message in the table's terms: the changed cell it speaks of, if one fits.
export function placed(refusal, changes) {
  const reason = refusal.replace(/^.*?\.json: /, '');
  const word = SPOKEN.find(([said]) => reason.includes(said));
  const named = changes.filter(change => reason.includes(change.key.split(', ').at(-1)));
  const near = named.length ? named : changes;
  const hit = near.find(change => change.field === word?.[1]) ?? (near.length === 1 ? near[0] : null);
  if (hit) return `${hit.where}, column "${hit.heading}": ${reason}`;
  return `The game would not take these numbers: ${reason}`;
}

export async function check(root, texts, changes) {
  const data = join(root, '.local', 'balance', 'check');
  for (const [name, text] of Object.entries(texts)) {
    mkdirSync(dirname(join(data, name + '.json')), {recursive: true});
    writeFileSync(join(data, name + '.json'), text);
  }
  const godot = await findGodot(root, false);
  const env = {...process.env};
  for (const name of ['APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME']) {
    env[name] = join(root, '.local', 'balance', 'user');
    mkdirSync(env[name], {recursive: true});
  }
  const result = await run(godot, ['--headless', '--path', 'godot', '--script', 'res://data/check_numbers.gd',
    '--', data.replaceAll('\\', '/')], {cwd: root, env, timeout: 120000});
  const failed = problems(result, /^Numbers (taken|refused)/);
  if (failed.length) throw Error('The check did not run:\n' + failed.join('\n'));
  const refusal = /^Numbers refused: (.*?)\r?$/m.exec(result.output);
  return refusal ? placed(refusal[1], changes) : null;
}
