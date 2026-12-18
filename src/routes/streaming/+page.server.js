/** @type {import('./$types').PageServerLoad} */
export function load() {
	const startedAt = Date.now();

	return {
		shellRenderedAt: new Date(startedAt).toISOString(),
		// Not awaited: SvelteKit flushes the page shell, then streams this value when it resolves.
		deferred: new Promise((resolve) => {
			setTimeout(() => {
				resolve({ message: 'Deferred data resolved', elapsedMs: Date.now() - startedAt });
			}, 2000);
		})
	};
}
