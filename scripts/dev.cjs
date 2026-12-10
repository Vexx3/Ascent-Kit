// npm run dev: rebuilds on every save and serves both places.
"use strict";

const { execSync, spawn } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

const ROOT = path.resolve(__dirname, "..");

const PLACES = [
	{ project: "default.project.json", label: "a tower place" },
	{ project: "hub.project.json", label: "the hub" },
];

function portOf(project) {
	return JSON.parse(fs.readFileSync(path.join(ROOT, project), "utf8")).servePort;
}

const children = [];

function run(command, args) {
	const child = spawn(command, args, { cwd: ROOT, stdio: "inherit", shell: true });
	children.push(child);
	child.on("exit", (code) => {
		if (code !== 0 && code !== null) {
			console.error(`\n${command} ${args.join(" ")} stopped (exit ${code}). Stopping the rest.`);
			stopAll(code);
		}
	});
}

function stopAll(code) {
	for (const child of children) {
		if (child.exitCode !== null) {
			continue;
		}
		if (process.platform === "win32") {
			try {
				execSync(`taskkill /pid ${child.pid} /T /F`, { stdio: "ignore" });
			} catch {
			}
		} else {
			child.kill();
		}
	}
	process.exit(code);
}

process.on("SIGINT", () => stopAll(0));

execSync("npm run generate", { cwd: ROOT, stdio: "inherit" });

run("node", ["scripts/build.cjs", "kit", "--watch"]);
run("rojo", ["sourcemap", ".source.project.json", "--output", ".source.sourcemap.json", "--watch"]);
for (const place of PLACES) {
	run("rojo", ["serve", place.project]);
}

console.log("");
for (const place of PLACES) {
	console.log(`  ${place.label.padEnd(24)} connect the Rojo plugin to port ${portOf(place.project)}`);
}
console.log("");
