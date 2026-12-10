// Writes the project files over src/ instead of dist/, for the sourcemaps luau-lsp reads.
const fs = require("node:fs");

const PROJECTS = [
	{
		from: "default.project.json",
		to: ".source.project.json",
		sources: {
			'"dist/Purse': '"vendor/purse',
			'"dist/': '"src/',
		},
	},
	{
		from: "plugin.project.json",
		to: "plugin.source.project.json",
		sources: {
			'"plugin/dist': '"plugin/src',
		},
	},
];

for (const project of PROJECTS) {
	let contents = fs.readFileSync(project.from, "utf8");

	for (const [from, to] of Object.entries(project.sources)) {
		contents = contents.replaceAll(from, to);
	}

	fs.writeFileSync(project.to, contents);
}
