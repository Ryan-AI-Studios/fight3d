import assert from 'node:assert/strict';
import test from 'node:test';
import { placed } from '../balance/check.mjs';

test('a refusal is placed on the whole name, not on one inside it', () => {
  const change = (name, field, heading) => ({key: 'Shihou, ' + name, field, heading, where: 'row of ' + name,
    file: 'moves/shihou'});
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

test('a move both fighters have is blamed on the one whose file is named', () => {
  const change = who => ({key: who + ', Air Kick', file: 'moves/' + who.toLowerCase(), field: 'rest',
    heading: 'Frames after', where: 'row of ' + who});
  const both = [change('Itsuki'), change('Shihou')];
  const reason = 'Air Kick: rest must not be negative';
  assert.match(placed('C:/x/moves/shihou.json: ' + reason, both), /^row of Shihou/);
  assert.match(placed('moves/itsuki.json: ' + reason, both), /^row of Itsuki/);
  assert.match(placed('moves/shihou.json: ' + reason, [change('Itsuki')]), /^The game would not take/);
});
