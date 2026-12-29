import assert from 'node:assert/strict';
import test from 'node:test';
import { missedSuites, problems, run } from '../process.mjs';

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
