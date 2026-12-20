# ChunkTrail

How many new bytes does the next click add? ChunkTrail follows an explicit sequence of Vite manifest keys and lists the JavaScript and CSS files first needed at each step. Each file carries a path explaining why it entered the set.

## Download the CLI

Open a successful [check run](https://github.com/cn-nnzy/ChunkTrail/actions/workflows/check.yml) and download the artifact for your OS and CPU. Extract the outer artifact and the archive inside it. Follow [QUICKSTART.md](QUICKSTART.md) to try the bundled snapshots without a local Node or MoonBit installation. Run `chunktrail --help` for all commands. Artifacts are CI builds retained for 14 days.

CI builds the native executable, archives it and tests the extracted copy in a fresh directory. With both example builds present, `moon run scripts/package.mbtx Linux X64 native` reproduces the check on Linux x64. Substitute the runner OS and CPU as appropriate. For a portable smoke test use `wasm` as the final argument. The packaging script calls Git, MoonBit and tar.

## Try a real build

Use Node 24 or newer and the MoonBit stable channel. Run from this checkout.

```sh
moon update
npx --yes vite@8.4.4 build example --manifest
moon run cmd --target wasm -- example/dist index.html sales.js stock.js sales.js
```

The dashboard loads a shared calculator and stylesheet on demand. One Windows build with Vite 8.4.4 produced the following raw file sizes. Hashes and byte counts can vary by build.

| Step | New bytes | What changed |
| --- | ---: | --- |
| index.html | 2943 | Entry script |
| sales.js | 208 | Sales script (106), shared calculator (47) and CSS (55) |
| stock.js | 104 | Only the stock script |
| sales.js | 0 | Already loaded |

Try reversing the two reports. The first report pays for the shared files. The total across both reports stays the same.

## Analyze a project

Discover valid keys with `moon run cmd --target wasm -- --choices example/dist`. Append `index.html sales.js` to see the dynamic imports now exposed. The sorted list includes previously loaded targets. The first declaring chunk is recorded as `declared_by` for dynamic choices. Cold entries omit this field. A loaded target can be revisited for zero additional bytes.

Enable Vite's `build.manifest` and CSS splitting. Pass the output directory followed by an entry key and optional dynamic import keys from `.vite/manifest.json`. Use source keys such as `src/routes/cart.ts`, even when the emitted files have hashed names. Use a trusted, complete local output tree without symlinks. The CLI stats all modeled files. A missing file, malformed input or impossible transition exits with status 2 and a diagnostic.

The JSON array contains one record per step. Byte counts are decimal strings for lossless Int64 interchange. Each added file lists a shortest static path from that step's target, with ties broken by sorted keys. A CSS file inherits the path to the referring chunk.

## Price the next action

Run `moon run cmd --target wasm -- --forecast example/dist index.html` to compare the next choices from one cache state. Each row includes all unpaid paths, exclusive bytes and bytes also needed by at least one other immediate choice. Adding these totals would double-count shared files. Append `sales.js` to see the calculator disappear from stock's cost. Omit the prefix for independent cold entries. Forecast stops above 262144 chunk and reference visits across alternatives.

## Find a route to a chunk

Run `moon run cmd --target wasm -- --route example/dist index.html sales.js`. Use manifest keys for both endpoints. The result contains a dependency path, replayable action keys and the full cost of those actions including sibling imports. The search counts static edges as zero and dynamic edges as one. Ties follow deterministic discovery order with sorted adjacency. It minimizes the number of dynamic loads, not bytes. A path describes the build graph and does not guarantee that a UI interaction exists.

## Check what loaded early

The second dashboard uses the shared calculator at startup. Build and inspect it with

```sh
npx --yes vite@8.4.4 build example/early --manifest --outDir ../../_build/early
moon run cmd --target wasm -- --overlap _build/early index.html
```

Compare with `--overlap example/dist index.html`. Every overlapping output has a cold import path and a sorted list of dynamic choices that need it. A separate list flags dynamic keys already in the static graph. Shared bytes count each path once, even with aliases or multiple consumers. These are whole emitted files. They can include required startup logic, so this measure does not estimate removable bytes. Only dynamic edges declared by the initial closure participate. The forecast visit limit applies.

## Block growth between revisions

Use `moon run cmd --target wasm -- --growth BASE_DIST NEW_DIST example/growth.json` in CI. Both builds must support the exact sequence in the [growth policy](example/growth.json). All allowances are inclusive decimal byte strings. Each action's `max_growth` limits the change in newly loaded bytes. The `max_peak_growth` cap applies after **every** prefix, even if later savings cancel an earlier regression. The final signed difference is checked against `max_total_growth`.

The JSON result includes both builds' evidence, individual excesses, prefix excesses and final overage. Exit codes are 0 for pass, 1 for growth beyond any cap and 2 for invalid input. To reproduce an overrun, use `example/dist` and `_build/plain` from the offline comparison example in that order. Reverse them to check the smaller build. Absolute budgets remain independent.

## Save a baseline without shipping the bundle

```sh
moon run cmd --target wasm -- --snapshot example/dist > _build/base.json
moon run cmd --target wasm -- --compare snapshot:_build/base.json example/dist index.html sales.js
```

Use `snapshot:FILE` anywhere a build directory is accepted. The versioned JSON stores the original manifest text, including extensions, and sorted JS/CSS path and decimal byte pairs. It contains no bundle contents. Check the manifest for private paths before sharing. Restore validates the exact file set and rejects unknown envelope fields. Snapshots are trusted measurements without authentication or content verification. Limit 16 Mi UTF-16 units. Redirect output as UTF-8 without BOM.

## Library

The [public interface](pkg.generated.mbti) exposes a pure library for Wasm, Wasm-GC, JavaScript and native. The filesystem CLI targets Wasm with moonrun and native.

1. Call `Build::from_vite(text)` and keep the snapshot. `manifest()` returns the original text including extension fields.
2. Supply raw byte counts in a map keyed by the relative output paths from `files()`.
3. Call `trace(keys, sizes)`. Only files reached during this trace need sizes. Catch `Invalid(message)` to handle errors. A retry starts with a fresh session.

## Accounting rules

- Load the first entry and its static imports transitively. A later target must occur in the dynamic imports of a loaded chunk. Previously exposed choices remain available.
- Count each emitted path once per session, including associated CSS. Cycles terminate. Distinct paths with identical contents count separately.
- Scope is explicitly linked .js, .mjs and .css outputs. Standalone CSS entries can start their own trace. Include global styles separately in your accounting when they are outside this graph.
- Other assets and extension metadata remain in the original manifest and are outside the totals. HTML, images, fonts, Wasm binaries, runtime requests, preload hints, compression, actual browser caching and elapsed time are outside the model.
- Limits include 4 Mi UTF-16 units of manifest text, 8 MiB for CLI manifest input, 262144 explanation path elements and signed 64-bit total bytes. Duplicate JSON keys, missing dependencies and unsafe relative paths are rejected.

## Compare two builds

Run `moon run cmd --target wasm -- --compare old/dist new/dist index.html sales.js stock.js` after building both revisions. Supply the same entry and action keys. The tool refuses an invalid route on either side. Each step carries both sets of file paths and explanations. Signed deltas are candidate minus baseline. A positive `peak_extra_bytes` shows the largest extra cost at any prefix even if the final delta is zero. Hashed files are never paired by guessing names. For a control run, use `example/dist` for both directories.

See [design and future work](DESIGN.md).

## Explain a change by file

Save a baseline as described above and build the unminified variant with the command in the next section. Then run

```sh
moon run cmd --target wasm -- --files snapshot:_build/base.json _build/plain index.html sales.js stock.js
```

The sorted JSON list joins exact emitted paths. Each side shows its first charged step (starting at 1), byte count and import chain. An omitted side means the journey did not load that path. A zero delta can still indicate earlier loading or a changed chain. Changed hashes appear as separate paths. Unchanged charges are omitted, so an empty list means equal accounting for this journey. Equal sizes do not prove equal file contents.

## Share an offline comparison

After building the example, generate a second build without minification and compare both in a browser.

```sh
npx --yes vite@8.4.4 build example --manifest --minify false --outDir ../_build/plain
moon run cmd --target wasm -- --html example/dist _build/plain index.html sales.js stock.js sales.js > _build/journey.html
```

Open `_build/journey.html` locally. Each expandable step shows the signed change, cumulative difference, raw bytes and import chains on both sides. Bars use the largest step across both builds as a common scale. The report contains manifest names and paths, so review those before sharing. The library provides the same standalone document through `Comparison::html()`. Linux CI publishes the example as the `journey-report` artifact.

## Enforce a journey budget

Run `moon run cmd --target wasm -- --budget example/dist example/budget.json`. Check in a [policy](example/budget.json) with one inclusive raw byte cap for the journey and one per action, including repeats. Use decimal strings of 1–19 digits in nonnegative Int64 range. Extra fields and duplicate keys are errors.

Exit 0 means all limits held. Exit 1 returns JSON with every step's excess and the separate total excess. Exit 2 means invalid data or an unavailable action. For a failing example, build with `npx --yes vite@8.4.4 build example --manifest --minify false --outDir ../_build/plain` and test `_build/plain` against the same policy.

## Sources and licensing

The packaging workflow follows the native artifact discovery and extraction checks in [Yuejian](https://github.com/cn-nnzy/mtyuejian/blob/4f5599e/scripts/cli_candidate.mbtx) (Apache-2.0). The included smoke cases exercise ChunkTrail's own dashboard and policies.

Apache-2.0. The example and tests are authored here. Input semantics follow the [Vite manifest documentation](https://vite.dev/guide/backend-integration). [Vite 8.4.4](https://github.com/vitejs/vite/tree/v8.4.4) (MIT) generates local example artifacts, which are excluded from Git. The CLI uses [moonbitlang/async](https://github.com/moonbitlang/async) (Apache-2.0). No external code or fixtures are vendored.
