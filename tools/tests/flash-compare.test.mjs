import assert from 'node:assert/strict';
import test from 'node:test';
import { compare, counts } from '../flash-compare.mjs';

const row = (mode, name, value, signal = ' | as shown') =>
  `${mode} | ${name} | over 2.5%${signal}: 4 changes, ${value} flashes/s, widest 1.0%, at []`;
const blow = (mode, value) => `BLOW|${mode}|Kick|near|p1|1.2|${value}|0.5|8.0|hit|[]|[]|other|next 2.35`;

test('reduced flash at or under normal passes, in every kind of log', () => {
  for (const [normal, reduced] of [[row('normal', 'beam', '2.0'), row('reduced', 'beam', '2.0')],
    [row('moon', 'stroke', '1.5', ''), row('moonred', 'stroke', '0.5', '')],
    [blow('normal', '1.0'), blow('reduced', '0.5')]]) {
    assert.deepEqual(compare(normal, reduced), {cases: 1, problems: [], accepted: []});
  }
});

test('reduced flash above normal fails, within both limits too', () => {
  for (const [normal, reduced] of [[row('normal', 'beam', '1.5'), row('reduced', 'beam', '2.0')],
    [blow('normal', '0.5'), blow('reduced', '1.0')]]) {
    assert.match(compare(normal, reduced).problems.join(), /with reduced flash/);
  }
});

test('each side has its own limit', () => {
  assert.equal(compare(row('normal', 'a', '3.0'), row('reduced', 'a', '2.5')).problems.length, 0);
  assert.equal(compare(row('normal', 'a', '3.5'), row('reduced', 'a', '2.5')).problems.length, 1);
  assert.equal(compare(row('normal', 'a', '3.0'), row('reduced', 'a', '3.0')).problems.length, 1);
});

test('a case that was not counted on both sides fails', () => {
  const two = `${row('normal', 'a', '1.0')}\r\n${row('normal', 'b', '1.0')}`;
  assert.equal(compare(two, row('reduced', 'a', '1.0')).problems.length, 1);
  assert.equal(compare(row('normal', 'a', '1.0'), two).problems.length, 1);
  assert.equal(compare('', '').problems.length, 2);
  const missed = `${row('normal', 'a', '1.0')}\nMISSED a never lands`;
  assert.equal(compare(missed, row('reduced', 'a', '1.0')).problems.length, 1);
});

test('only what is shown, over the smallest area, is held to the rule', () => {
  const text = [row('normal', 'a', '1.0'), row('normal', 'a', '9.0', ' | without effects'),
    row('normal', 'a', '9.0').replace('2.5%', '5.0%')].join('\n');
  assert.deepEqual([...counts(text).found], [['a', {mode: 'normal', changes: 4, rate: 1}]]);
});

// An exception that allows no more changes than normal, with other numbers, names
// and fighters put in.
const OWN = [{normal: 'moon', reduced: 'moonred', name: 'stroke, player 2', who: 'itsuki,shihou',
  ceiling: 2, why: 'looked at'}];
const stroke = (mode, value, changes = 9, {name = 'stroke, player 2', fighters = 'itsuki,shihou'} = {}) =>
  `FIGHTERS|${name}|${fighters}\n${mode} | ${name} | over 2.5%: ${changes} changes, ${value} flashes/s, widest 1.0%, at []`;
const held = (normal, reduced, changes, other) =>
  compare(stroke('moon', normal, 9, other), stroke('moonred', reduced, changes, other), OWN);

test('the accepted case passes at its ceiling with no more changes than normal', () => {
  const {problems, accepted} = held('1.5', '2.0', 9);
  assert.deepEqual(problems, []);
  assert.match(accepted.join(), /stroke, player 2.*accepted/);
});

test('the accepted case fails above its ceiling', () => {
  assert.match(held('1.5', '2.5', 9).problems.join(), /beyond its exception/);
});

test('the accepted case fails with more changes than normal', () => {
  assert.match(held('1.5', '2.0', 10).problems.join(), /beyond its exception/);
});

test('the exception fails once it is no longer needed', () => {
  assert.match(held('2.0', '2.0', 9).problems.join(), /no longer needed/);
});

test('the exception covers no other seat, fighter or scene', () => {
  for (const other of [{name: 'stroke, player 1'}, {fighters: 'shihou,shihou'}]) {
    assert.equal(held('1.5', '2.0', 9, other).problems.length, 1);
  }
  assert.equal(compare(stroke('normal', '1.5'), stroke('reduced', '2.0'), OWN).problems.length, 1);
});

test('the list in use excuses no other scene', () => {
  assert.equal(compare(stroke('moon', '1.5'), stroke('moonred', '2.0')).problems.length, 1);
  assert.equal(compare(landed('normal', '1.5', 8), landed('reduced', '2.0', 10)).problems.length, 1);
});

