#!/usr/bin/env node
// Wraps game.blink in generated/Network/NetworkSchema.luau, so the place carries its schema.
"use strict";

const fs = require("node:fs");
const path = require("node:path");

const ROOT = path.resolve(__dirname, "..");
const SOURCE = path.join(ROOT, "game.blink");
const OUTPUT = path.join(ROOT, "generated", "Network", "NetworkSchema.luau");

const GUIDE = "https://kiels.dev/Ascent/guide/api#networking";

function main() {
	const schema = fs.readFileSync(SOURCE, "utf8").replace(/\r\n/g, "\n").trimEnd();

	if (schema.includes("]=]")) {
		console.error(
			"game.blink contains `]=]`, which would close the string this is written into. " +
				"Wrap it in a longer bracket in scripts/network-schema.cjs."
		);
		process.exit(1);
	}

	const module = `--[=[
	The Blink schema this place's networking was generated from.

	Nothing requires this and nothing reads it at run time. It is here because
	the modules beside it are generated buffer code, and without the schema
	there is no way to see what they were built from, let alone add a message.

	To change what crosses the wire, edit this text in the Blink Studio plugin
	and regenerate both modules. The guide walks through it:

	${GUIDE}
]=]

local NetworkSchema = [=[
${schema}
]=]

return NetworkSchema
`;

	fs.mkdirSync(path.dirname(OUTPUT), { recursive: true });

	const existing = fs.existsSync(OUTPUT) ? fs.readFileSync(OUTPUT, "utf8") : null;
	if (existing === module) {
		return;
	}
	fs.writeFileSync(OUTPUT, module);
}

main();
