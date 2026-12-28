import assert from 'node:assert/strict';
import test from 'node:test';
import { checkFiles, checkSim, MAX_LINES } from '../check-source.mjs';

const sim = source => checkSim('godot/sim/x.gd', source);

test('rejects what the simulation must not use', () => {
  const bad = [
    'var a := 1.5', 'var a := 2.', 'var a := .5', 'var a := 1e3',
    'var a: float', 'var a: Vector2', 'var a := Vector3.ZERO', 'var a := PI',
    'var a := sin(1)', 'var a := cos(a)', 'var a := sqrt(4)', 'var a := atan2(1, 2)',
    'var a := Input.is_action_pressed("x")', 'var a := Time.get_ticks_msec()',
    'var a := OS.get_name()', 'var a := Engine.get_physics_frames()',
    'var f := FileAccess.open("x", 1)', 'var r := load("res://sim/y.gd")',
    'extends Node3D', 'class A extends Resource', 'var n := get_node("x")', 'var n := $Child',
    'randomize()', 'var a := randi() % 4', 'var a := rand_from_seed(1)', 'list.shuffle()',
    'const A := preload("res://view/main.gd")', 'extends "res://tests/check.gd"',
    'const A := preload(\n\t"res://view/main.gd"\n)', 'const A := preload(("res://view/main.gd"))',
    'class_name Bad extends Resource', 'var a := lerpf(0, 1, 1)', 'var a := absf(1)', 'var a := asinh(1)'
  ];
  for (const source of bad) assert.notDeepEqual(sim(source), [], source);
});

test('accepts exact code, comments and text', () => {
  const good = [
    'extends RefCounted', 'const T := preload("res://sim/sine_table.gd")', 'extends "res://sim/fx.gd"',
    'var a: int = 10_000 + 0x1E5', 'var v := Vector2i(1, 2)', 'var a := Fx.isqrt(4) + Fx.sine(1)',
    '# sin(1.5) and Time are fine in a comment', 'var s := "Input 1.5 sqrt()"', 'for i: int in range(3):',
    'return state.seed', 'var random := state.random', 'var h := fighters[0].health', 'var r := randomness.value',
    'const T := preload(\n\t"res://sim/fx.gd"\n)', 'class_name Good extends RefCounted'
  ];
  for (const source of good) assert.deepEqual(sim(source), [], source);
  assert.match(sim('var a := 1\nvar b := 1.5')[0], /x\.gd:2: float literal/);
});

test('rejects float built-ins, randomness in any use and hidden extends', () => {
  const names = ('round floor ceil roundi floori ceili snapped snappedi asinh acosh atanh inverse_lerp remap ' +
    'smoothstep ease wrapf clampf absf minf maxf signf move_toward rotate_toward angle_difference ' +
    'linear_to_db db_to_linear is_equal_approx is_zero_approx is_nan is_inf is_finite step_decimals').split(' ');
  for (const name of names) assert.notDeepEqual(sim(`var a := ${name}(1)`), [], name);
  const bad = [
    'var r: RandomNumberGenerator', 'var f := randf', 'var f := randi', 'var f := randomize',
    'list.sort_custom(randi_range)', 'var f := seed', 'class_name A; extends Node', 'var a := 1; extends Resource'
  ];
  for (const source of bad) assert.notDeepEqual(sim(source), [], source);
});

test('accepts our own helpers, integer built-ins and comments around preload', () => {
  const good = [
    'var a := Fx.round(1) + FX.floor(2)', 'var a := roundup(1) + my_ease(2)',
    'var a := wrapi(1, 0, 2) + clampi(1, 0, 2) + absi(1) + mini(1, 2) + maxi(1, 2) + signi(1) + posmod(1, 2)',
    'const T := preload( # the table\n\t"res://sim/fx.gd" # exact math\n)',
    'const T := preload("res://sim/fx.gd") # not preload("res://view/a.gd")',
    'var s := "a # b"; const T := preload("res://sim/fx.gd")'
  ];
  for (const source of good) assert.deepEqual(sim(source), [], source);
});

