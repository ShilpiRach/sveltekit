import { error } from '@sveltejs/kit';
import { products } from '#lib/products.js';

/** @type {import('./$types').PageServerLoad} */
export function load({ params }) {
	const product = products[params.slug];
	if (!product) {
		error(404, 'Product not found');
	}
	return { slug: params.slug, product };
}
