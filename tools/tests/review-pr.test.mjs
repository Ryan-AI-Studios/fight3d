import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { main, parseArgs, reviewable, splitDiffs, validateMetadata, failureText, REPO, onlyAnId } from '../review-pr.mjs';

const HEAD = 'a'.repeat(40);
const metadata = {
  url: `https://github.com/${REPO}/pull/1`, headRefOid: HEAD, baseRefOid: 'b'.repeat(40),
  isCrossRepository: false, headRepository: { name: 'fight3d' }, headRepositoryOwner: { login: 'Ryan-AI-Studios' }
};
const usage = left => `Gemini Models\tWeekly Limit Remaining\t${left}%\nGemini Models\tFive Hour Limit Remaining\t50%\n`;
const failure = () => Object.assign(Error('boom'), { status: 1 });

// Stands in for gh, git, agy and opencode, and records which reviewer got a prompt.
function fake({ diffs = { 'tools/a.mjs': '+one\n' }, quota = 80, agy = 'fine', ollama = 'fine', go = 'fine' } = {}) {
  const asked = [];
  const answer = (who, value, prompt) => {
    asked.push(who);
    const reply = typeof value === 'function' ? value(prompt) : value;
    if (reply instanceof Error) throw reply;
    return reply;
  };
  const execute = (bin, args) => {
    if (bin === 'gh') return JSON.stringify(args[0] === 'repo' ? { nameWithOwner: REPO, isPrivate: false } : metadata);
    if (bin === 'git') {
      if (args.includes('--name-only')) return Object.keys(diffs).join('\0') + '\0';
      if (args.includes('--unified=4')) return diffs[args.at(-1).replace(':(literal)', '')];
      return args.includes('merge-base') ? 'c'.repeat(40) : '';
    }
    if (bin === 'agy') return args[0] === 'usage' ? usage(quota) : answer('agy', agy, args.at(-1));
    if (args.includes('models')) return 'ollama-cloud/deepseek-v4.1-flash:1214\nopencode-go/deepseek-v4.1-flash\n';
    const ollamaModel = args.includes('ollama-cloud/deepseek-v4.1-flash:1214');
    return answer(ollamaModel ? 'ollama' : 'go', ollamaModel ? ollama : go, args.at(-1));
  };
  return { execute, asked };
}

function review(t, options, argv = ['1']) {
  const out = mkdtempSync(join(tmpdir(), 'review-test-'));
  t.after(() => rmSync(out, { recursive: true, force: true }));
  const { execute, asked } = fake(options);
  const said = [];
  let result, error;
  try { result = main(argv, { execute, out, say: line => said.push(line) }); }
  catch (caught) { error = caught; }
  return { result, error, asked, text: said.join('\n') };
}

test('reviewers are tried in order, only when the one before is unavailable', t => {
  assert.deepEqual(review(t).asked, ['agy']);
  assert.deepEqual(review(t, { quota: 0 }).asked, ['ollama']);
  assert.deepEqual(review(t, { agy: failure() }).asked, ['agy', 'ollama']);
  const last = review(t, { quota: 0, ollama: failure() });
  assert.deepEqual(last.asked, ['ollama', 'go']);
  assert.match(readFileSync(last.result.file, 'utf8'), /Reviewer: OpenCode opencode-go/);
  const none = review(t, { agy: '', ollama: failure(), go: failure() });
  assert.deepEqual(none.asked, ['agy', 'ollama', 'go']);
  assert.match(none.error.message, /No reviewer answered/);
  assert.match(none.text, /PARTIAL/);
});

test('a large diff is split by file, and an exhausted reviewer is not asked again', t => {
  const diffs = Object.fromEntries(['a', 'b', 'c'].map(name => [`tools/${name}.mjs`, '+x\n'.repeat(3500)]));
  let calls = 0;
  const run = review(t, { diffs, agy: () => ++calls === 1 ? 'fine' : failure() });
  assert.equal(run.result.parts.length, 3);
  assert.deepEqual(run.asked, ['agy', 'agy', 'ollama', 'ollama']);
  assert.match(run.text, /Coverage: every changed file/);
});

test('a file larger than one prompt and a binary make the coverage partial', t => {
  const run = review(t, { diffs: { 'tools/a.mjs': '+one\n', 'tools/big.mjs': '+x\n'.repeat(20000), 'art.png': '' } });
  assert.equal(run.result.parts.length, 1);
  assert.match(run.text, /PARTIAL.*art\.png.*tools\/big\.mjs/);
});

test('a file list that leaves no room for a diff fails clearly, before any reviewer', t => {
  const diffs = Object.fromEntries(Array.from({ length: 900 }, (_, i) => [`tools/some_longer_name_${i}.mjs`, '+x\n']));
  const run = review(t, { diffs });
  assert.match(run.error.message, /900 changed files leave no room/);
  assert.deepEqual(run.asked, []);
});

test('a child process failure never shows its message, which holds the prompt', () => {
  for (const extra of [{ status: null, signal: 'SIGKILL' }, { status: null, signal: 'SIGTERM', code: 'ETIMEDOUT' },
    { status: 1 }, { code: 'ENOBUFS' }]) {
    const text = failureText(Object.assign(Error('Command failed: agy --print SECRET-DIFF'), extra));
    assert.doesNotMatch(text, /SECRET-DIFF/);
    assert.match(text, /Nothing was posted/);
  }
  assert.equal(failureText(Error('Expected the public repository.')), 'Expected the public repository.');
});

