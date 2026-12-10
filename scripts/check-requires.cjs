// Rules StyLua and selene cannot see: require form, dynamic requires, assert messages, log templates.
const fs = require("node:fs");
const path = require("node:path");
const { lineFinder, luauFiles, mask } = require("./luau-source.cjs");

const projectRoot = path.resolve(__dirname, "..");
const searchRoots = process.argv.slice(2);
if (searchRoots.length === 0) {
	searchRoots.push("src");
}

const TREE_REQUIRE = /require\([^)]*\bscript\b/;

const BUILT_REQUIRE = /require\(\s*["'](?:\.{1,2}\/|@game\/|@self\/)/;

const DYNAMIC_CALL = /\brequire\s*\(\s*(?!")/g;
const DYNAMIC_VALUE = /([(,]\s*)\brequire\b\s*(?=[,)])/g;

const ASSERT = /\bassert\s*\(/g;

const STRUCTURED_LOG = /\bLogService\s*:\s*(?:Warn|Info|Output|Error)\s*\(/g;

const LITERAL_TEMPLATE = /^\s*(["'])[^"'`]*\1(?:\s*\.\.\s*(["'])[^"'`]*\2)*\s*$/;

const DYNAMIC_MARKER = "dynamic require:";

function hasSecondArgument(masked, openIndex) {
	let depth = 0;
	for (let i = openIndex; i < masked.length; i += 1) {
		const char = masked[i];
		if (char === "(" || char === "[" || char === "{") {
			depth += 1;
		} else if (char === ")" || char === "]" || char === "}") {
			depth -= 1;
			if (depth === 0) {
				return false;
			}
		} else if (char === "," && depth === 1) {
			return true;
		}
	}
	return false;
}

function firstArgument(masked, openIndex) {
	let depth = 0;
	for (let i = openIndex; i < masked.length; i += 1) {
		const char = masked[i];
		if (char === "(" || char === "[" || char === "{") {
			depth += 1;
		} else if (char === ")" || char === "]" || char === "}") {
			depth -= 1;
			if (depth === 0) {
				return masked.slice(openIndex + 1, i);
			}
		} else if (char === "," && depth === 1) {
			return masked.slice(openIndex + 1, i);
		}
	}
	return masked.slice(openIndex + 1);
}

const treeRequires = [];
const dynamicRequires = [];
const bareAsserts = [];
const builtTemplates = [];

for (const root of searchRoots) {
	for (const file of luauFiles(path.resolve(projectRoot, root))) {
		const relative = path.relative(projectRoot, file);

		const source = fs.readFileSync(file, "utf8");
		const masked = mask(source);
		const lines = source.split(/\r?\n/);
		const maskedLines = masked.split(/\r?\n/);
		const withStrings = mask(source, { keepStrings: true }).split(/\r?\n/);

		const lineOf = lineFinder(masked);

		for (let index = 0; index < maskedLines.length; index += 1) {
			if (TREE_REQUIRE.test(maskedLines[index]) || BUILT_REQUIRE.test(withStrings[index])) {
				treeRequires.push(`${relative}:${index + 1}: ${lines[index].trim()}`);
			}
		}

		const dynamicLines = new Set();
		for (const pattern of [DYNAMIC_CALL, DYNAMIC_VALUE]) {
			pattern.lastIndex = 0;
			let found = pattern.exec(masked);
			while (found !== null) {
				const offset = found.index + (found[1] === undefined ? 0 : found[1].length);
				dynamicLines.add(lineOf(offset));
				found = pattern.exec(masked);
			}
		}

		for (const lineNumber of [...dynamicLines].sort((a, b) => a - b)) {
			let explained = false;
			for (let above = lineNumber - 2; above >= 0; above -= 1) {
				const line = lines[above].trim();
				if (line === "") {
					break;
				}
				if (line.startsWith("--") && line.includes(DYNAMIC_MARKER)) {
					explained = true;
					break;
				}
			}
			if (!explained) {
				dynamicRequires.push(`${relative}:${lineNumber}: ${lines[lineNumber - 1].trim()}`);
			}
		}

		ASSERT.lastIndex = 0;
		let assertion = ASSERT.exec(masked);
		while (assertion !== null) {
			const open = assertion.index + assertion[0].length - 1;
			if (!hasSecondArgument(masked, open)) {
				const lineNumber = lineOf(assertion.index);
				bareAsserts.push(`${relative}:${lineNumber}: ${lines[lineNumber - 1].trim()}`);
			}
			assertion = ASSERT.exec(masked);
		}

		STRUCTURED_LOG.lastIndex = 0;
		let log = STRUCTURED_LOG.exec(masked);
		while (log !== null) {
			const open = log.index + log[0].length - 1;
			if (!LITERAL_TEMPLATE.test(firstArgument(masked, open))) {
				const lineNumber = lineOf(log.index);
				builtTemplates.push(`${relative}:${lineNumber}: ${lines[lineNumber - 1].trim()}`);
			}
			log = STRUCTURED_LOG.exec(masked);
		}
	}
}

function report(problems, heading, advice) {
	if (problems.length === 0) {
		return;
	}
	console.error(`${heading}\n`);
	for (const problem of problems) {
		console.error(`  ${problem}`);
	}
	console.error(`\n${advice}\n`);
}

report(
	treeRequires,
	"Requires must name a path alias, not a place in the instance tree:",
	`${treeRequires.length} require(s) name a place in the instance tree.` +
		"\nUse a declared path alias so both Studio and the external tools can resolve it." +
		'\n  const ConfigTypes = require("@Shared/ConfigTypes")'
);

report(
	dynamicRequires,
	"Requires must name a literal path, so the type checker can follow them:",
	`${dynamicRequires.length} require(s) take a variable.` +
		"\nWrite the alias if the module is known. If it genuinely is not -- it belongs" +
		"\nto the place rather than to this source tree -- say so in a comment above it," +
		"\nwith no blank line in between, starting with:" +
		`\n  -- ${DYNAMIC_MARKER} ...`
);

report(
	bareAsserts,
	"Every assert needs a message, or a failure reports only a line number:",
	`${bareAsserts.length} assert(s) have no message.` +
		'\nAdd one:  assert(thing:IsA("Frame"), "The menu template must be a Frame")' +
		"\nIf the message has to interpolate, use a check and an `error` instead, so the" +
		"\nstring is not built on the calls that pass."
);

report(
	builtTemplates,
	"A LogService template must be written out, so its reports group:",
	`${builtTemplates.length} template(s) are built from values.` +
		"\nName each value in the template and hand it over in the context table:" +
		'\n  LogService:Warn("Could not save {tower} for {player}: {reason}", {' +
		"\n  \ttower = towerName, player = player.Name, reason = tostring(message) })"
);

if (
	treeRequires.length > 0 ||
	dynamicRequires.length > 0 ||
	bareAsserts.length > 0 ||
	builtTemplates.length > 0
) {
	process.exit(1);
}

console.log(
	"Every require names a literal alias, every assert has a message, and every log template is written out."
);
