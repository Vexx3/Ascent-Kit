# Ascent Kit

Ascent is a free Roblox Studio kit for building tower games. This repository contains the Luau code for the tower place, Ring Select hub, and Ascent Setup plugin. Start with the [Ascent guide](https://kiels.dev/Ascent/) if you want to build a tower game.

## Build and test

Install [Node.js 24](https://nodejs.org/) and [Rokit](https://github.com/rojo-rbx/rokit). From the repository root, run:

```sh
npm run setup
npm test
```

Setup installs the pinned tools, Wally dependencies, and type definitions. Tests run the Lune regression suites, format and lint checks, and Luau type checks. To build the places and plugin without running the checks, use `npm run build`.

The build produces code-only Area and Hub place files and the Setup plugin. For a full Studio playtest, open a copy of the official Area or Hub template from the [setup guide](https://kiels.dev/Ascent/guide/getting-started), then use `npm run serve` for the Area or `npm run serve:hub` for the hub. Set your own Place IDs in `src/Config/Worlds.luau` to test teleports.

The EToH framework and other place assets come from the template. Contributors can build and run the regression tests without those assets. If the framework source is missing from `static/Framework`, the type check skips the two modules that depend on its types.

## Contribute

Open pull requests here with a short description of what changed and how you tested it. Report bugs and request features in the [Ascent issue tracker](https://github.com/Vexx3/Ascent/issues). Include the Ascent version and steps to reproduce a bug.

## Licence

Ascent's original code is under the [MIT License](LICENSE). Third-party components retain their own terms. The [Purse licence](vendor/purse/LICENSE.md) is included with its source.
