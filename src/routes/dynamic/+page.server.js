import { randomUUID } from 'node:crypto';

/** @type {import('./$types').PageServerLoad} */
export function load({ url, request }) {
	return {
		renderedAt: new Date().toISOString(),
		requestId: randomUUID(),
		origin: url.origin,
		forwardedHost: request.headers.get('x-forwarded-host') ?? '(none)',
		runtimeMarker: process.env.RUNTIME_MARKER ?? 'local-runtime'
	};
}
