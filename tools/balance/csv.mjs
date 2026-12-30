// CSV as a spreadsheet writes it: quotes, a byte order mark, any line ends, and
// commas, semicolons or tabs between the cells.

export function decode(bytes) {
  if (bytes[0] === 0xff && bytes[1] === 0xfe) return bytes.toString('utf16le', 2);
  return bytes.toString('utf8').replace(/^\uFEFF/, '');
}

export function parse(text) {
  const first = text.split(/\r?\n/, 1)[0];
  const separator = [',', ';', '\t']
    .reduce((best, each) => first.split(each).length > first.split(best).length ? each : best);
  const rows = [];
  let row = [], cell = '', quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c !== '"') cell += c;
      else if (text[i + 1] === '"') { cell += '"'; i++; }
      else quoted = false;
    } else if (c === '"' && cell === '') quoted = true;
    else if (c === separator) { row.push(cell); cell = ''; }
    else if (c === '\n' || c === '\r') {
      if (c === '\r' && text[i + 1] === '\n') i++;
      rows.push([...row, cell]);
      row = [];
      cell = '';
    } else cell += c;
  }
  if (quoted) throw Error('a quotation mark (") is opened and never closed');
  if (cell !== '' || row.length) rows.push([...row, cell]);
  rows.separator = separator;
  return rows;
}

// With the byte order mark, by which Excel knows the file is UTF-8.
export function write(rows) {
  const cell = value => /[",;\t\r\n]/.test(value) ? `"${String(value).replaceAll('"', '""')}"` : String(value);
  return '\uFEFF' + rows.map(row => row.map(cell).join(',') + '\r\n').join('');
}
