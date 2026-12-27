'use strict';
const {spawnSync} = require('node:child_process');
const python = process.env.NUTRI_TEST_PYTHON;
const args = ['-I', process.env.NUTRI_TEST_SERVER, '--dodo-test'];
if (python === 'py') args.unshift('-3');
const r = spawnSync(python,args,{stdio:'inherit',shell:false});
if (r.error) console.error(r.error.message);
process.exitCode = r.status ?? 1;
