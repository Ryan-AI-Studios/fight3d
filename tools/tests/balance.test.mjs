import assert from 'node:assert/strict';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { back, inPlainWords, out } from '../balance.mjs';
import { placed } from '../balance/check.mjs';
import { decode, parse, write } from '../balance/csv.mjs';
import { freeze } from '../balance/freeze.mjs';

// The frozen numbers, so that these tests hold whatever the game's are.
const frozen = fileURLToPath(new URL('../../godot/tests/frozen/', import.meta.url));
const quiet = () => {};
const takes = async () => null;

function game(t) {
  const root = mkdtempSync(join(tmpdir(), 'balance-'));
  t.after(() => rmSync(root, {recursive: true, force: true}));
  cpSync(frozen, join(root, 'godot', 'data'), {recursive: true});
  out(root, quiet);
  return root;
}
const data = (root, name) => readFileSync(join(root, 'godot', 'data', name + '.json'), 'utf8');
const table = (root, name) => parse(decode(readFileSync(join(root, '.local', 'balance', name))));
const put = (root, name, rows) => writeFileSync(join(root, '.local', 'balance', name), write(rows));
// The table with one cell of one move set.
function set(root, move, heading, value, name = 'moves.csv') {
  const rows = table(root, name);
  rows.find(row => row.includes(move))[rows[0].indexOf(heading)] = value;
  put(root, name, rows);
}
async function load(root, check = takes) {
  const said = [];
  const done = await back(root, line => said.push(line), check);
  return {done, said: said.join('\n')};
}

test('a table that was not edited changes no byte', async t => {
  const root = game(t);
  const before = data(root, 'moves/itsuki');
  const {done, said} = await load(root, () => assert.fail('nothing to check'));
  assert.ok(done);
  assert.match(said, /^Nothing to change/);
  assert.equal(data(root, 'moves/itsuki'), before);
});

test('an edit changes only its own number, and is said', async t => {
  const root = game(t);
  const before = data(root, 'moves/itsuki');
  set(root, 'Straight Cut', 'Damage', '80');
  set(root, 'Straight Cut', 'Frames before it hits', '17');
  set(root, 'Straight Cut', 'Advantage if blocked', '-5');
  set(root, 'Straight Cut', 'Advantage if it hits', 'Heavy');
  set(root, 'Shihou', 'Health', '1100', 'fighters.csv');
  const {done, said} = await load(root);
  assert.ok(done, said);
  assert.ok(said.includes('Itsuki, Straight Cut: damage 75 to 80'), said);
  assert.ok(said.includes('Shihou: health 1000 to 1100'), said);
  const line = text => text.split('\n').find(each => each.includes('"Straight Cut"'));
  assert.equal(line(data(root, 'moves/itsuki')), line(before).replace('"start": 17', '"start": 18')
    .replace('"damage": 75', '"damage": 80').replace('"on_block": -8', '"on_block": -5')
    .replace('"on_hit": 5', '"on_hit": "heavy"'));
  assert.equal(data(root, 'moves/itsuki').replace(line(data(root, 'moves/itsuki')), line(before)), before);
  assert.match(data(root, 'fighters/shihou'), /"health": 1100,/);
});

test('rows in another order, semicolons and empty rows are read', async t => {
  const root = game(t);
  set(root, 'Heel', 'Damage', '36');
  const [head, ...rows] = table(root, 'moves.csv');
  const lines = [head, ...rows.reverse()].map(row => row.map(cell => `"${cell}"`).join(';'));
  writeFileSync(join(root, '.local', 'balance', 'moves.csv'), '\uFEFF' + lines.join('\r') + '\r;;;\r\n\r\n');
  const {done, said} = await load(root);
  assert.ok(done, said);
  assert.equal(said, 'Itsuki, Heel: damage 35 to 36');
});

test('one bad number writes nothing and names its row and column', async t => {
  const root = game(t);
  const before = data(root, 'moves/itsuki');
  set(root, 'Heel', 'Damage', '36');
  set(root, 'Straight Cut', 'Frames it can hit', 'three');
  const {done, said} = await load(root);
  assert.equal(done, false);
  assert.match(said, /moves\.csv, row \d+ \(Itsuki, Straight Cut\), column "Frames it can hit": "three"/);
  assert.equal(data(root, 'moves/itsuki'), before);
});

