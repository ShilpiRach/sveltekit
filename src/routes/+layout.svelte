<script>
	let { children } = $props();
</script>

<svelte:head>
	<title>SvelteKit sample for App Service Builder</title>
</svelte:head>

<header>
	<a href="/"><img src="/favicon.svg" alt="" width="24" height="24" /> SvelteKit sample</a>
</header>

<main>
	{@render children()}
</main>

<style>
	:global(body) {
		font-family: system-ui, sans-serif;
		margin: 0;
		color: #1b1b1f;
		background: #f7f7fb;
	}
	header {
		padding: 0.75rem 1.5rem;
		background: #ff3e00;
	}
	header a {
		color: white;
		font-weight: 600;
		text-decoration: none;
		display: inline-flex;
		gap: 0.5rem;
		align-items: center;
	}
	main {
		max-width: 48rem;
		margin: 0 auto;
		padding: 1.5rem;
	}
</style>
