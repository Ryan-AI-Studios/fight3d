// The balance table: node tools/balance.mjs out writes the game's numbers as two
// spreadsheets under .local/balance/, in reads them back into the game's data.
import { copyFileSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { arms as godotArms, FILES as TURNS, reached } from './balance/arms.mjs';
import { check as godotCheck } from './balance/check.mjs';
import { decode, parse, write } from './balance/csv.mjs';
import { freeze } from './balance/freeze.mjs';
import { patch } from './balance/json-edit.mjs';
import { cells, compare, FIGHTERS, headings, rows, TABLES } from './balance/tables.mjs';

const SHARED = ['arena', 'movement', 'combat'];
export const HELP = `node tools/balance.mjs, then one of:
  out     write the game's numbers as two tables
  in      read the tables back into the game
  freeze  copy the game's numbers and sword turns to the tests' frozen copy, and say what differed.
          For builders, after a meant change. After a sword pose changes, run the generator
          (godot --headless --path godot --script res://tests/make_turns.gd) and then freeze.`;

function read(root) {
  const texts = {}, files = {};
  for (const name of [...SHARED, ...FIGHTERS.flatMap(who => ['fighters/' + who, 'moves/' + who])]) {
    texts[name] = readFileSync(join(root, 'godot', 'data', name + '.json'), 'utf8');
    files[name] = JSON.parse(texts[name]);
  }
  return {texts, files};
}

export function inPlainWords(error, path) {
  if (['EBUSY', 'EPERM', 'EACCES'].includes(error.code)) {
    return Error(`Close the table in Excel first: ${path} is in use.`);
  }
  return error;
}

function save(path, text) {
  try {
    mkdirSync(dirname(path), {recursive: true});
    writeFileSync(path, text);
  } catch (error) { throw inPlainWords(error, path); }
}

function load(path) {
  try { return parse(decode(readFileSync(path))); }
  catch (error) {
    if (error.code === 'ENOENT') throw Error(`${path} is not there. Run balance-open first.`);
    if (!error.code) throw Error(`Nothing was changed. In ${path} ${error.message}.`);
    throw inPlainWords(error, path);
  }
}

// Whether the file still reads as it was written. One that cannot be read was edited.
function same(path, before) {
  try { return JSON.stringify(parse(decode(readFileSync(path)))) === JSON.stringify(before); }
  catch (error) {
    if (error.code) throw inPlainWords(error, path);
    return false;
  }
}

const folder = root => join(root, '.local', 'balance');

function sent(root) {
  try { return JSON.parse(readFileSync(join(folder(root), 'sent.json'), 'utf8')); }
  catch { return {}; }
}

// Edits never loaded into the game are kept aside before a table is written over.
function keep(root, name, before, say) {
  const path = join(folder(root), name);
  if (!before || !existsSync(path)) return;
  if (same(path, before)) return;
  const kept = join(folder(root), 'kept', `${Date.now()}-${name}`);
  mkdirSync(dirname(kept), {recursive: true});
  copyFileSync(path, kept);
  say(`${name} had edits that were not saved to the game. A copy is in ${kept}`);
}

export function out(root, say = console.log) {
  const {files} = read(root);
  const last = sent(root), now = {};
  for (const [name, table] of Object.entries(TABLES)) {
    keep(root, name, last[name], say);
    now[name] = [headings(table), ...rows(name, files).map(row => cells(name, row))];
    save(join(folder(root), name), write(now[name]));
    say(`Wrote ${join(folder(root), name)}`);
  }
  save(join(folder(root), 'sent.json'), JSON.stringify(now));
}

// Returns whether the game's data now holds what the tables ask for.
export async function back(root, say = console.log, check = godotCheck, arms = godotArms) {
  const {texts, files} = read(root);
  const last = sent(root);
  const changes = [], problems = [], tables = {};
  let turned = {folder: null, warnings: []};
  for (const name of Object.keys(TABLES)) {
    tables[name] = load(join(folder(root), name));
    const found = compare(name, files, tables[name], last[name]?.slice(1));
    changes.push(...found.changes);
    problems.push(...found.problems);
  }
  if (!problems.length && changes.length) {
    const edited = {};
    for (const file of new Set(changes.map(change => change.file))) {
      edited[file] = patch(texts[file], changes.filter(c => c.file === file).map(c => [c.path, c.value]));
    }
    const refused = await check(root, {...texts, ...edited}, changes);
    const cuts = reached(root, changes);
    if (refused) problems.push(refused);
    else if (cuts.length) {
      // check() left the candidate numbers in this folder.
      try { turned = await arms(root, join(folder(root), 'check'), cuts, say); }
      catch (error) { problems.push(`The arms could not be worked out again:\n${error.message}`); }
    }
    if (!problems.length) {
      // Written beside each file first, so a full disk cannot leave half a file.
      const writes = Object.entries(edited).map(([file, text]) =>
        [join(root, 'godot', 'data', file + '.json'), text]);
      if (turned.folder) {
        for (const name of TURNS) writes.push([join(root, 'godot', 'view', 'model', name),
          readFileSync(join(turned.folder, name), 'utf8')]);
      }
      for (const [path, text] of writes) save(path + '.new', text);
      for (const [path] of writes) renameSync(path + '.new', path);
    }
  }
  if (problems.length) {
    say('Nothing was changed.\n' + problems.join('\n'));
    return false;
  }
  if (!changes.length) say('Nothing to change. If you edited a table, save it in Excel first (keep the CSV format).');
  for (const change of changes) say(change.said);
  for (const warning of turned.warnings) say(warning);
  if (changes.length) save(join(folder(root), 'sent.json'), JSON.stringify(tables));
  return true;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const root = fileURLToPath(new URL('../', import.meta.url));
  try {
    if (process.argv[2] === 'out') out(root);
    else if (process.argv[2] === 'in') process.exitCode = await back(root) ? 0 : 1;
    else if (process.argv[2] === 'freeze') freeze(root);
    else throw Error(HELP);
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
