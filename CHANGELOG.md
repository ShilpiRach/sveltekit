# Changelog

## 1.0.0 - 2026-12-18

- Initial SvelteKit 3.5.2 / Svelte 5.60.2 SSR sample using `@sveltejs/adapter-node` 6.0.7 on Node.js 24.
- Request-time SSR, dynamic product route with `error(404)`, custom `+error.svelte`, `handle` hook header and redirect.
- Form action with `use:enhance` and SvelteKit CSRF origin checks configured for forwarded headers.
- Streamed `load` promise (`/streaming`) and streaming `+server.js` endpoint (`/api/stream`).
- `scripts/verify.ps1`, Node.js integration tests, GitHub validation workflow, and community files.