test('what the game refuses is not written, and is placed in the table', async t => {
  const root = game(t);
  const before = data(root, 'moves/itsuki');
  set(root, 'Heel', 'Damage', '36');
  set(root, 'Straight Cut', 'Advantage if blocked', '-60');
  const {done, said} = await load(root, async (_, texts, changes) =>
    placed('C:/x/moves/itsuki.json: Straight Cut: the block advantage leaves no stun', changes));
  assert.equal(done, false);
  assert.match(said, /row \d+ \(Itsuki, Straight Cut\), column "Advantage if blocked": Straight Cut: the block/);
  assert.equal(data(root, 'moves/itsuki'), before);
});

test('a missing or doubled row, or a missing column, is refused', async t => {
  const root = game(t);
  const before = data(root, 'moves/itsuki');
  set(root, 'Straight Cut', 'Damage', '80');
  const rows = table(root, 'moves.csv');
  for (const [broken, expected] of [
    [rows.filter(row => row[1] !== 'Heel'), /the row for Itsuki, Heel is missing/],
    [[...rows, rows[1]], /this is also row 2; keep one/],
    [rows.map(row => row.slice(0, -1)), /the column "Advantage if it hits" is missing/],
    [rows.map(row => [...row, row[rows[0].indexOf('Damage')]]), /the column "Damage" is there twice; keep one/]
  ]) {
    put(root, 'moves.csv', broken);
    const {done, said} = await load(root);
    assert.equal(done, false);
    assert.match(said, expected);
    assert.equal(data(root, 'moves/itsuki'), before);
  }
});

