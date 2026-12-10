// The whole build: src/ and vendor/ into dist/ and dist-hub/, plugin/src/ into plugin/dist/.
"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { literalRequires } = require("./luau-source.cjs");

const ROOT = path.resolve(__dirname, "..");

const REPLICATED_STORAGE = ["ReplicatedStorage"];
const SERVER_SCRIPT_SERVICE = ["ServerScriptService"];
const CLIENT = ["StarterPlayer", "StarterPlayerScripts", "Client"];
const SHARED = [...REPLICATED_STORAGE, "Shared"];
const CONFIG = [...REPLICATED_STORAGE, "Config"];
const SERVER = [...SERVER_SCRIPT_SERVICE, "Server"];

const BUILT_FILE = /\.(luau|meta\.json|model\.json)$/;
const ALIAS_CONFIG = ".config.luau";

const TREES = {
	kit: {
		roots: [
			{ source: "vendor/purse", dist: "dist/Purse", instance: [...CLIENT, "Backpack"], hub: "dist-hub/Client/Backpack" },
			{ source: "src/Shared", dist: "dist/Shared", instance: SHARED, hub: "dist-hub/Shared" },
			{ source: "src/Config", dist: "dist/Config", instance: CONFIG, hub: "dist-hub/Config" },
			{ source: "src/Server", dist: "dist/Server", instance: SERVER, hub: "dist-hub/Server" },
			{ source: "src/Client", dist: "dist/Client", instance: CLIENT, hub: "dist-hub/Client" },
			{ source: "src/Hub/Server", dist: "dist/Hub/Server", instance: SERVER, hub: "dist-hub/Server" },
			{ source: "src/Hub/Client", dist: "dist/Hub/Client", instance: CLIENT, hub: "dist-hub/Client" },
		],
		owns: ["dist"],
		aliases: {
			Shared: SHARED,
			Config: CONFIG,
			Server: SERVER,
			Client: CLIENT,
			Packages: [...REPLICATED_STORAGE, "Packages"],
			ServerPackages: [...SERVER_SCRIPT_SERVICE, "ServerPackages"],
			SharedNetwork: [...SHARED, "Network"],
			ServerNetwork: [...SERVER, "Network"],
			Vendor: CLIENT,
		},
		special: { "Vendor/purse": [...CLIENT, "Backpack"] },
		localRoots: [SHARED, CONFIG, SERVER, CLIENT],
		absolute: "@game",
		external: [
			{ instance: [...SHARED, "Network", "BlinkClient"], file: "generated/Network/shared/BlinkClient.luau" },
			{ instance: [...SERVER, "Network", "BlinkServer"], file: "generated/Network/server/BlinkServer.luau" },
			{ instance: [...REPLICATED_STORAGE, "Packages"], dir: "Packages" },
			{ instance: [...SERVER_SCRIPT_SERVICE, "ServerPackages"], dir: "ServerPackages" },
		],
		closure: {
			entries: ["dist/Hub/Server/HubServer.server.luau", "dist/Hub/Client/HubClient.client.luau"],
			whole: ["dist/Shared", "dist/Config"],
			external: [
				{ instance: [...SHARED, "Network", "BlinkClient"] },
				{ instance: [...SERVER, "Network", "BlinkServer"] },
				{ instance: [...REPLICATED_STORAGE, "Packages"] },
			],
			output: "dist-hub",
		},
	},
	plugin: {
		roots: [{ source: "plugin/src", dist: "plugin/dist", instance: [] }],
		owns: ["plugin/dist"],
		manifest: "plugin/dist/KitManifest.luau",
		aliases: { Plugin: [], DevPackages: ["packages"] },
		special: {},
		localRoots: [[]],
		absolute: null,
		external: [{ instance: ["packages"], dir: "DevPackages" }],
		closure: null,
	},
};

function startsWith(target, prefix) {
	return prefix.every((segment, index) => target[index] === segment);
}

