import assert from 'node:assert/strict';
import test from 'node:test';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { lock, runBatches } from '../batches.mjs';

const folder = () => mkdtempSync(join(tmpdir(), 'batches-'));
// Each batch is a few words of JavaScript.
const jobs = batches => ({command: [process.execPath, '-e'], batches});
const clean = () => ({commit: 'abc', changed: false});
const quiet = {free: 0, say: () => {}, game: clean};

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
    {game: clean, free: 5120, wait: 1, available: () => seen.shift() ?? 9000, say: line => said.push(line)});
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

test('a batch is done again when what is run differs, the tree has changes or the log is gone', async () => {
  const out = folder();
  const count = join(out, 'count').replaceAll('\\', '/');
  const plan = (word, env = {}) => jobs({a: {args: [`require('fs').appendFileSync('${count}', '${word}')`], env}});
  const run = async (word, {env, commit = 'abc', changed = false} = {}) => {
    const before = existsSync(count) ? readFileSync(count, 'utf8').length : 0;
    await runBatches(plan(word, env), out, {...quiet, game: () => ({commit, changed})});
    return readFileSync(count, 'utf8').length - before;
  };
  assert.deepEqual([await run('x'), await run('x'), await run('y'), await run('y', {env: {SEED: '7'}}),
    await run('y', {env: {SEED: '7'}, commit: 'def'})], [1, 0, 1, 1, 1]);
  const same = {env: {SEED: '7'}, commit: 'def'};
  assert.deepEqual([await run('y', {...same, changed: true}), await run('y', {...same, changed: true})], [1, 1]);
  assert.equal(await run('y', same), 1);
  rmSync(join(out, 'a.log'));
  assert.equal(await run('y', same), 1);
});

test('names that differ only in case are refused', async () => {
  await assert.rejects(runBatches(jobs({Fall: ['0'], fall: ['0']}), folder(), quiet), /differ only in case/);
});
