import assert from 'node:assert/strict';
import test from 'node:test';
import { existsSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { lock, runBatches } from '../batches.mjs';

const folder = () => mkdtempSync(join(tmpdir(), 'batches-'));
// Each batch is a few words of JavaScript.
const jobs = batches => ({command: [process.execPath, '-e'], batches});
const quiet = {free: 0, say: () => {}};

test('a batch is done only on exit 0 with no script error, and is not run again', async () => {
  const out = folder();
  const count = join(out, 'count').replaceAll('\\', '/');
  const plan = jobs({
    good: [`require('fs').appendFileSync('${count}', 'x'); console.log('BLOW|a')`],
    failed: ['process.exit(1)'],
    broken: ["console.error('SCRIPT ERROR: no such move')"]
  });
  assert.deepEqual(await runBatches(plan, out, quiet), ['failed', 'broken']);
  assert.match(readFileSync(join(out, 'good.log'), 'utf8'), /^BLOW\|a/);
  assert.deepEqual(['good', 'failed', 'broken'].map(name => existsSync(join(out, name + '.done'))),
    [true, false, false]);
  await runBatches(plan, out, quiet);
  assert.equal(readFileSync(count, 'utf8'), 'x');
});

test('a batch over its time is not done', async () => {
  const out = folder();
  const plan = {...jobs({slow: ['setTimeout(() => {}, 20000)']}), timeout: 0.5};
  assert.deepEqual(await runBatches(plan, out, quiet), ['slow']);
});

test('a batch waits for free memory', async () => {
  const seen = [100, 100, 9000];
  const said = [];
  await runBatches(jobs({a: ['0']}), folder(),
    {free: 5120, wait: 1, available: () => seen.shift() ?? 9000, say: line => said.push(line)});
  assert.match(said[0], /waiting for 5120 MB/);
  assert.equal(seen.length, 0);
});

test('one run at a time: a live holder keeps the folder, a dead one does not', async () => {
  const out = folder();
  const release = lock(out);
  await assert.rejects(runBatches(jobs({a: ['0']}), out, quiet), /is held by process/);
  release();
  // Far above any process number a system gives out.
  writeFileSync(join(out, 'lock'), '999999999');
  assert.deepEqual(await runBatches(jobs({a: ['0']}), out, quiet), []);
  assert.equal(existsSync(join(out, 'lock')), false);
});

test('jobs with no batches or a name that is no file name are refused', async () => {
  for (const plan of [jobs({}), jobs({'../a': ['0']})]) {
    await assert.rejects(runBatches(plan, folder(), quiet), /need a command and batches/);
  }
});

test('a batch has its own variables and no other batch sees them', async () => {
  const out = folder();
  const say = 'console.log(process.env.MIRRORED ?? "none")';
  await runBatches(jobs({own: {args: [say], env: {MIRRORED: '1'}}, plain: [say]}), out, quiet);
  assert.deepEqual(['own', 'plain'].map(name => readFileSync(join(out, name + '.log'), 'utf8').trim()), ['1', 'none']);
});

test('a batch that outlived its run still holds the folder', async () => {
  const out = folder();
  // The run is gone, the program it started, here this test's own process, is not.
  writeFileSync(join(out, 'lock'), `999999999 ${process.pid}`);
  await assert.rejects(runBatches(jobs({a: ['0']}), out, quiet), /is held by process/);
});
