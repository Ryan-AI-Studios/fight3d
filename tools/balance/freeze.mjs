// Copies the game's numbers and the sword's turns to the frozen copy the
// exact-number tests play with, and says what differed. Run by hand only, after a
// change that is meant: a test that fails must not be able to heal itself.
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync, rmSync} from 'node:fs';
import { dirname, join } from 'node:path';

const DATA = ['arena', 'movement', 'combat', 'fighters/itsuki', 'fighters/shihou', 'moves/itsuki',
  'moves/shihou'];
const TURNS = ['turns.gd', 'turns_more.gd'];
// The staff fighter's arms: an index, and a folder with a file for each strike.
const ARMS = 'arm_turns';

function armFiles(folder) {
  const kept = existsSync(join(folder, ARMS)) ? readdirSync(join(folder, ARMS)) : [];
  return [`${ARMS}.gd`, ...kept.filter(name => name.endsWith('.gd')).sort().map(name => `${ARMS}/${name}`)];
}

// Every value of the file by its path, with a move named rather than numbered.
function flat(value, path = '', found = new Map()) {
  if (value === null || typeof value !== 'object') return found.set(path, JSON.stringify(value));
  for (const [key, each] of Object.entries(value)) {
    const name = each && typeof each === 'object' && !Array.isArray(each) && each.name ? each.name : key;
    flat(each, path ? `${path}, ${name}` : String(name), found);
  }
  return found;
}

function dataChanges(file, before, after) {
  const was = flat(JSON.parse(before)), now = flat(JSON.parse(after));
  const changes = [...new Set([...was.keys(), ...now.keys()])]
    .filter(path => was.get(path) !== now.get(path))
    .map(path => `${file}: ${path}: ${was.get(path) ?? 'new'} to ${now.get(path) ?? 'gone'}`);
  return changes.length ? changes : [`${file}: written differently, same numbers`];
}

// The strikes whose entry differs.
function turnChanges(file, before, after) {
  const entries = text => new Map([...text.matchAll(/^\t"([^"]+)": \[[\s\S]*?\]\],\r?$/gm)]
    .map(match => [match[1], match[0]]));
  const was = entries(before), now = entries(after);
  const changes = [...new Set([...was.keys(), ...now.keys()])]
    .filter(name => was.get(name) !== now.get(name))
    .map(name => `${file}: the arms of ${name}`);
  return changes.length ? changes : [`${file}: changed outside the strikes`];
}

export function freeze(root, say = console.log) {
  const frozen = join(root, 'godot', 'tests', 'frozen');
  const files = [
    ...DATA.map(name => [name + '.json', join(root, 'godot', 'data', name + '.json'), dataChanges]),
    ...TURNS.map(name => [name, join(root, 'godot', 'view', 'model', name), turnChanges]),
    ...armFiles(join(root, 'godot', 'view', 'model')).map(name =>
      [name, join(root, 'godot', 'view', 'model', name), (file) => [`${file}: planned arms changed`]])
  ];
  let changed = 0;
  // A project with no planned arms has no file of them to copy; all else must be
  // there, the index too once a strike has a file.
  const planned = armFiles(join(root, 'godot', 'view', 'model')).length > 1;
  const optional = (name, from) => name === `${ARMS}.gd` && !planned && !existsSync(from);
  for (const [name, from, said] of files.filter(([name, from]) => !optional(name, from))) {
    const to = join(frozen, name);
    const after = readFileSync(from, 'utf8');
    const before = existsSync(to) ? readFileSync(to, 'utf8') : null;
    if (before === after) continue;
    changed++;
    for (const line of before === null ? [`${name}: new`] : said(name, before, after)) say(line);
    mkdirSync(dirname(to), {recursive: true});
    writeFileSync(to, after);
  }
  // A strike whose planned arms are gone leaves the frozen copy too.
  const kept = new Set(files.filter(([, from]) => existsSync(from)).map(([name]) => name));
  for (const name of armFiles(frozen)) {
    if (kept.has(name) || !existsSync(join(frozen, name))) continue;
    changed++;
    say(`${name}: gone`);
    rmSync(join(frozen, name));
    rmSync(join(frozen, `${name}.uid`), {force: true});
  }
  say(changed ? `The frozen copy now matches the game (${changed} files).` : 'The frozen copy already matches the game.');
}
