# App Service Builder: SvelteKit sample

A server-rendered [SvelteKit](https://svelte.dev/docs/kit) application built with
[`@sveltejs/adapter-node`](https://svelte.dev/docs/kit/adapter-node) for testing how
App Service Builder hosts SvelteKit server features: request-time `load`, dynamic
routes, hooks, **form actions behind a proxy**, and **streaming**. No database or
external service is required.

**This is a framework-compatibility test fixture, not a production template.**
Every feature below is exercised by `scripts/verify.ps1` and by `npm test`. Results
in this README come from local runs, including runs behind a local simulator of the
App Service Builder proxy chain. Nothing here has been qualified on a live
App Service Builder deployment yet.

| Component | Version |
|---|---|
| SvelteKit (`@sveltejs/kit`) | 3.5.2 |
| Svelte | 5.60.2 (runes) |
| `@sveltejs/adapter-node` | 6.0.7 |
| Vite / `@sveltejs/vite-plugin-svelte` | 8.4.2 / 7.3.3 |
| Node.js | 24 (`platformVersion: "24"`) |

SvelteKit 3 configures the framework through the `sveltekit()` Vite plugin in
`vite.config.js` (there is no `svelte.config.js`) and uses `#lib` subpath imports
(declared in `package.json` `imports`) instead of `$lib`.

## Feature test matrix

| Feature | Route | How `verify.ps1` checks it | App Service Builder expectation |
|---|---|---|---|
| Home page and client bundles | `/` | 200, contains `SvelteKit is running` and `/_app/immutable/` | Expected to work |
| Request-time SSR (`+page.server.js` `load`) | `/dynamic` | 200 twice; request IDs differ | Expected to work |
| Dynamic route | `/products/widget-1` | 200, contains `Widget 1` | Expected to work |
| `error(404)` + custom `+error.svelte` | `/products/unknown` | 404, contains `SvelteKit page not found` | Expected to work |
| Unknown route, custom error page | `/missing-page` | 404, contains `SvelteKit page not found` | Expected to work |
| Health endpoint (`+server.js`) | `/api/health` | 200, `"status":"ok"` | Expected to work (health check path) |
| Version endpoint (`+server.js`) | `/api/version` | 200, `"app":"sveltekit"`, framework/runtime versions, origin SvelteKit derived | Expected to work |
| `handle` hook response header | `/middleware-check` | `x-builder-apps-proxy: active` (set on every response) | Expected to work |
| `handle` hook redirect | `/legacy` | 307, `Location: /` | Expected to work |
| Static asset from `static/` | `/favicon.svg` | 200, `image/svg+xml` | Expected to work |
| Form action, plain HTML POST | `POST /form` | 200 with `Origin: <public origin>`, response contains the greeting | Expected to work **only with the forwarded-header env in `builder.yaml`**; untested on Builder |
| Form action, `use:enhance` fetch | `POST /form` (`x-sveltekit-action: true`) | 200 JSON `"type":"success"` | Same as above |
| Form action validation (`fail(400)`) | `POST /form` | 400 with validation message | Same as above |
| CSRF origin protection | `POST /form` with `Origin: https://evil.example` | 403 `Cross-site POST form submissions are forbidden` | Expected to work |
| Streaming SSR (un-awaited promise from `load`, `{#await}`) | `/streaming` | shell bytes arrive ≥ 1 s before the response completes (~2 s) | Untested on Builder (passes behind simulator) |
| Streaming endpoint (`ReadableStream`, `text/event-stream`) | `/api/stream` | 5 chunks 500 ms apart; first chunk ≥ 1 s before completion | Untested on Builder (passes behind simulator) |

## Form actions behind App Service Builder

SvelteKit rejects form `POST`/`PUT`/`PATCH`/`DELETE` requests whose `Origin`
header differs from the app's own origin, which it derives from `request.url`.
adapter-node builds `request.url` from the `Host` header, and **assumes `https`
when no protocol header is configured**.

Behind App Service Builder the app receives an internal `Host`; the public host
arrives only in `X-Forwarded-Host`, with `X-Forwarded-Proto: https`. Without
configuration, SvelteKit sees its origin as `https://<internal-host>` and rejects
every same-origin browser form submission with **403 `Cross-site POST form
submissions are forbidden`**. The local simulator reproduces this (SvelteKit
reported origin `https://adc-internal.builder.invalid:3102`).

The start command therefore tells adapter-node which headers to trust:

```yaml
components:
  - name: web
    role: web
    platform: nodejs
    platformVersion: "24"
    path: /
    run:
      port: 3000
      start: HOST=0.0.0.0 PORT=3000 PROTOCOL_HEADER=x-forwarded-proto HOST_HEADER=x-forwarded-host node build
      healthCheckPath: /api/health
```

CSRF protection stays on; only the origin calculation changes. Trust these headers
only when a proxy that overwrites them sits in front of the app, as App Service
Builder's does. Alternatively, if your public URL is fixed, set
`ORIGIN=https://<your-app-host>` instead of the two header variables (`ORIGIN` takes
precedence over the headers). Do not use `csrf.trustedOrigins: ['*']`.

If App Service Builder ever forwards a comma-separated `X-Forwarded-Host` (one
value per proxy hop), adapter-node uses the whole value and the origin check
would fail again; `/api/version` reports `requestOrigin` so you can see what
SvelteKit derived.

## Run locally

Requires Node.js 24 and npm.

```sh
npm ci
npm run build
npm test
```

Start the production server directly. Without a proxy, set `ORIGIN` so the form
action's origin check matches your browser (adapter-node otherwise assumes `https`):

```powershell
$env:PORT = "3000"; $env:ORIGIN = "http://localhost:3000"; node build
```

```sh
PORT=3000 ORIGIN=http://localhost:3000 node build
```

Open `http://localhost:3000/`. `npm run dev` starts the Vite dev server for
development only; App Service Builder runs the adapter-node output.

## Verify endpoints

PowerShell 7:

```powershell
pwsh -NoProfile -File .\scripts\verify.ps1 -BaseUrl http://localhost:3000
pwsh -NoProfile -File .\scripts\verify.ps1 -BaseUrl https://<your-app-host>
```

`-Origin` overrides the `Origin` header used for form POSTs (default: the origin of
`-BaseUrl`, which is what a browser sends). The script prints `PASS` lines, throws on
the first failure, and ends with `All SvelteKit checks passed.` Streaming checks use
`HttpClient` with `ResponseHeadersRead` and fail if the response is buffered.

`npm test` (`test/app.test.js`) starts `node build` with the `builder.yaml` environment,
sends the forwarded headers the Builder proxy sends, and checks the same behaviors,
plus a second server without the header settings to prove the 403 failure mode.

### Behind a local proxy simulator

When testing behind a local proxy that sets `X-Forwarded-Proto: https` while you
connect over plain `http`, start the app with the `builder.yaml` environment and pass
the `https` public origin the browser would send on a real deployment:

```powershell
pwsh -NoProfile -File .\scripts\verify.ps1 -BaseUrl http://localhost:9102 -Origin https://localhost:9102
```

With the default `http://` origin that run fails with 403, because the proxy claims
`https` while the client used `http`. That mismatch does not occur on a real
`https` deployment.

### Local results (2026-12-18, Node.js 26.12.1 locally; CI uses Node.js 24)

| Run | Result |
|---|---|
| Direct, `ORIGIN=http://localhost:3102` | All checks passed |
| Behind proxy simulator, `PROTOCOL_HEADER`/`HOST_HEADER` set, `-Origin https://localhost:9102` | All checks passed; `/streaming` shell at ~60 ms, complete ~2.05 s; `/api/stream` first chunk ~6 ms, complete ~2.04 s |
| Behind proxy simulator, no forwarded-header env | `POST /form` → 403 `Cross-site POST form submissions are forbidden` (SvelteKit origin `https://adc-internal.builder.invalid:3102`) |
| Direct, `PROTOCOL_HEADER`/`HOST_HEADER` set, `http://` origin | `POST /form` → 403 (adapter-node assumes `https` without the header) |

## Deploy to App Service Builder

**Portal:** fork this repository, then follow the
[Portal quickstart](https://builder.appservice.azure.com/docs/quickstarts/portal/):
create an app from your GitHub repository, branch `main`, source directory `/`.
Builder reads `builder.yaml`, runs `npm install` and `npm run build`, then starts
`node build`. Deploy explicitly and wait for a successful terminal status.

**CLI:** see the Builder CLI quickstart and create the app from the repository with
`builder app create`.

After deployment, run `verify.ps1 -BaseUrl https://<your-app-host>`.

## Proxy and hosting caveats

- The server must bind `0.0.0.0` (`HOST=0.0.0.0`) on `run.port` (`PORT=3000`).
- The adapter-node output in `build/` is self-contained; it does not need
  `node_modules` at runtime.
- Streams: App Service Builder closes a response after **100 s without bytes** and
  limits a stream to about 35 minutes. Send periodic data (for example SSE comments)
  on long-lived streams. Open streams do not keep a scaled-to-zero app awake.
- Responses without `Cache-Control` get `Cache-Control: no-store, no-transform`.
  `/api/stream` sets `no-cache, no-transform`; adapter-node also sets
  `X-Accel-Buffering: no` for `text/event-stream`.
- This sample keeps no in-memory state. If you add any, set Maximum replicas = 1.

## Repository structure

```text
src/hooks.server.js        handle hook: response header and /legacy redirect
src/routes/                pages, form action, streaming load, +server.js endpoints
src/lib/products.js        product catalog (imported as #lib/products.js)
static/                    static assets
vite.config.js             SvelteKit 3 configuration and adapter-node
builder.yaml               App Service Builder component contract
scripts/verify.ps1         HTTP verification (local or deployed)
test/app.test.js           Node.js integration tests against the production build
```

## Resources

- [App Service Builder documentation](https://builder.appservice.azure.com/docs/)
- [Manifest guide](https://builder.appservice.azure.com/docs/guides/builder-yaml/)
- [SvelteKit adapter-node](https://svelte.dev/docs/kit/adapter-node)
- [SvelteKit form actions](https://svelte.dev/docs/kit/form-actions)
- [Contributing](CONTRIBUTING.md) · [Code of Conduct](.github/CODE_OF_CONDUCT.md) ·
  [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE.md)