function listFiles(dir, found = []) {
	const full = path.join(ROOT, dir);
	if (!fs.existsSync(full)) {
		return found;
	}
	for (const entry of fs.readdirSync(full, { withFileTypes: true })) {
		const child = `${dir}/${entry.name}`;
		if (entry.isDirectory()) {
			listFiles(child, found);
		} else {
			found.push(child);
		}
	}
	return found;
}

function instancePathOf(root, distFile) {
	const segments = distFile.slice(root.dist.length + 1).split("/");
	const base = segments.pop().replace(/\.luau$/, "");
	if (base !== "init" && base !== "init.server" && base !== "init.client") {
		segments.push(base.replace(/\.(server|client)$/, ""));
	}
	return [...root.instance, ...segments];
}

function resolveAlias(tree, aliasPath) {
	const special = tree.special[aliasPath];
	if (special !== undefined) {
		return special;
	}
	const segments = aliasPath.split("/");
	const root = tree.aliases[segments[0]];
	return root === undefined ? null : [...root, ...segments.slice(1)];
}

function exists(tree, planned, instance) {
	if (planned.has(instance.join("/"))) {
		return true;
	}
	for (const source of tree.external) {
		if (!startsWith(instance, source.instance)) {
			continue;
		}
		const rest = instance.slice(source.instance.length);
		if (source.file !== undefined) {
			return rest.length === 0 && fs.existsSync(path.join(ROOT, source.file));
		}
		const base = path.join(ROOT, source.dir, ...rest);
		return fs.existsSync(`${base}.luau`) || fs.existsSync(`${base}.lua`) || fs.existsSync(base);
	}
	return false;
}

function requireString(tree, from, to) {
	if (to.length > from.length && startsWith(to, from)) {
		return `@self/${to.slice(from.length).join("/")}`;
	}

	const sameRoot = tree.localRoots.some((root) => startsWith(from, root) && startsWith(to, root));
	if (tree.absolute !== null && !sameRoot) {
		return `${tree.absolute}/${to.join("/")}`;
	}

	const directory = from.slice(0, -1);
	let common = 0;
	while (common < directory.length && common < to.length && directory[common] === to[common]) {
		common += 1;
	}
	const ups = directory.length - common;
	const rest = to.slice(common).join("/");
	return ups === 0 ? `./${rest}` : `${"../".repeat(ups)}${rest}`;
}

function canUseNativeAliases(output, from) {
	// An entry script cannot see a .config it owns. Cmdr moves these modules
	// outside their package before clients require them.
	return from.length > output.root.instance.length &&
		!output.root.source.startsWith("vendor/") &&
		!output.source.startsWith("src/Server/Commands/ArgumentTypes/") &&
		(!output.source.startsWith("src/Server/Commands/Catalog/") || output.source.endsWith("Server.luau"));
}

function aliasConfigSource(tree, root, names) {
	const entries = [...names].sort().map((name) => {
		const target = tree.aliases[name];
		const alias = startsWith(target, root.instance)
			? `./${target.slice(root.instance.length).join("/")}`
			: `${tree.absolute}/${target.join("/")}`;
		return `\t\t\t${name} = ${JSON.stringify(alias)},`;
	});
	return ["return {", "\tluau = {", "\t\taliases = {", ...entries, "\t\t},", "\t},", "}", ""].join("\n");
}

function prune(owned, wanted) {
	let pruned = 0;
	for (const file of listFiles(owned)) {
		if (!wanted.has(file)) {
			fs.rmSync(path.join(ROOT, file), { force: true });
			pruned += 1;
		}
	}
	removeEmptyDirectories(owned, true);
	return pruned;
}

function removeEmptyDirectories(dir, isRoot) {
	const full = path.join(ROOT, dir);
	if (!fs.existsSync(full)) {
		return;
	}
	for (const entry of fs.readdirSync(full, { withFileTypes: true })) {
		if (entry.isDirectory()) {
			removeEmptyDirectories(`${dir}/${entry.name}`, false);
		}
	}
	if (!isRoot && fs.readdirSync(full).length === 0) {
		fs.rmdirSync(full);
	}
}

