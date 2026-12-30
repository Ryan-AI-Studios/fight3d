// The two tables: which number each column holds, the rows made from the game's
// data, and what an edited table changes. The JSON files stay the only source.

export const FIGHTERS = ['itsuki', 'shihou'];

const WORDS = ['knockdown', 'launch', 'push_back', 'runs_past', 'heavy'];
// The whole number a cell holds, however the spreadsheet dressed it. Where cells
// are parted by semicolons, a comma or full stop may mean either thing.
function written(text, separator) {
  if (separator === ';') {
    if (/[.,]/.test(text)) return {problem: `"${text}": write the number without a comma or full stop`};
  } else if (/^[+-]?\d{1,3}(,\d{3})+(\.0+)?$/.test(text)) text = text.replaceAll(',', '');
  if (!/^[+-]?\d{1,7}(\.0+)?$/.test(text)) return {problem: `"${text}" is not a whole number`};
  return {number: parseInt(text, 10)};
}
const whole = (least, shift = 0) => ({
  show: value => String(value - shift),
  read: (text, separator) => {
    const {number, problem} = written(text, separator);
    if (problem) return {problem};
    if (number < least) return {problem: `it must be at least ${least}`};
    return {value: number + shift};
  }
});
const health = {
  show: String,
  read: (text, separator) => {
    const read = whole(100).read(text, separator);
    return read.value > 5000 ? {problem: 'it must be at most 5000'} : read;
  }
};
const percent = {
  show: String,
  read: (text, separator) => {
    const read = whole(50).read(text, separator);
    return read.value > 200 ? {problem: 'it must be at most 200'} : read;
  }
};
const advantage = words => ({
  show: String,
  read: (text, separator) => {
    if (words && WORDS.includes(text.toLowerCase())) return {value: text.toLowerCase()};
    const read = whole(-9999).read(text, separator);
    if (read.problem && words) return {problem: `"${text}" is not a number or one of ${WORDS.join(', ')}`};
    return read;
  }
});

// [heading, field in the JSON file, how a cell is written and read]. "Before it
// hits" is one less than start, which is the first frame that can hit.
export const TABLES = {
  'fighters.csv': {
    keys: ['Fighter'],
    columns: [['Health', 'health', health], ['Damage %', 'damage_percent', percent],
      ['Walk %', 'walk_percent', percent], ['Dash %', 'dash_percent', percent],
      ['Run %', 'run_percent', percent], ['Jump height %', 'jump_height_percent', percent],
      ['Jump length %', 'jump_length_percent', percent]]
  },
  'moves.csv': {
    keys: ['Fighter', 'Move'],
    fixed: ['How to press it'],
    columns: [['Frames before it hits', 'start', whole(0, 1)], ['Frames it can hit', 'live', whole(1)],
      ['Frames after', 'rest', whole(0)], ['Damage', 'damage', whole(0)], ['Reach (cm)', 'reach_cm', whole(1)],
      ['Advantage if blocked', 'on_block', advantage(false)], ['Advantage if it hits', 'on_hit', advantage(true)]]
  }
};

export const headings = table => [...table.keys, ...table.fixed ?? [], ...table.columns.map(column => column[0])];

// files: {'fighters/itsuki': parsed, 'moves/itsuki': parsed, ...}. Each row says
// which file and where in it its numbers are.
export function rows(name, files) {
  return FIGHTERS.flatMap(who => {
    const fighter = files['fighters/' + who].name;
    if (name === 'fighters.csv') {
      return [{names: [fighter], fixed: [], file: 'fighters/' + who, path: '', data: files['fighters/' + who]}];
    }
    return files['moves/' + who].moves.map((move, i) => ({names: [fighter, move.name], fixed: [move.input],
      file: 'moves/' + who, path: `moves/${i}/`, data: move}));
  });
}

export function cells(name, row) {
  const table = TABLES[name];
  return [...row.names, ...row.fixed, ...table.columns.map(([, field, kind]) => kind.show(row.data[field]))];
}

// Returns {changes, problems}. sent is the rows as last written for the owner: a
// cell left as it was then changes nothing, even if the game's number has since.
export function compare(name, files, parsed, sent) {
  const table = TABLES[name];
  const changes = [], problems = [];
  const head = (parsed[0] ?? []).map(cell => cell.trim().toLowerCase());
  const place = new Map(headings(table).map(heading => [heading, head.indexOf(heading.toLowerCase())]));
  const lost = [...place].filter(([, at]) => at < 0).map(([heading]) => heading);
  if (lost.length) return {changes, problems: [`${name}: the column "${lost[0]}" is missing`]};
  const twice = [...place.keys()].find(heading => head.filter(cell => cell === heading.toLowerCase()).length > 1);
  if (twice) return {changes, problems: [`${name}: the column "${twice}" is there twice; keep one`]};
  const wanted = new Map(rows(name, files).map(row => [row.names.join(', '), row]));
  const seen = new Map();
  parsed.slice(1).forEach((line, i) => {
    if (line.every(cell => cell.trim() === '')) return;
    const at = heading => (line[place.get(heading)] ?? '').trim();
    const key = table.keys.map(at).join(', ');
    const where = `${name}, row ${i + 2} (${key})`;
    const row = wanted.get(key);
    if (!row) return problems.push(`${where}: the game has no such ${table.keys.at(-1).toLowerCase()}`);
    if (seen.has(key)) return problems.push(`${where}: this is also row ${seen.get(key)}; keep one`);
    seen.set(key, i + 2);
    (table.fixed ?? []).forEach((heading, j) => {
      if (at(heading) !== row.fixed[j]) problems.push(`${where}, column "${heading}": this cannot be changed here`);
    });
    const before = sent?.find(each => table.keys.every((_, j) => each[j] === row.names[j]));
    table.columns.forEach(([heading, field, kind], j) => {
      const text = at(heading);
      const was = before?.[table.keys.length + (table.fixed?.length ?? 0) + j];
      if (before && text === was) return;
      const read = kind.read(text, parsed.separator);
      // Excel rewrites cells it was not asked to: "1,000", "1000.0", "Knockdown".
      // A table written before this column was there has nothing to compare with.
      if (was !== undefined && !read.problem && read.value === kind.read(was, ',').value) return;
      if (read.problem) return problems.push(`${where}, column "${heading}": ${read.problem}`);
      if (read.value !== row.data[field]) {
        changes.push({table: name, where, heading, field, key, file: row.file, path: row.path + field,
          value: read.value, old: row.data[field], said: `${key}: ${heading.toLowerCase()} ${kind.show(row.data[field])} to ${kind.show(read.value)}`});
      }
    });
  });
  for (const key of wanted.keys()) {
    if (!seen.has(key)) problems.push(`${name}: the row for ${key} is missing`);
  }
  return {changes, problems};
}