test('rejects engine lookups and color arrays', () => {
  for (const source of ['var a := ClassDB.class_exists("Node")', 'var a: PackedColorArray', 'var a := PackedColorArray()']) {
    assert.notDeepEqual(sim(source), [], source);
  }
});

test('reads backslash escapes inside triple-quoted strings', () => {
  // An escaped quote does not end the string, so what follows is still text.
  for (const q of ['"', "'"]) {
    const three = q.repeat(3);
    const text = `var s := ${three}a \\${three} Time sin(1) ${three}`;
    assert.deepEqual(sim(text), [], text);
    // An escaped backslash does not protect the closing quotes: code follows.
    const after = `var s := ${three}a \\\\${three}\nvar t := Time.get_ticks_msec()`;
    assert.match(sim(after)[0], /:2: engine service/, after);
  }
});

test('rejects powers, which go through decimals, and Color8', () => {
  for (const source of ['var a := b ** 2', 'a **= 2', 'var c := Color8(1, 2, 3)']) {
    assert.notDeepEqual(sim(source), [], source);
  }
  assert.deepEqual(sim('var a := b * b # a ** 2'), []);
});

test('follows a quoted string over a backslash and newline', () => {
  for (const q of ['"', "'"]) {
    for (const end of ['\n', '\r\n']) {
      const source = `var s := ${q}a \\${end}${q} + str(Time.get_ticks_msec()) + ${q}x${q}`;
      assert.match(sim(source).join(), /engine service/, JSON.stringify(source));
    }
  }
});

test('limits script length', () => {
  const lines = count => new Map([['tools/a.mjs', '//\n'.repeat(count)]]);
  assert.deepEqual(checkFiles(lines(MAX_LINES)), []);
  assert.match(checkFiles(lines(MAX_LINES + 1))[0], /301 lines/);
});

test('rejects private art and stray simulation files', () => {
  for (const path of ['godot/a.glb', 'b.FBX', 'c.blend', 'c.blend1', 'godot/sim/rules.json']) {
    assert.equal(checkFiles(new Map([[path, '']])).length, 1, path);
  }
});

test('rejects likely tokens', () => {
  // Assembled here so this file does not trip the check itself.
  const fakes = ['gh' + 'p_' + 'a'.repeat(36), 'github' + '_pat_' + 'b'.repeat(40), 'AK' + 'IA' + 'C'.repeat(16),
    'AI' + 'za' + 'd'.repeat(35), 'sk' + '-ant-' + 'e'.repeat(30), '-----BEGIN ' + 'RSA PRIVATE KEY-----'];
  for (const fake of fakes) assert.match(checkFiles(new Map([['notes.txt', fake]]))[0], /token/, fake.slice(0, 6));
});

test('refuses art, whatever it is called, and anything in the art folder', () => {
  const art = ['godot/art/fighters/a/fighter.json', 'godot/art/x.gdshader', 'godot/private/notes.txt',
    'godot/view/body.glb', 'a.gltf', 'a.GLB', 'a.bin', 'a.obj', 'a.fbx', 'a.blend', 'a.blend1', 'a.png',
    'a.jpg', 'a.jpeg', 'a.webp', 'a.tga', 'a.exr', 'a.hdr', 'a.bmp', 'a.ktx', 'a.ktx2', 'a.dds'];
  for (const path of art) assert.equal(checkFiles(new Map([[path, '']])).length, 1, path);
  // A binary model under another name is still a model.
  assert.equal(checkFiles(new Map([['godot/view/body.dat', 'glTF\u0002\u0000']])).length, 1);
  assert.deepEqual(checkFiles(new Map([['godot/view/model/retarget.gd', 'extends RefCounted\n']])), []);
});
