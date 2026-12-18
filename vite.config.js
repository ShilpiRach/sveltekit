import { readFileSync } from 'node:fs';
import adapter from '@sveltejs/adapter-node';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig } from 'vite';

const svelteVersion = JSON.parse(
	readFileSync(new URL('./node_modules/svelte/package.json', import.meta.url), 'utf8')
).version;

export default defineConfig({
	define: {
		__SVELTE_VERSION__: JSON.stringify(svelteVersion)
	},
	plugins: [
		sveltekit({
			adapter: adapter()
		})
	]
});
