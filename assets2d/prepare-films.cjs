'use strict';
// These parts are the bytes of the two MP4s in order, not new encodings.
// Hvigor evaluates this before collecting rawfile resources. No download or
// optional rendering dependency is needed in a fresh checkout.
const fs = require('node:fs');
const path = require('node:path');
const { createHash } = require('node:crypto');

const pieces = path.join(__dirname, 'film');
const raw = path.resolve(__dirname, '../entry/src/main/resources/rawfile');
const names = ['opening.mp4', 'opening_wide.mp4'];
const sha = data => createHash('sha256').update(data).digest('hex');

function prepareFilms() {
  const manifest = JSON.parse(fs.readFileSync(path.join(pieces, 'manifest.json'), 'utf8'));
  for (const file of names) {
    const item = manifest.find(row => row.file === file);
    if (!item) throw new Error('Missing film manifest entry for ' + file);
    const target = path.join(raw, file);
    if (fs.existsSync(target)) {
      if (sha(fs.readFileSync(target)) !== item.sha256) {
        throw new Error('Local ' + file + ' differs from the release. Back it up and move it out of rawfile to restore the release.');
      }
      continue;
    }
    const buffers = item.parts.map((name, i) => {
      if (name !== file + '.' + String(i + 1).padStart(2, '0') + '.part') {
        throw new Error('Unexpected film part name or sequence: ' + name);
      }
      return fs.readFileSync(path.join(pieces, name));
    });
    const movie = Buffer.concat(buffers);
    if (movie.length !== item.bytes || sha(movie) !== item.sha256) {
      throw new Error('Corrupt film data for ' + file + '. Restore assets2d/film before building.');
    }
    const temporary = target + '.' + process.pid + '.tmp';
    fs.writeFileSync(temporary, movie);
    fs.renameSync(temporary, target);
    console.log('Restored ' + file + ' (SHA-256 verified)');
  }
}

module.exports = { prepareFilms };
if (require.main === module) prepareFilms();
