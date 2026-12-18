import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { createServer } from 'node:net';
import { after, before, describe, test } from 'node:test';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const publicHost = 'sample.builder.example';
const publicOrigin = `https://${publicHost}`;

function freePort() {
	return new Promise((resolve, reject) => {
		const server = createServer();
		server.listen(0, '127.0.0.1', () => {
			const { port } = server.address();
			server.close(() => resolve(port));
		});
		server.on('error', reject);
	});
}

async function startServer(extraEnv) {
	const port = await freePort();
	const child = spawn(process.execPath, ['build'], {
		cwd: root,
		env: { ...process.env, HOST: '127.0.0.1', PORT: String(port), ...extraEnv },
		stdio: ['ignore', 'pipe', 'pipe']
	});
	await new Promise((resolve, reject) => {
		child.once('exit', (code) => reject(new Error(`server exited early with ${code}`)));
		child.stdout.on('data', (chunk) => {
			if (chunk.toString().includes('Listening on')) resolve();
		});
	});
	return { base: `http://127.0.0.1:${port}`, child };
}

// Headers the App Service Builder proxy chain sends: internal Host, public host only in X-Forwarded-Host.
const proxied = {
	'x-forwarded-host': publicHost,
	'x-forwarded-proto': 'https'
};

function postForm(base, headers, name = 'Builder') {
	return fetch(`${base}/form`, {
		method: 'POST',
		headers: { 'content-type': 'application/x-www-form-urlencoded', ...headers },
		body: new URLSearchParams({ name })
	});
}

before(() => {
	assert.ok(existsSync(new URL('../build/index.js', import.meta.url)), 'run `npm run build` first');
});

describe('Builder start command environment', () => {
	let server;
	before(async () => {
		server = await startServer({
			PROTOCOL_HEADER: 'x-forwarded-proto',
			HOST_HEADER: 'x-forwarded-host'
		});
	});
	after(() => server.child.kill());

	test('health and version endpoints', async () => {
		const health = await fetch(`${server.base}/api/health`);
		assert.equal(health.status, 200);
		assert.equal((await health.json()).status, 'ok');

		const version = await (await fetch(`${server.base}/api/version`, { headers: proxied })).json();
		assert.equal(version.app, 'sveltekit');
		assert.equal(version.requestOrigin, publicOrigin);
	});

	test('unknown product is a real 404 with the custom error page', async () => {
		const response = await fetch(`${server.base}/products/unknown`);
		assert.equal(response.status, 404);
		assert.match(await response.text(), /SvelteKit page not found/);
	});

	test('handle hook adds header and redirects /legacy', async () => {
		const check = await fetch(`${server.base}/middleware-check`);
		assert.equal(check.headers.get('x-builder-apps-proxy'), 'active');

		const legacy = await fetch(`${server.base}/legacy`, { redirect: 'manual' });
		assert.equal(legacy.status, 307);
		assert.equal(legacy.headers.get('location'), '/');
	});

	test('form action accepts the public origin from forwarded headers', async () => {
		const response = await postForm(server.base, { ...proxied, origin: publicOrigin });
		assert.equal(response.status, 200);
		assert.match(await response.text(), /Form action received: Builder/);
	});

	test('form action rejects a cross-site origin', async () => {
		const response = await postForm(server.base, { ...proxied, origin: 'https://evil.example' });
		assert.equal(response.status, 403);
		assert.equal(await response.text(), 'Cross-site POST form submissions are forbidden');
	});

	test('form action validates input', async () => {
		const response = await postForm(server.base, { ...proxied, origin: publicOrigin }, '');
		assert.equal(response.status, 400);
	});

	for (const [path, first, last] of [
		['/streaming', 'Streaming shell rendered', 'Deferred data resolved'],
		['/api/stream', 'chunk 1 of 5', 'chunk 5 of 5']
	]) {
		test(`${path} streams before completing`, async () => {
			const started = performance.now();
			const response = await fetch(`${server.base}${path}`);
			const decoder = new TextDecoder();
			let text = '';
			let firstAt;
			for await (const chunk of response.body) {
				text += decoder.decode(chunk, { stream: true });
				if (firstAt === undefined && text.includes(first)) firstAt = performance.now();
			}
			const doneAt = performance.now();
			assert.ok(firstAt !== undefined, `missing ${first}`);
			assert.ok(text.includes(last), `missing ${last}`);
			assert.ok(doneAt - firstAt >= 1000, `buffered: ${Math.round(firstAt - started)} ms -> ${Math.round(doneAt - started)} ms`);
		});
	}
});

describe('without forwarded-header configuration', () => {
	let server;
	before(async () => {
		server = await startServer({});
	});
	after(() => server.child.kill());

	test('same-origin form POST behind a proxy is rejected', async () => {
		const response = await postForm(server.base, { ...proxied, origin: publicOrigin });
		assert.equal(response.status, 403);
	});
});