function writeIfChanged(file, contents) {
	const full = path.join(ROOT, file);
	if (fs.existsSync(full) && fs.readFileSync(full).equals(contents)) {
		return false;
	}
	fs.mkdirSync(path.dirname(full), { recursive: true });
	fs.writeFileSync(full, contents);
	return true;
}

function copyClosure(tree, closure) {
	const seen = new Set();
	const problems = [];

	function rootOf(file) {
		return tree.roots.find((root) => file.startsWith(`${root.dist}/`));
	}

	function fileAt(instance) {
		for (const root of tree.roots) {
			if (!startsWith(instance, root.instance)) {
				continue;
			}
			const base = [root.dist, ...instance.slice(root.instance.length)].join("/");
			for (const candidate of [`${base}.luau`, `${base}/init.luau`]) {
				if (fs.existsSync(path.join(ROOT, candidate))) {
					return candidate;
				}
			}
		}
		return null;
	}

	function walk(file) {
		if (seen.has(file)) {
			return;
		}
		seen.add(file);

		const source = fs.readFileSync(path.join(ROOT, file), "utf8");
		if (source.includes("-- dynamic require:")) {
			problems.push(`${file} has a dynamic require, which this walk cannot follow`);
		}

		const from = instancePathOf(rootOf(file), file);
		for (const [, , specifier] of literalRequires(source)) {
			let instance;
			if (specifier.startsWith("@game/")) {
				instance = specifier.slice("@game/".length).split("/");
			} else if (specifier.startsWith("@self/")) {
				instance = [...from, ...specifier.slice("@self/".length).split("/")];
			} else if (specifier.startsWith("./") || specifier.startsWith("../")) {
				instance = from.slice(0, -1);
				for (const segment of specifier.split("/")) {
					if (segment === "..") {
						instance.pop();
					} else if (segment !== ".") {
						instance.push(segment);
					}
				}
			} else if (specifier.startsWith("@")) {
				instance = resolveAlias(tree, specifier.slice(1));
				if (instance === null) {
					problems.push(`${file} has an unknown alias ${specifier}`);
					continue;
				}
			} else {
				continue;
			}

			if (closure.external.some((entry) => startsWith(instance, entry.instance))) {
				continue;
			}

			const target = fileAt(instance);
			if (target === null) {
				problems.push(`${file} requires ${specifier}, which does not exist in the built tree`);
				continue;
			}
			walk(target);
		}
	}

	const entries = [...closure.entries];
	const extras = [];
	for (const dir of closure.whole) {
		for (const file of listFiles(dir).sort()) {
			if (file.endsWith(".luau")) {
				entries.push(file);
			} else if (BUILT_FILE.test(file)) {
				extras.push(file);
			}
		}
	}
	for (const entry of entries) {
		if (!fs.existsSync(path.join(ROOT, entry))) {
			problems.push(`${entry} is missing`);
			continue;
		}
		walk(entry);
	}
	if (problems.length > 0) {
		throw new Error(problems.join("\n"));
	}

	const wanted = new Map();
	for (const file of [...seen, ...extras]) {
		const root = rootOf(file);
		wanted.set(root.hub + file.slice(root.dist.length), file);
		const config = `${root.dist}/${ALIAS_CONFIG}`;
		if (fs.existsSync(path.join(ROOT, config))) {
			wanted.set(`${root.hub}/${ALIAS_CONFIG}`, config);
		}
	}

	const pruned = prune(closure.output, new Set(wanted.keys()));
	let written = 0;
	for (const [out, from] of wanted) {
		if (writeIfChanged(out, fs.readFileSync(path.join(ROOT, from)))) {
			written += 1;
		}
	}
	return { modules: seen.size, written, pruned };
}

