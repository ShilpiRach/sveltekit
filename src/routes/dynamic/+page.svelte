<script>
	let { data } = $props();
</script>

<h1>Dynamic server-rendered page</h1>
<dl>
	<dt>Rendered at</dt>
	<dd data-testid="rendered-at">{data.renderedAt}</dd>
	<dt>Request ID</dt>
	<dd data-testid="request-id">{data.requestId}</dd>
	<dt>Origin seen by SvelteKit</dt>
	<dd>{data.origin}</dd>
	<dt>X-Forwarded-Host</dt>
	<dd>{data.forwardedHost}</dd>
	<dt>Runtime marker</dt>
	<dd>{data.runtimeMarker}</dd>
</dl>
