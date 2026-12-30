// Asks the game's own loader whether it would take the new data, on a copy.
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { findGodot } from '../godot.mjs';
import { problems, run } from '../process.mjs';

// Which column a word in the loader's message speaks of. Whole words; the first that fits.
const SPOKEN = [['block advantage', 'on_block'], ['hit advantage', 'on_hit'], ['reach_cm', 'reach_cm'],
  ['on_hit', 'on_hit'], ['on_block', 'on_block'], ['before it hits', 'start'], ['start', 'start'], ['live', 'live'], ['rest', 'rest'], ['damage_percent', 'damage_percent'],
  ['damage', 'damage'], ['health', 'health'], ['walk_percent', 'walk_percent'], ['dash_percent', 'dash_percent'], ['dash', 'dash_percent'],
  ['run_percent', 'run_percent'], ['jump_height_percent', 'jump_height_percent'],
  ['jump_length_percent', 'jump_length_percent']];
const nameOf = change => change.key.split(', ').at(-1);

// The message in the table's terms: the changed cell it speaks of, if one fits.
// names is every move's, so that "Scratch Scratch" is never read as "Scratch".
export function placed(refusal, changes, names = changes.map(nameOf)) {
  const reason = refusal.replace(/^.*?\.json: /, '');
  const word = SPOKEN.find(([said]) => new RegExp(`\\b${said}\\b`).test(reason));
  const spoken = [...names, ...changes.map(nameOf)].sort((a, b) => b.length - a.length)
    .find(name => reason.startsWith(name + ':') || reason.startsWith(name + ' '));
  // Both fighters have an "Air Kick": the file the message names says whose.
  const file = /((?:moves|fighters)\/\w+)\.json: /.exec(refusal)?.[1];
  const named = changes.filter(change => nameOf(change) === spoken && (!file || change.file === file));
  // A move named that was not edited is not pinned on one that was.
  const near = spoken ? named : changes;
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
  const names = Object.entries(texts).filter(([name]) => name.startsWith('moves/'))
    .flatMap(([, text]) => JSON.parse(text).moves.map(move => move.name));
  const refusals = [...result.output.matchAll(/^Numbers refused: (.*?)\r?$/gm)]
    .map(match => placed(match[1], changes, names));
  return refusals.length ? refusals.join('\n') : null;
}
