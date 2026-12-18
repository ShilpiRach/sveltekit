<script>
	import { page } from '$app/state';
</script>

{#if page.status === 404}
	<h1>SvelteKit page not found</h1>
	<p>No page exists at <code>{page.url.pathname}</code>.</p>
{:else}
	<h1>SvelteKit error {page.status}</h1>
	<p>{page.error?.message}</p>
{/if}
<p><a href="/">Back to home</a></p>
