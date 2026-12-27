'use strict';
const path = require('node:path');
const fs = require('node:fs');
const {spawnSync} = require('node:child_process');
const cwd = path.join(process.cwd(),'functions');
const manifest = path.join(cwd,'package.json');
if (!fs.existsSync(manifest)) {
  console.error('Falta functions/package.json en Nutri-Dodo-QA. Conservar la carpeta y los secretos.');
  process.exit(2);
}
const npm = process.argv[2];
for (const args of [['install','--ignore-scripts','--no-audit','--no-fund'],['test']]) {
  console.log('Nutri TEST | npm '+args[0]+' en '+cwd);
  const r=spawnSync(process.execPath,[npm,...args],{cwd,stdio:'inherit',shell:false});
  if (r.error) console.error(r.error.message);
  if (r.status !== 0) process.exit(r.status ?? 1);
}
