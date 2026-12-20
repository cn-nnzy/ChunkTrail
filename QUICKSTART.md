# ChunkTrail CLI

Extract the archive first. From the extracted folder run the following commands in a terminal. On Windows use `.\chunktrail.exe` in place of `./chunktrail`. Only the optional Wasm archive requires `moonrun chunktrail.wasm --` as the launcher.

```sh
./chunktrail --help
./chunktrail snapshot:dashboard.json index.html sales.js stock.js sales.js
./chunktrail --budget snapshot:dashboard.json budget.json
./chunktrail --html snapshot:dashboard.json snapshot:plain.json index.html sales.js stock.js > journey.html
```

Open journey.html locally. The two snapshots describe the same dashboard built with and without minification. This next check intentionally returns 1 because the unminified build exceeds the sample growth limits.

```sh
./chunktrail --growth snapshot:dashboard.json snapshot:plain.json growth.json
```

For a trusted Vite build with a manifest, replace a snapshot argument with the output directory. Start with `./chunktrail --choices dist`. Byte counts represent raw linked JS and CSS files. No network measurements are taken.

REVISION identifies the source commit. These are CI builds for the stated OS and architecture. Platform runtime requirements still apply.

## Notices

ChunkTrail, [MoonBit core](https://github.com/moonbitlang/core) and [moonbitlang/async](https://github.com/moonbitlang/async) use Apache-2.0 (see LICENSE). The two inventories are generated from the repository's own dashboard with [Vite](https://github.com/vitejs/vite) 8.4.4 (MIT). They include no JavaScript or CSS payloads.
