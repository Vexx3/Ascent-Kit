// Runs the check:* scripts in package.json, side by side where it can. --runtime adds the suites.
"use strict";

const { spawn } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

const ROOT = path.resolve(__dirname, "..");
const SCRIPTS = require(path.join(ROOT, "package.json")).scripts;
const hasFramework = fs.existsSync(path.join(ROOT, "static", "Framework", "Kit"));

const STAGES = [
	["check:format", "check:lint", "check:requires", "build"],
	["setup:types"],
	["check:types", "check:types:plugin", "check:types:tests"],
];

function expand(name) {
	let script = SCRIPTS[name];
	if (script === undefined) {
		throw new Error(`package.json has no script named ${name}.`);
	}
	if (!hasFramework && (name === "check:types" || name === "check:types:tests")) {
		script = script.replace(
			"luau-lsp analyze ",
			'luau-lsp analyze --ignore="**/Client/ClientObjects/Framework.luau" --ignore="**/AllJumps/CheckpointBoosts.luau" '
		);
	}
	return script.split(" && ").flatMap((command) => {
		const nested = command.match(/^npm run (\S+)$/);
		return nested !== null ? expand(nested[1]) : [command];
	});
}

function runCommand(command, output) {
	return new Promise((resolve) => {
		const child = spawn(command, { cwd: ROOT, shell: true });
		child.stdout.on("data", (chunk) => output.push(chunk));
		child.stderr.on("data", (chunk) => output.push(chunk));
		child.on("error", (error) => {
			output.push(Buffer.from(`${error.message}\n`));
			resolve(false);
		});
		child.on("close", (code) => resolve(code === 0));
	});
}

function seconds(since) {
	return `${((Date.now() - since) / 1000).toFixed(1)}s`;
}

async function runStep(name) {
	const started = Date.now();
	const output = [];
	let passed = true;
	for (const command of expand(name)) {
		if (!(await runCommand(command, output))) {
			passed = false;
			break;
		}
	}

	console.log(`\n${passed ? "ok  " : "FAIL"}  ${name}  (${seconds(started)})`);
	const text = Buffer.concat(output).toString().trimEnd();
	if (text !== "") {
		console.log(text);
	}
	return passed;
}

async function main() {
	const stages = STAGES.map((stage) => [...stage]);
	if (process.argv.includes("--runtime")) {
		stages[0].unshift("test:runtime");
	}

	const started = Date.now();
	for (const stage of stages) {
		const results = await Promise.all(stage.map(runStep));
		if (results.includes(false)) {
			const failed = stage.filter((_, index) => !results[index]);
			console.error(`\nFailed: ${failed.join(", ")}, after ${seconds(started)}.`);
			process.exit(1);
		}
	}
	console.log(`\nEverything passed in ${seconds(started)}.`);
}

main();