function checkVersions() {
	const read = (file) => fs.readFileSync(path.join(ROOT, file), "utf8");
	const expected = JSON.parse(read("package.json")).version;
	const found = {
		"wally.toml": /^version\s*=\s*"([^"]+)"/m.exec(read("wally.toml"))?.[1],
		"src/Shared/KitVersion.luau": /version\s*=\s*"([^"]+)"/.exec(read("src/Shared/KitVersion.luau"))?.[1],
		"plugin/src/PluginVersion.luau": /=\s*"([^"]+)"/.exec(read("plugin/src/PluginVersion.luau"))?.[1],
	};
	const wrong = Object.entries(found).filter(([, version]) => version !== expected);
	if (wrong.length > 0) {
		const list = wrong.map(([file, version]) => `${file} says ${version ?? "nothing"}`).join(", ");
		throw new Error(`package.json is version ${expected}, but ${list}. Make them agree.`);
	}
}

// Where each built tree lands in a place, for the manifest the plugin checks a place's kit against.
const MANIFEST_ROOTS = {
	tower: [
		{ dir: "dist/Shared", instance: SHARED },
		{ dir: "dist/Server", instance: SERVER },
		{ dir: "dist/Client", instance: CLIENT },
		{ dir: "dist/Purse", instance: [...CLIENT, "Backpack"] },
		{ dir: "static/Framework", instance: [...REPLICATED_STORAGE, "Framework"] },
		{ dir: "static/ClientObjects/ScriptRepo", instance: [...CLIENT, "ScriptRepo"] },
	],
	hub: [
		{ dir: "dist-hub/Shared", instance: SHARED },
		{ dir: "dist-hub/Server", instance: SERVER },
		{ dir: "dist-hub/Client", instance: CLIENT },
	],
};

const MANIFEST_FILES = [
	{ file: "generated/Network/shared/BlinkClient.luau", instance: [...SHARED, "Network", "BlinkClient"] },
	{ file: "generated/Network/server/BlinkServer.luau", instance: [...SERVER, "Network", "BlinkServer"] },
	{ file: "generated/Network/NetworkSchema.luau", instance: [...SERVER, "Network", "NetworkSchema"] },
];

// FNV-1a, 32-bit. plugin/src/SupportReport.luau hashes a script's Source the same way.
function fingerprint(buffer) {
	let hash = 0x811c9dc5;
	for (const byte of buffer) {
		hash ^= byte;
		hash = Math.imul(hash, 0x01000193) >>> 0;
	}
	return hash.toString(16).padStart(8, "0");
}

function scriptInstancePath(base, relative) {
	const segments = relative.split("/");
	const last = segments.pop().replace(/(\.server|\.client)?\.luau$/, "");
	if (last !== "init") {
		segments.push(last);
	}
	return [...base, ...segments].join("/");
}

function kitManifestSource() {
	const version = JSON.parse(fs.readFileSync(path.join(ROOT, "package.json"), "utf8")).version;
	const lines = [
		"-- Written by scripts/build.cjs from the kit this plugin was built with. Do not edit.",
		"return {",
		`\tversion = ${JSON.stringify(version)},`,
	];
	for (const [place, roots] of Object.entries(MANIFEST_ROOTS)) {
		const entries = new Map();
		for (const root of roots) {
			for (const file of listFiles(root.dir)) {
				if (file.endsWith(".luau")) {
					const relative = file.slice(root.dir.length + 1);
					entries.set(scriptInstancePath(root.instance, relative), fingerprint(fs.readFileSync(path.join(ROOT, file))));
				}
			}
		}
		for (const entry of MANIFEST_FILES) {
			entries.set(entry.instance.join("/"), fingerprint(fs.readFileSync(path.join(ROOT, entry.file))));
		}
		lines.push(`\t${place} = {`);
		for (const key of [...entries.keys()].sort()) {
			lines.push(`\t\t[${JSON.stringify(key)}] = "${entries.get(key)}",`);
		}
		lines.push("\t},");
	}
	lines.push("}", "");
	return lines.join("\n");
}