test('an unclosed quote is refused in a sentence, and the table kept', async t => {
  const root = game(t);
  const before = data(root, 'moves/itsuki');
  const path = join(root, '.local', 'balance', 'moves.csv');
  writeFileSync(path, readFileSync(path, 'utf8').replace(',35,', ',"35,'));
  await assert.rejects(load(root), /Nothing was changed\. In .*moves\.csv a quotation mark \("\) is opened and never closed\./);
  assert.equal(data(root, 'moves/itsuki'), before);
  const said = [];
  out(root, line => said.push(line));
  assert.ok(said.some(line => line.includes('A copy is in')), said.join('\n'));
});

test('a cell the spreadsheet only rewrote changes nothing', async t => {
  const root = game(t);
  const file = join(root, 'godot', 'data', 'fighters', 'itsuki.json');
  writeFileSync(file, data(root, 'fighters/itsuki').replace('"health": 1000', '"health": 1200'));
  set(root, 'Itsuki', 'Health', '1,000', 'fighters.csv');
  set(root, 'Itsuki', 'Damage %', '100.0', 'fighters.csv');
  const rows = table(root, 'moves.csv');
  const at = rows[0].indexOf('Advantage if it hits');
  const row = rows.find(each => each[at] === 'knockdown');
  row[at] = 'Knockdown';
  put(root, 'moves.csv', rows);
  const {done, said} = await load(root, () => assert.fail('nothing to check'));
  assert.ok(done, said);
  assert.match(said, /^Nothing to change/);
  assert.match(data(root, 'fighters/itsuki'), /"health": 1200/);
});

test('a move both fighters have is blamed on the one whose file is named', () => {
  const change = who => ({key: who + ', Air Kick', file: 'moves/' + who.toLowerCase(), field: 'rest',
    heading: 'Frames after', where: 'row of ' + who});
  const both = [change('Itsuki'), change('Shihou')];
  const reason = 'Air Kick: rest must not be negative';
  assert.match(placed('C:/x/moves/shihou.json: ' + reason, both), /^row of Shihou/);
  assert.match(placed('moves/itsuki.json: ' + reason, both), /^row of Itsuki/);
  assert.match(placed('moves/shihou.json: ' + reason, [change('Itsuki')]), /^The game would not take/);
});

test('a table from before a column was added is compared with the game', async t => {
  const root = game(t);
  const path = join(root, '.local', 'balance', 'sent.json');
  const sent = JSON.parse(readFileSync(path, 'utf8'));
  sent['moves.csv'] = sent['moves.csv'].map(row => row.slice(0, -1));
  writeFileSync(path, JSON.stringify(sent));
  const {done, said} = await load(root, () => assert.fail('nothing to check'));
  assert.ok(done, said);
  assert.match(said, /^Nothing to change/);
});

test('a refusal is placed on the whole name, not on one inside it', () => {
  const change = (name, field, heading) => ({key: 'Shihou, ' + name, field, heading, where: 'row of ' + name});
  const changes = [change('Heel', 'rest', 'Frames after'), change('Back Heel', 'rest', 'Frames after'),
    change('Scratch', 'on_block', 'Advantage if blocked'), change('Scratch', 'rest', 'Frames after')];
  const names = changes.map(each => each.key.split(', ')[1]).concat('Scratch Scratch', 'Slide');
  const said = reason => placed('moves/shihou.json: ' + reason, changes, names);
  assert.match(said('Back Heel: rest must not be negative'), /^row of Back Heel, column "Frames after"/);
  assert.match(said('Back Heel ends before its follow-up window does'), /^row of Back Heel/);
  assert.match(said('Scratch: on_block leaves nothing of the rest'), /column "Advantage if blocked"/);
  assert.match(said('Scratch Scratch: rest must not be negative'), /^The game would not take these numbers: Scratch Scratch/);
  assert.match(said('Slide: damage must not be negative'), /^The game would not take/);
});

test('a number changed in the game since the table was written is not undone', async t => {
  const root = game(t);
  const file = join(root, 'godot', 'data', 'moves', 'itsuki.json');
  writeFileSync(file, data(root, 'moves/itsuki').replace('"damage": 35,', '"damage": 40,'));
  set(root, 'Straight Cut', 'Damage', '80');
  const {done, said} = await load(root);
  assert.ok(done, said);
  assert.equal(said, 'Itsuki, Straight Cut: damage 75 to 80');
  assert.match(data(root, 'moves/itsuki'), /"damage": 40,/);
});

test('edits that were never loaded are kept when the tables are written again', t => {
  const root = game(t);
  set(root, 'Heel', 'Damage', '36');
  const said = [];
  out(root, line => said.push(line));
  const kept = /A copy is in (.*)$/.exec(said.find(line => line.includes('copy')))[1];
  const rows = parse(decode(readFileSync(kept)));
  assert.equal(rows.find(row => row.includes('Heel'))[rows[0].indexOf('Damage')], '36');
});

test('a file held by Excel is said in plain words', () => {
  assert.match(inPlainWords({code: 'EBUSY'}, 'moves.csv').message, /Close the table in Excel first/);
});

// A root with the two files of turns, one cut in them.
function armed(t) {
  const root = game(t);
  mkdirSync(join(root, 'godot', 'view', 'model'), {recursive: true});
  for (const name of ['turns.gd', 'turns_more.gd']) {
    writeFileSync(join(root, 'godot', 'view', 'model', name), 'const TURNS = {\n\t"Long Thrust": ["x", [], [1, 1, 1]],\n}\n');
  }
  return root;
}

test('a changed reach works out the arms of that cut only, and a poor fit is said but saved', async t => {
  const root = armed(t);
  set(root, 'Long Thrust', 'Reach (cm)', '300');
  set(root, 'Heel', 'Reach (cm)', '130');
  const asked = [], said = [];
  const done = await back(root, line => said.push(line), takes, async (_, data, cuts) => {
    asked.push(...cuts.map(cut => cut.key));
    return {folder: null, warnings: [`${cuts[0].key}: closer to ${cuts[0].old}`]};
  });
  assert.ok(done, said.join('\n'));
  assert.deepEqual(asked, ['Itsuki, Long Thrust']);
  assert.ok(said.includes('Itsuki, Long Thrust: closer to 245'), said.join('\n'));
  assert.match(data(root, 'moves/itsuki'), /"reach_cm": 300,/);
});

test('the new turns are written with the numbers, and no .new file is left', async t => {
  const root = armed(t);
  const made = join(root, 'made');
  mkdirSync(made);
  for (const name of ['turns.gd', 'turns_more.gd']) writeFileSync(join(made, name), 'new ' + name);
  set(root, 'Long Thrust', 'Reach (cm)', '300');
  assert.ok(await back(root, quiet, takes, async () => ({folder: made, warnings: []})));
  for (const name of ['turns.gd', 'turns_more.gd']) {
    const path = join(root, 'godot', 'view', 'model', name);
    assert.equal(readFileSync(path, 'utf8'), 'new ' + name);
    assert.ok(!existsSync(path + '.new'));
  }
});

test('arms that cannot be worked out write nothing', async t => {
  const root = armed(t);
  const before = data(root, 'moves/itsuki');
  set(root, 'Long Thrust', 'Reach (cm)', '300');
  const {done, said} = await (async () => {
    const lines = [];
    const done = await back(root, line => lines.push(line), takes, async () => { throw Error('no turns'); });
    return {done, said: lines.join('\n')};
  })();
  assert.equal(done, false);
  assert.match(said, /could not be worked out again:\nno turns/);
  assert.equal(data(root, 'moves/itsuki'), before);
});

test('freeze says what differs and copies data and turns together', t => {
  const root = armed(t);
  cpSync(join(root, 'godot', 'data'), join(root, 'godot', 'tests', 'frozen'), {recursive: true});
  for (const name of ['turns.gd', 'turns_more.gd']) rmSync(join(root, 'godot', 'tests', 'frozen', name), {force: true});
  const said = [];
  freeze(root, line => said.push(line));
  assert.ok(said.includes('turns.gd: new'), said.join('\n'));
  const file = join(root, 'godot', 'data', 'moves', 'itsuki.json');
  writeFileSync(file, data(root, 'moves/itsuki').replace('"damage": 35,', '"damage": 40,'));
  const turns = join(root, 'godot', 'view', 'model', 'turns.gd');
  writeFileSync(turns, readFileSync(turns, 'utf8').replace('"x"', '"y"'));
  said.length = 0;
  freeze(root, line => said.push(line));
  assert.ok(said.includes('moves/itsuki.json: moves, Heel, damage: 35 to 40'), said.join('\n'));
  assert.ok(said.includes('turns.gd: the arms of Long Thrust'), said.join('\n'));
  assert.equal(readFileSync(join(root, 'godot', 'tests', 'frozen', 'moves', 'itsuki.json'), 'utf8'),
    readFileSync(file, 'utf8'));
  for (const name of ['turns.gd', 'turns_more.gd']) {
    assert.equal(readFileSync(join(root, 'godot', 'tests', 'frozen', name), 'utf8'),
      readFileSync(join(root, 'godot', 'view', 'model', name), 'utf8'));
  }
});

test('a number with a thousands comma is read, and one that could mean two things is refused', async t => {
  const root = game(t);
  set(root, 'Shihou', 'Health', '1,100', 'fighters.csv');
  const first = await load(root);
  assert.ok(first.done, first.said);
  assert.equal(first.said, 'Shihou: health 1000 to 1100');
  const rows = table(root, 'fighters.csv');
  rows[2][rows[0].indexOf('Health')] = '1.200';
  writeFileSync(join(root, '.local', 'balance', 'fighters.csv'), rows.map(row => row.join(';')).join('\r\n'));
  const {done, said} = await load(root);
  assert.equal(done, false);
  assert.match(said, /row 3 \(Shihou\), column "Health": "1\.200": write the number without a comma or full stop/);
});

test('health outside its range is refused', async t => {
  const root = game(t);
  const before = data(root, 'fighters/itsuki');
  set(root, 'Itsuki', 'Health', '5001', 'fighters.csv');
  const {done, said} = await load(root);
  assert.equal(done, false);
  assert.match(said, /column "Health": it must be at most 5000/);
  assert.equal(data(root, 'fighters/itsuki'), before);
});
