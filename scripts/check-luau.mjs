import { readdirSync, readFileSync } from 'node:fs';
import { LuauState } from 'luau-web';

const src = new URL('../src/', import.meta.url);
const files = readdirSync(src, { recursive: true, withFileTypes: true })
    .filter(file => file.isFile() && file.name.endsWith('.luau'))
    .map(file => `${file.parentPath}/${file.name}`)
    .sort();
if (!files.length) throw new Error('No Luau sources found');

const vm = await LuauState.createAsync();
try {
    for (const file of files) {
        const result = vm.loadstring(readFileSync(file, 'utf8'), file);
        if (typeof result === 'string') {
            console.error(result);
            process.exitCode = 1;
        }
    }
    if (!process.exitCode) console.log(`Compiled ${files.length} Luau sources.`);
} finally {
    vm.destroy();
}
