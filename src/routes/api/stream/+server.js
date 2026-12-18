const CHUNKS = 5;
const INTERVAL_MS = 500;

/** @type {import('./$types').RequestHandler} */
export function GET() {
	const encoder = new TextEncoder();
	let timer;

	const stream = new ReadableStream({
		start(controller) {
			let sent = 0;
			const send = () => {
				sent += 1;
				controller.enqueue(encoder.encode(`data: chunk ${sent} of ${CHUNKS}\n\n`));
				if (sent === CHUNKS) {
					controller.close();
				} else {
					timer = setTimeout(send, INTERVAL_MS);
				}
			};
			send();
		},
		cancel() {
			clearTimeout(timer);
		}
	});

	return new Response(stream, {
		headers: {
			'content-type': 'text/event-stream; charset=utf-8',
			'cache-control': 'no-cache, no-transform'
		}
	});
}
