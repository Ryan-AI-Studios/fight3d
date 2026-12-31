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
    assert.deepEqual(compare(normal, reduced), {cases: 1, problems: []});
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
  assert.deepEqual([...counts(text).found], [['a', 1]]);
});
