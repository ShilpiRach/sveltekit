<script>
	let { data } = $props();
</script>

<h1>{data.product.name}</h1>
<p>{data.product.description}</p>
<p>Slug: <code>{data.slug}</code></p>
<p><a href="/products/widget-1">Widget 1</a> · <a href="/products/widget-2">Widget 2</a></p>
