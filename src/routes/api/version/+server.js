import { json, VERSION } from '@sveltejs/kit';

/** @type {import('./$types').RequestHandler} */
export function GET({ url }) {
	return json({
		app: 'sveltekit',
		framework: 'SvelteKit',
		frameworkVersion: VERSION,
		svelteVersion: __SVELTE_VERSION__,
		adapter: '@sveltejs/adapter-node',
		runtime: 'Node.js',
		runtimeVersion: process.version,
		requestOrigin: url.origin
	});
}
