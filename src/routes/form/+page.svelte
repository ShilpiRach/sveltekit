<script>
	import { enhance } from '$app/forms';

	let { form } = $props();
	let submitting = $state(false);
</script>

<h1>Submit data with a form action</h1>
<p>
	The form posts to a SvelteKit form action. Without JavaScript it is a normal HTML POST;
	with JavaScript, <code>use:enhance</code> submits it with <code>fetch</code> and updates in place.
</p>

<form
	method="POST"
	use:enhance={() => {
		submitting = true;
		return async ({ update }) => {
			await update();
			submitting = false;
		};
	}}
>
	<label>
		Name
		<input name="name" maxlength="40" required value={form?.name ?? ''} />
	</label>
	<button disabled={submitting}>{submitting ? 'Sending…' : 'Send'}</button>
</form>

<div role="status" aria-live="polite">
	{#if form?.greeting}
		<p data-testid="greeting">{form.greeting}</p>
	{:else if form?.error}
		<p data-testid="error">{form.error}</p>
	{/if}
</div>
