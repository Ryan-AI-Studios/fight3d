import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import test from 'node:test';
import { install } from '../install-hooks.mjs';

test('a push with art in any commit is refused, others go through', () => {
  const folder = mkdtempSync(join(tmpdir(), 'hook-'));
  const work = join(folder, 'work');
  const git = (...args) => execFileSync('git', ['-C', work, '-c', 'user.name=t', '-c', 'user.email=t@t.invalid', ...args],
    {encoding: 'utf8', stdio: 'pipe'});
  const commit = (path, text) => {
    mkdirSync(dirname(join(work, path)), {recursive: true});
    writeFileSync(join(work, path), text);
    git('add', '-f', path);
    git('commit', '-qm', path);
  };
  const push = branch => spawnSync('git', ['-C', work, 'push', '-q', 'origin', branch], {encoding: 'utf8'});
  try {
    execFileSync('git', ['init', '-q', '--bare', join(folder, 'far.git')]);
    execFileSync('git', ['init', '-q', '-b', 'main', work]);
    git('remote', 'add', 'origin', join(folder, 'far.git'));
    install(work);
    commit('a.txt', 'plain');
    assert.equal(push('main').status, 0, 'plain files go through');
    for (const [name, path, text] of [['folder', 'godot/art/x.json', '{}'], ['type', 'view/body.glb', 'x'],
      ['renamed', 'view/body.dat', 'glTF' + 'x'.repeat(2000)],
      ['small', 'view/tiny.dat', 'glTF' + 'x'.repeat(20)]]) {
      git('switch', '-q', '-c', name, 'main');
      commit(path, text);
      // Removing it again does not take it out of the history.
      git('rm', '-q', path);
      git('commit', '-qm', 'removed');
      const refused = push(name);
      assert.notEqual(refused.status, 0, name);
      assert.match(refused.stderr, /Push refused/, name);
    }
  } finally {
    rmSync(folder, {recursive: true, force: true});
  }
});
