import { fail } from '@sveltejs/kit';

/** @type {import('./$types').Actions} */
export const actions = {
	default: async ({ request }) => {
		const form = await request.formData();
		const name = String(form.get('name') ?? '').trim();

		if (name.length < 1 || name.length > 40) {
			return fail(400, { name, error: 'Enter a name from 1 to 40 characters.' });
		}

		return { greeting: `Form action received: ${name}`, receivedAt: new Date().toISOString() };
	}
};
