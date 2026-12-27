// Runs child processes and judges Godot output.
import { execFileSync, spawn } from 'node:child_process';

// Godot's console program starts the real editor as a child, so stop the whole tree.
function stop(child) {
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

// Godot can report a script error and still exit with 0, so read what it printed.
export function problems({code, timedOut, output}, required) {
  const lines = output.replace(/\x1b\[[0-9;]*m/g, '').split(/\r?\n/);
  const found = lines.filter(line => /^\s*(?:USER )?(?:SCRIPT |SHADER )?ERROR:/.test(line));
  if (required && !lines.some(line => required.test(line))) found.push('Missing result line ' + required);
  if (timedOut) found.push('Timed out');
  else if (code !== 0) found.push('Exit code ' + code);
  return found;
}
