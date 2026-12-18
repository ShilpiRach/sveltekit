<h1>SvelteKit is running</h1>
<p>
	A server-rendered SvelteKit application built with <code>@sveltejs/adapter-node</code> for
	App Service Builder framework compatibility testing.
</p>

<h2>Test routes</h2>
<ul>
	<li><a href="/dynamic">/dynamic</a> — request-time SSR with a server <code>load</code></li>
	<li><a href="/products/widget-1">/products/widget-1</a> — dynamic route</li>
	<li><a href="/products/unknown">/products/unknown</a> — 404 from <code>error(404)</code></li>
	<li><a href="/middleware-check">/middleware-check</a> — header from <code>hooks.server.js</code></li>
	<li><a href="/legacy" data-sveltekit-reload>/legacy</a> — redirect to <code>/</code></li>
	<li><a href="/form">/form</a> — form action with progressive enhancement</li>
	<li><a href="/streaming" data-sveltekit-reload>/streaming</a> — streamed promise from <code>load</code></li>
	<li><a href="/api/stream">/api/stream</a> — streaming endpoint</li>
	<li><a href="/api/health">/api/health</a> — health endpoint</li>
	<li><a href="/api/version">/api/version</a> — version endpoint</li>
	<li><a href="/favicon.svg">/favicon.svg</a> — static asset</li>
	<li><a href="/missing-page">/missing-page</a> — custom 404 page</li>
</ul>