// The one case in the list in use.
const mountain = (reduced, changes, ultimate = 'Five Finger Mountain by player 2', normal = '1.0') =>
  compare(landed('normal', normal, 8, ultimate), landed('reduced', reduced, changes, ultimate));

test("the list's accepted case passes at its ceiling with its number of changes", () => {
  const {problems, accepted} = mountain('1.5', 6);
  assert.deepEqual(problems, []);
  assert.match(accepted.join(), /ultimate far side.*accepted/);
});

test("the list's accepted case fails past either bound", () => {
  assert.match(mountain('2.0', 6).problems.join(), /beyond its exception/);
  assert.match(mountain('1.5', 7).problems.join(), /beyond its exception/);
});

test("the list's exception fails once unneeded and covers no other", () => {
  assert.match(mountain('1.0', 6).problems.join(), /no longer needed/);
  for (const other of ['Eye of the Storm by player 2', 'Five Finger Mountain by player 1']) {
    const {problems, accepted} = mountain('1.5', 6, other);
    assert.equal(problems.length, 1);
    assert.deepEqual(accepted, []);
  }
});

// An exception for an Ultimate, told apart by what the log says landed, that
// allows more changes than normal.
const STORM = [{normal: 'normal', reduced: 'reduced', name: 'ultimate far side',
  who: 'Eye of the Storm by player 2', ceiling: 2, changes: 10, why: 'looked at'}];
const landed = (mode, value, changes, ultimate = 'Eye of the Storm by player 2') =>
  `LANDED ultimate far side | ${ultimate}\n${mode} | ultimate far side | over 2.5% | as shown: ${changes} changes, ${value} flashes/s, widest 1.0%, at []`;
const storm = (reduced, changes, ultimate, normal = '1.5') =>
  compare(landed('normal', normal, 8, ultimate), landed('reduced', reduced, changes, ultimate), STORM);

test("the Ultimate's accepted case passes with more changes than normal, up to ten", () => {
  const {problems, accepted} = storm('2.0', 10);
  assert.deepEqual(problems, []);
  assert.match(accepted.join(), /accepted, looked at/);
});

test("the Ultimate's accepted case fails past either bound", () => {
  assert.match(storm('2.5', 10).problems.join(), /beyond its exception/);
  assert.match(storm('2.0', 11).problems.join(), /beyond its exception/);
});

test("the Ultimate's exception fails once unneeded and covers no other", () => {
  assert.match(storm('1.5', 8).problems.join(), /no longer needed/);
  for (const other of ['Eye of the Storm by player 1', 'Five Finger Mountain by player 2']) {
    assert.equal(storm('2.0', 10, other).problems.length, 1);
  }
});

test('a line cut off or with a count that is no number fails', () => {
  const whole = [blow('normal', '1.0'), blow('reduced', '1.0')];
  for (const line of ['BLOW|reduced|Kick|far|p1', 'BLOW|reduced|Kick|far|p1|1.2|', blow('reduced', 'NaN'),
    blow('reduced', ''), blow('reduced', '-1'), row('reduced', 'beam', '1.2.3'),
    'reduced | beam | over 2.5% | as shown: 4 chan']) {
    const {problems} = compare(whole[0], `${whole[1]}\n${line}`);
    assert.notEqual(problems.length, 0, line);
  }
});

// flash_match.gd: the whole picture and the worst window.
const match = (whole, window) =>
  `over 2.5% of the picture, as shown: 9 opposing changes, most flashes in a second ${whole}, widest change 12.0%, next 2.40%\n`
  + `inside any one window of (17, 13), as shown: most flashes in a second ${window}`;
const held2 = (normal, reduced) => compare(match(...normal), match(...reduced)).problems;

test('a match is read for its worst window, on each side against its limit', () => {
  assert.equal(compare(match('2.0', '3.0'), match('1.0', '2.0')).cases, 2);
  assert.match(held2(['2.0', '3.5'], ['1.0', '2.0']).join(), /worst window counts 3.5, over 3/);
  assert.match(held2(['2.0', '3.0'], ['1.0', '3.0']).join(), /worst window counts 3, over 2.5/);
});

test('a reduced window above normal is a fault only if above the whole picture too', () => {
  assert.deepEqual(held2(['2.5', '2.0'], ['1.0', '2.5']), []);
  assert.match(held2(['1.5', '2.0'], ['1.0', '2.5']).join(), /worst window counts 2.5 with reduced/);
  assert.match(held2(['2.0', '2.0'], ['2.5', '2.0']).join(), /as shown counts 2.5 with reduced/);
});

test('a match log with a match line missing or a count cut off fails', () => {
  const [whole, window] = match('1.0', '1.0').split('\n');
  for (const log of [whole, window, `${whole}\n${window.slice(0, -3)}`, `${whole}\n${window.slice(0, -1)}`,
    `${whole.slice(0, whole.indexOf('1.0,') + 2)}\n${window}`]) {
    assert.notDeepEqual(compare(log, match('1.0', '1.0')).problems, []);
  }
});
