import assert from 'node:assert/strict';
import test from 'node:test';
import { missedSuites, problems, run, skipped } from '../process.mjs';

const result = (output, code = 0) => ({code, timedOut: false, output});
const passed = /^Checks: [1-9]\d*, failures: 0$/;

test('a clean run with its result line passes, also with Windows line ends', () => {
  assert.deepEqual(problems(result('Godot\r\nChecks: 3, failures: 0\r\n'), passed), []);
});

test('errors and missing results fail even with exit code 0', () => {
  for (const line of ['SCRIPT ERROR: Parse Error', 'ERROR: broken', '\x1b[1;31mERROR:\x1b[0m broken', 'USER ERROR: x']) {
    assert.equal(problems(result(`Checks: 3, failures: 0\n${line}`), passed).length, 1, line);
  }
  for (const output of ['', 'Checks: 0, failures: 0', 'Checks: 3, failures: 1']) {
    assert.equal(problems(result(output), passed).length, 1, output);
  }
  assert.equal(problems(result('Checks: 3, failures: 0', 1), passed).length, 1);
});

test('the parts of the test run must add up to every suite', () => {
  assert.equal(missedSuites(['x\nSuites: 2 of 3\r\ny', 'Suites: 1 of 3\n']), null);
  for (const outputs of [['Suites: 2 of 3'], ['Suites: 2 of 3', ''], ['Suites: 2 of 3', 'Suites: 1 of 4'],
    ['Suites: 2 of 3', 'Suites: 2 of 3']]) {
    assert.notEqual(missedSuites(outputs), null, outputs.join());
  }
});

test('a process that runs too long is stopped', async () => {
  const slow = await run(process.execPath, ['-e', 'setTimeout(() => {}, 60000)'], {timeout: 300});
  assert.equal(slow.timedOut, true);
  assert.match(problems(slow).join(), /Timed out/);
});

test('a skip for want of art fails only where the art is here', () => {
  const art = 'SKIPPED [art] a_suite.gd: no art';
  const screen = 'SKIPPED [screen] b_suite.gd: no screen';
  const outputs = [`x\r\n${art}\r\ny`, `${screen}\nSKIPPED [system] c_suite.gd: other system\n`];
  assert.equal(skipped(outputs, false).report.length, 3);
  assert.deepEqual(skipped(outputs, false).failures, []);
  assert.deepEqual(skipped(outputs, true).failures, ['Skipped although the art is here: ' + art]);
});

test('a skip said any other way always fails', () => {
  for (const line of ['SKIPPED [models] a_suite.gd: off', 'SKIPPED a_suite.gd: no art', 'SKIP: no art']) {
    assert.equal(skipped([line], false).failures.length, 1, line);
  }
});