test('a failed command is reported without its command line', t => {
  const killed = Object.assign(Error('Command failed: agy --print SECRET-DIFF'), { status: null, signal: 'SIGKILL' });
  const run = review(t, { agy: killed });
  assert.match(run.text, /command failed \(SIGKILL\)/);
  assert.doesNotMatch(run.text, /SECRET-DIFF/);
});

test('credentials stop the review before any reviewer is contacted', t => {
  const token = 'gh' + 'p_' + 'a'.repeat(36);
  for (const diffs of [{ 'tools/a.mjs': '+one\n', 'tools/b.mjs': `+${token}\n` }, { 'tools/.env': '+A=1\n' },
    { 'godot/secret.json': '+{}\n' }]) {
    const run = review(t, { diffs });
    assert.match(run.error.message, /Refusing/);
    assert.ok(!run.error.message.includes(token) && !run.text.includes(token));
    assert.deepEqual(run.asked, []);
  }
});

test('a dry run asks nobody and saves nothing', t => {
  const run = review(t, {}, ['1', '--dry-run']);
  assert.deepEqual(run.asked, []);
  assert.equal(run.result.file, undefined);
});

test('inputs are validated', () => {
  assert.throws(() => parseArgs(['abc']));
  assert.throws(() => parseArgs(['1', '--post']));
  assert.throws(() => validateMetadata({ nameWithOwner: REPO, isPrivate: false }, { ...metadata, isCrossRepository: true }, '1'));
  assert.equal(reviewable('.github/workflows/verify.yml'), true);
  assert.equal(reviewable('LICENSE'), false);
  assert.deepEqual(splitDiffs([], 10), { parts: [], tooLarge: [] });
});

// A diff as git writes it for a new file of these lines.
const newFile = (...lines) => 'diff --git a/x b/x\nnew file mode 100644\nindex 0000000..1111111\n' +
  `--- /dev/null\n+++ b/x\n@@ -0,0 +1${lines.length > 1 ? `,${lines.length}` : ''} @@\n` +
  lines.map(line => `+${line}\n`).join('');

test('shaders are sent, and ID files are covered by rule and named in the output', t => {
  const diffs = { 'godot/a.gdshader': '+void fragment() {}\n', 'godot/b.gdshaderinc': '+float x;\n',
    'godot/a.gdshader.uid': newFile('uid://abc123'), 'godot/odd.uid': newFile('uid://abc', 'more') };
  let sent = '';
  const run = review(t, { diffs, agy: prompt => { sent += prompt; return 'fine'; } });
  assert.deepEqual(run.result.parts.flatMap(part => part.paths),
    ['godot/a.gdshader', 'godot/b.gdshaderinc', 'godot/odd.uid']);
  assert.ok(!sent.includes('a.gdshader.uid'));
  assert.match(run.text, /Coverage: every changed file\. Covered by rule.*godot\/a\.gdshader\.uid/);
  assert.match(readFileSync(run.result.file, 'utf8'), /Covered by rule.*a\.gdshader\.uid/);
  assert.match(review(t, { diffs }, ['1', '--dry-run']).text, /sent or is covered by rule/);
});

test('a deleted or changed ID file is sent', t => {
  const diffs = { 'godot/gone.gd.uid': '--- a/godot/gone.gd.uid\n+++ /dev/null\n-uid://abc\n',
    'godot/moved.gd.uid': '--- a/godot/moved.gd.uid\n+++ b/godot/moved.gd.uid\n-uid://old\n+uid://new\n',
    'godot/new.gd.uid': newFile('uid://abc') };
  const run = review(t, { diffs });
  assert.deepEqual(run.result.parts.flatMap(part => part.paths), ['godot/gone.gd.uid', 'godot/moved.gd.uid']);
});

test('only a new file with exactly one ID is covered by rule', () => {
  assert.equal(onlyAnId('a.uid', newFile('uid://abc')), true);
  assert.equal(onlyAnId('a.uid', newFile('uid://abc') + '\\ No newline at end of file\n'), true);
  for (const lines of [['uid://abc', 'uid://def'], ['uid://abc', '++ more'], ['text']])
    assert.equal(onlyAnId('a.uid', newFile(...lines)), false, lines.join());
  for (const mode of ['100755', '120000'])
    assert.equal(onlyAnId('a.uid', newFile('uid://abc').replace('100644', mode)), false, mode);
  assert.equal(onlyAnId('a.uid', newFile('uid://abc') + '\\ more\n'), false);
  const appended = '--- a/a.uid\n+++ b/a.uid\n@@ -1 +1,2 @@\n uid://old\n+uid://new\n';
  assert.equal(onlyAnId('a.uid', appended), false);
});

test('command files are sent', () => {
  for (const path of ['Play.cmd', 'Play-DirectInput.cmd', 'tools/run.cmd']) assert.equal(reviewable(path), true);
  assert.equal(reviewable('elsewhere/run.cmd'), false);
});