function build(treeName) {
	checkVersions();
	const tree = TREES[treeName];
	if (tree === undefined) {
		throw new Error(`Unknown tree "${treeName}". Expected one of: ${Object.keys(TREES).join(", ")}.`);
	}

	const outputs = [];
	const planned = new Set();
	for (const root of tree.roots) {
		for (const file of listFiles(root.source)) {
			if (!BUILT_FILE.test(file)) {
				continue;
			}
			const dist = root.dist + file.slice(root.source.length);
			outputs.push({ root, source: file, dist });
			if (dist.endsWith(".luau")) {
				planned.add(instancePathOf(root, dist).join("/"));
			}
		}
	}

	const problems = [];
	const contents = new Map();
	const nativeAliases = new Map();
	let rewrites = 0;
	for (const output of outputs) {
		let text = fs.readFileSync(path.join(ROOT, output.source), "utf8");
		if (output.dist.endsWith(".luau")) {
			const from = instancePathOf(output.root, output.dist);
			const native = canUseNativeAliases(output, from);
			const parts = [];
			let cursor = 0;
			for (const match of literalRequires(text)) {
				const [whole, , specifier] = match;
				if (!specifier.startsWith("@")) {
					continue;
				}
				const aliasPath = specifier.slice(1);
				const to = resolveAlias(tree, aliasPath);
				if (to === null) {
					problems.push(`${output.source}: unknown alias @${aliasPath}`);
					continue;
				}
				if (!exists(tree, planned, to)) {
					problems.push(`${output.source}: @${aliasPath} names nothing in the built tree`);
					continue;
				}
				if (native && tree.special[aliasPath] === undefined) {
					const scope = output.root.instance.join("/");
					if (!nativeAliases.has(scope)) {
						nativeAliases.set(scope, new Set());
					}
					nativeAliases.get(scope).add(aliasPath.split("/")[0]);
					continue;
				}
				rewrites += 1;
				parts.push(text.slice(cursor, match.index), `require("${requireString(tree, from, to)}")`);
				cursor = match.index + whole.length;
			}
			if (cursor > 0) {
				text = parts.join("") + text.slice(cursor);
			}
		}
		contents.set(output.dist, Buffer.from(text, "utf8"));
	}
	if (problems.length > 0) {
		throw new Error(problems.join("\n"));
	}
	for (const root of tree.roots) {
		const names = nativeAliases.get(root.instance.join("/"));
		if (names !== undefined) {
			contents.set(`${root.dist}/${ALIAS_CONFIG}`, Buffer.from(aliasConfigSource(tree, root, names)));
		}
	}
	if (tree.manifest !== undefined) {
		contents.set(tree.manifest, Buffer.from(kitManifestSource(), "utf8"));
	}

	let pruned = 0;
	for (const owned of tree.owns) {
		pruned += prune(owned, new Set(contents.keys()));
	}
	let written = 0;
	for (const [dist, buffer] of contents) {
		if (writeIfChanged(dist, buffer)) {
			written += 1;
		}
	}

	let summary = `${treeName}: ${outputs.length} files, ${rewrites} requires, ${written} written, ${pruned} pruned`;
	if (tree.closure !== null) {
		const closure = copyClosure(tree, tree.closure);
		summary += `; ${tree.closure.output}: ${closure.modules} modules, ${closure.written} written, ${closure.pruned} pruned`;
	}
	console.log(summary);
}

function watch(treeName) {
	const tree = TREES[treeName];
	const DEBOUNCE_MS = 100;
	let timer = null;

	function rebuild() {
		timer = null;
		try {
			build(treeName);
		} catch (error) {
			console.error(error.message);
		}
	}

	build(treeName);
	for (const root of tree.roots) {
		fs.watch(path.join(ROOT, root.source), { recursive: true }, () => {
			if (timer !== null) {
				clearTimeout(timer);
			}
			timer = setTimeout(rebuild, DEBOUNCE_MS);
		});
	}
	console.log(`Watching the ${treeName} tree. Ctrl+C to stop.`);
}

const treeName = process.argv[2] ?? "kit";
if (process.argv.includes("--watch")) {
	watch(treeName);
} else {
	try {
		build(treeName);
	} catch (error) {
		console.error(error.message);
		process.exit(1);
	}
}
