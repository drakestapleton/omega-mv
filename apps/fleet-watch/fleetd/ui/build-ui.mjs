import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';

mkdirSync('ui/dist', { recursive: true });
const tsSource = readFileSync('ui/src/app.ts', 'utf8');
const jsOut = stripTypeScriptTypes(tsSource, { mode: 'strip' });
writeFileSync('ui/dist/app.js', jsOut, 'utf8');
console.log(`[omega-fleet] built ui/dist/app.js (${jsOut.length} bytes, zero node_modules)`);
