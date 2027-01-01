// Runs child processes and judges Godot output.
import { execFileSync, spawn } from 'node:child_process';

// Godot's console program starts the real editor as a child, so stop the whole tree.
export function stop(child) {
  if (process.platform !== 'win32') return child.kill('SIGKILL');
  try { execFileSync('taskkill', ['/pid', String(child.pid), '/t', '/f'], {stdio: 'ignore'}); }
  catch { child.kill(); }
}

export function run(bin, args, {cwd, env = process.env, timeout = 180000} = {}) {
  return new Promise((done, fail) => {
    const child = spawn(bin, args, {cwd, env, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe']});
    const chunks = [];
    let timedOut = false;
    child.stdout.on('data', chunk => chunks.push(chunk));
    child.stderr.on('data', chunk => chunks.push(chunk));
    const timer = setTimeout(() => {
      timedOut = true;
      stop(child);
      // A surviving grandchild must not hold the pipes, and this promise, open.
      child.stdout.destroy();
      child.stderr.destroy();
    }, timeout);
    child.on('error', error => { clearTimeout(timer); fail(error); });
    child.on('close', code => {
      clearTimeout(timer);
      done({code, timedOut, output: Buffer.concat(chunks).toString('utf8')});
    });
  });
}

// The parts of the test run must add up to every suite, each part being "Suites: 3 of 12".
export function missedSuites(outputs) {
  const said = outputs.map(output => /^Suites: (\d+) of (\d+)\r?$/m.exec(output));
  if (said.includes(null)) return 'A part did not say how many suites it ran';
  const ran = said.reduce((sum, match) => sum + Number(match[1]), 0);
  if (said.every(match => Number(match[2]) === ran)) return null;
  return `The parts ran ${ran} suites of ${said.map(match => match[2]).join(', ')}`;
}

// The kinds of reason a suite may give for not checking something, said as
// "SKIPPED [kind] suite: why" (godot/tests/check.gd). "art" is missing models or
// art, which fails where the art is here; the others are only reported.
const SKIPS = ['art', 'screen', 'system'];

export function skipped(outputs, artHere) {
  const report = [];
  const failures = [];
  for (const line of outputs.flatMap(output => output.split(/\r?\n/))) {
    if (!line.startsWith('SKIP')) continue;
    const said = /^SKIPPED \[(\w+)\] (\S+): (.+)$/.exec(line);
    if (!said || !SKIPS.includes(said[1])) {
      failures.push('A skip not said in the agreed way: ' + line);
      continue;
    }
    report.push(line);
    if (said[1] === 'art' && artHere) failures.push('Skipped although the art is here: ' + line);
  }
  return {report, failures};
}

// Godot can report a script error and still exit with 0, so read what it printed.
export function problems({code, timedOut, output}, required) {
  const lines = output.replace(/\x1b\[[0-9;]*m/g, '').split(/\r?\n/);
  const found = lines.filter(line => /^\s*(?:USER )?(?:SCRIPT |SHADER )?ERROR:/.test(line));
  if (required && !lines.some(line => required.test(line))) found.push('Missing result line ' + required);
  if (timedOut) found.push('Timed out');
  else if (code !== 0) found.push('Exit code ' + code);
  return found;
}
