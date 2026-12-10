// Source helpers for the Luau build and checks.
const fs = require("node:fs");
const path = require("node:path");

function mask(source, options) {
	const keepStrings = options !== undefined && options.keepStrings === true;
	const out = new Array(source.length);
	let index = 0;

	function blank(from, to) {
		for (let i = from; i < to; i += 1) {
			out[i] = source[i] === "\n" ? "\n" : " ";
		}
	}

	function keep(from, to) {
		for (let i = from; i < to; i += 1) {
			out[i] = source[i];
		}
	}

	function longBracketLevel(at) {
		if (source[at] !== "[") {
			return -1;
		}
		let end = at + 1;
		while (source[end] === "=") {
			end += 1;
		}
		return source[end] === "[" ? end - at - 1 : -1;
	}

	while (index < source.length) {
		const char = source[index];

		if (char === "-" && source[index + 1] === "-") {
			const level = longBracketLevel(index + 2);
			if (level >= 0) {
				const close = source.indexOf(`]${"=".repeat(level)}]`, index + 2);
				const end = close === -1 ? source.length : close + level + 2;
				blank(index, end);
				index = end;
			} else {
				const newline = source.indexOf("\n", index);
				const end = newline === -1 ? source.length : newline;
				blank(index, end);
				index = end;
			}
			continue;
		}

		const level = longBracketLevel(index);
		if (level >= 0) {
			const bodyStart = index + level + 2;
			const close = source.indexOf(`]${"=".repeat(level)}]`, bodyStart);
			const bodyEnd = close === -1 ? source.length : close;
			const end = close === -1 ? source.length : close + level + 2;
			keep(index, bodyStart);
			if (keepStrings) {
				keep(bodyStart, bodyEnd);
			} else {
				blank(bodyStart, bodyEnd);
			}
			keep(bodyEnd, end);
			index = end;
			continue;
		}

		if (char === '"' || char === "'" || char === "`") {
			out[index] = char;
			let i = index + 1;
			while (i < source.length && source[i] !== char && source[i] !== "\n") {
				if (source[i] === "\\") {
					if (keepStrings) {
						keep(i, Math.min(i + 2, source.length));
					} else {
						blank(i, Math.min(i + 2, source.length));
					}
					i += 2;
					continue;
				}
				if (keepStrings) {
					out[i] = source[i];
				} else {
					blank(i, i + 1);
				}
				i += 1;
			}
			if (i < source.length && source[i] === char) {
				out[i] = char;
				i += 1;
			}
			index = i;
			continue;
		}

		out[index] = char;
		index += 1;
	}

	return out.join("");
}

function luauFiles(directory, found = []) {
	if (!fs.existsSync(directory)) {
		return found;
	}
	for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
		const entryPath = path.join(directory, entry.name);
		if (entry.isDirectory()) {
			luauFiles(entryPath, found);
		} else if (entry.name.endsWith(".luau")) {
			found.push(entryPath);
		}
	}
	return found;
}

function lineFinder(text) {
	const starts = [0];
	for (let i = 0; i < text.length; i += 1) {
		if (text[i] === "\n") {
			starts.push(i + 1);
		}
	}
	return (offset) => {
		let low = 0;
		let high = starts.length - 1;
		while (low < high) {
			const middle = Math.ceil((low + high) / 2);
			if (starts[middle] <= offset) {
				low = middle;
			} else {
				high = middle - 1;
			}
		}
		return low + 1;
	};
}

function literalRequires(source) {
	const code = mask(source);
	const calls = source.matchAll(/(?<![\w.:])require\s*\(\s*(["'])([^"'\r\n]+)\1\s*\)/g);
	return [...calls].filter((match) => code.startsWith("require", match.index));
}

module.exports = { mask, luauFiles, lineFinder, literalRequires };
