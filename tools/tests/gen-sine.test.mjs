import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { renderTable, TABLE_PATH } from '../gen-sine.mjs';

test('the generator reproduces the committed sine table', () => {
  assert.equal(readFileSync(new URL('../../' + TABLE_PATH, import.meta.url), 'utf8'), renderTable());
});
