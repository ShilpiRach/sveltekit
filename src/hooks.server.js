/** @type {import('@sveltejs/kit').Handle} */
export async function handle({ event, resolve }) {
	if (event.url.pathname === '/legacy') {
		return new Response(null, { status: 307, headers: { location: '/' } });
	}

	const response = await resolve(event);
	response.headers.set('x-builder-apps-proxy', 'active');
	return response;
}
