// Downloads globalTypes.d.luau, keeping the old copy if the download fails.
"use strict";

const fs = require("node:fs");
const path = require("node:path");

const URL = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau";
const TARGET = path.resolve(__dirname, "..", "globalTypes.d.luau");
const PARTIAL = `${TARGET}.download`;
const TIMEOUT_MS = 30_000;

const MINIMUM_BYTES = 100_000;
const MARKER = "declare Instance:";

async function main() {
	let text;
	try {
		const response = await fetch(URL, { signal: AbortSignal.timeout(TIMEOUT_MS) });
		if (!response.ok) {
			throw new Error(`HTTP ${response.status}`);
		}
		text = await response.text();
		if (text.length < MINIMUM_BYTES || !text.includes(MARKER)) {
			throw new Error(`the download does not look like the definitions (${text.length} bytes)`);
		}
	} catch (error) {
		if (fs.existsSync(TARGET)) {
			const age = Math.floor((Date.now() - fs.statSync(TARGET).mtimeMs) / 86_400_000);
			console.warn(`Could not refresh globalTypes.d.luau (${error.message}); checking against the copy from ${age} day(s) ago.`);
			return;
		}
		console.error(`Could not fetch globalTypes.d.luau (${error.message}), and there is no copy to fall back on.`);
		process.exit(1);
	}

	const previous = fs.existsSync(TARGET) ? fs.readFileSync(TARGET, "utf8") : null;
	if (previous === text) {
		console.log("globalTypes.d.luau is already current.");
		return;
	}
	fs.writeFileSync(PARTIAL, text);
	fs.renameSync(PARTIAL, TARGET);
	console.log(previous === null ? "Fetched globalTypes.d.luau." : "Updated globalTypes.d.luau to the current definitions.");
}

main();
