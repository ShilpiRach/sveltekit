<script>
	let { data } = $props();
</script>

<h1>Streaming shell rendered</h1>
<p>Shell rendered at {data.shellRenderedAt}.</p>

<section aria-live="polite">
	{#await data.deferred}
		<p>Loading deferred data…</p>
	{:then value}
		<p data-testid="deferred">{value.message} after {value.elapsedMs} ms</p>
	{:catch err}
		<p>Deferred data failed: {err.message}</p>
	{/await}
</section>
