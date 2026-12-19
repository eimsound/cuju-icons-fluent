# cuju-icons-fluent

Standalone Microsoft Fluent UI System Icons vector package for [Cuju](../cuju), written entirely in Clever and tuned for fast CleverLang compilation and zero-trap pure decoding.

## Documentation

User documentation is published at <https://eimsound.github.io/cuju-icons-fluent/> ([English source](docs/index.md), [简体中文源码](docs/zh/index.md)). Building the bilingual site locally into `site/` requires [`uv`](https://docs.astral.sh/uv/):

```bash
bash scripts/build-docs.sh
```

## Architecture

The library is pure: it depends only on `cuju` and the zero-dependency `codec/` base package, and needs no capabilities (`caps = []`). Everything that touches the network or the file system lives in a separate generator package, `tools/icon_gen/`, which depends one-way on `codec/` (zero cycle with `cuju.icons.fluent`).

- [`codec/`](codec/) (`package cuju.icons.fluent.codec`) — Zero-dependency shared protocol package containing `FluentSystemIconStyle`, 5-bit printable ASCII wire constants, varuint/zigzag helpers, literal escaping, and the framework-independent raw decoder (`fluentIconDecodeRawBytes`).
- [`src/decoder.clvr`](src/decoder.clvr) — Pure-Clever Cuju adapter decoding `cuju.icons.fluent.codec` streams into Cuju `PathVerb` / `SvgPathCmds` with zero-copy `.share()` single-layer extraction.
- [`src/svg_emit.clvr`](src/svg_emit.clvr) — Compact UTF-8 SVG `d="..."` serializer (`fluentIconCmdsToSvgBytes`) for `PaintSink`.
- [`src/types.clvr`](src/types.clvr) — Core data types (`FluentIconMeta`, `FluentSystemIcon`), `fluentSystemIconWithMirroredRtl`, and memoized `Ui` drawing extensions (`fluentSystemIcon`, `fluentSystemIconDrawAt`) emitting triangulated filled paths on `GpuScene` and `DefinePath` + `DrawPath` on `PaintSink`.
- [`src/generated/`](src/generated/) — Split generated Clever modules: pure named icon accessor modules (`icons_*.clvr`), separated per-bucket icon & metadata dispatch (`catalog_buckets.clvr`), and top-level catalog dispatch (`catalog_index.clvr`).
- [`src/catalog.clvr`](src/catalog.clvr) — Runtime catalog API (`fluentIconCatalogCount`, `fluentIconCatalogMetaAt`, `fluentIconCatalogAt`, `fluentIconCatalogIndexOf`, `fluentIconCatalogFind`, `fluentIconCatalogSearch`) that searches lightweight `FluentIconMeta` first and constructs full `FluentSystemIcon` values only on match.
- [`src/lib.clvr`](src/lib.clvr) — Public package facade (`package cuju.icons.fluent`) re-exporting all generated icon accessors, `FluentSystemIconStyle`, decoder/SVG emitter functions, catalog APIs, and `Ui` helpers.
- [`tools/icon_gen/`](tools/icon_gen/) — Standalone pure-Clever generator package (`cuju.icons.fluent.gen`) that writes `src/generated/`. It uses `codec/`, `cuju`'s SVG path parser, and the official `web`, `gzip`, `tar`, and `crypto` packages to fetch (or read offline via `--archive`, `--ca-cert`, `--manifest`), unpack, verify, and emit icons.

## Usage

Add `cuju-icons-fluent` to your `clever.toml`:

```toml
[deps]
cuju = { path = "../cuju" }
"cuju.icons.fluent" = { path = "../cuju-icons-fluent" }
```

Import and draw icons in Cuju `Ui` builders:

```clever
import cuju.*
import cuju.icons.fluent.*

fun myToolbar(ui: &mut Ui) {
  ui.row(Style(id = "toolbar", gap = 8.0f32, align = Align.Center)) {
    // Draws at the icon's native viewBox size (20px) with theme foreground color
    fluentSystemIcon("add", fluentIconAdd20Regular())
    // Explicit size and RGBA8 color
    fluentSystemIcon("star", fluentIconStar20Filled(), 24.0f32, 0xffb9_00ffu32)
    // Automatically mirrors horizontally when `ui.st.isRtl == true`
    fluentSystemIcon("reply", fluentIconArrowReply20Regular())
    // Paint directly into a pre-allocated sub-rectangle
    val slot = allocRect(16.0f32, 16.0f32)
    fluentSystemIconDrawAt(fluentIconSettings16Regular(), slot)
  }
}
```

### Runtime Catalog Lookup & Search

```clever
val count = fluentIconCatalogCount()
val iconOpt = fluentIconCatalogFind("CheckmarkCircle20Filled")
val matches = fluentIconCatalogSearch("chevron", Some(FluentSystemIconStyle.Regular))
```

### Direct Decoding to `SvgPathCmds`

```clever
val icon = fluentIconAdd20Regular()
val cmds = fluentIconDecodePath(icon.encoded, icon.size.toF32(), false)
val layers = fluentIconDecodeLayers(icon.encoded, icon.size.toF32(), false)
```

## Regenerating Icons

`tools/icon_gen` downloads the pinned Microsoft Fluent UI System Icons 1.1.347 archive directly from GitHub and computes two SHA-256 hashes: one of the archive and one of the extracted files. The content hash must match its pinned value or nothing is generated. An archive hash mismatch is only reported, because GitHub may compress the same commit differently later.

Build the generator, then run it from the repository root:

```bash
(cd tools/icon_gen && clever build --release --platform linux-x86_64)
```

If the build reports that `cuju`'s trust surface changed, review the change and run `(cd tools/icon_gen && clever lock --accept)`.

```bash
# Only download and verify the icons (cached in artifacts/fluent-icons/1.1.347)
./tools/icon_gen/build/linux-x86_64/icon_gen fetch

# Default curated set: 571 common control and app icons in Regular, Filled, and Light
./tools/icon_gen/build/linux-x86_64/icon_gen generate

# Filter by name and cap the count
./tools/icon_gen/build/linux-x86_64/icon_gen generate --filter '^Add|^Home|^Arrow|^Chevron' --limit 120

# The complete monochrome square catalog (20,922 icons)
./tools/icon_gen/build/linux-x86_64/icon_gen generate --all --buckets 26
```

`generate` fetches the icons first if needed and replaces the modules in `src/generated/`; pass `--out <path>` to write elsewhere. `tests/icons_smoke.clvr` expects the curated set.

`--filter` is case-insensitive and is not a regular expression. `|` separates alternatives, and each one is a substring (`arrow`), a glob over the whole name (`Add*Filled`), or anchored with `^` and/or `$` (`^arrow`, `light$`). Parentheses are not supported. See `icon_gen --help` for all options.

## Verification

Run the full reproducible verification suite (formatting, type/ownership checks, codec tests and zero-trap checks, and offline library + generator smoke tests):

```bash
./scripts/verify.sh
```

If `tools/icon_gen`'s Clever registry dependencies are not yet in your local Clever store (`~/.clever/store`), fetch them first with `./scripts/fetch-icon-gen-deps.sh` (or `(cd tools/icon_gen && clever-pkg fetch)`).

Individual commands (library, from the repository root):

```bash
clever fmt --check codec/src/*.clvr src/lib.clvr src/types.clvr src/decoder.clvr src/svg_emit.clvr src/catalog.clvr src/generated/*.clvr tests/icons_smoke.clvr
clever check codec/src/lib.clvr
clever check src/lib.clvr
clever checks codec/src/lib.clvr --input
clever checks src/decoder.clvr --input
clever checks src/svg_emit.clvr --input
clever run tests/icons_smoke.clvr iconsSmoke        # prints 1
```

Generator, from `tools/icon_gen/`:

```bash
clever fmt --check src/*.clvr tests/*.clvr
clever check src/main.clvr
clever run tests/core_tests.clvr coreSmoke          # prints 1
clever run tests/fetcher_tests.clvr fetcherSmoke    # prints 1
```

## License & Attribution

`cuju-icons-fluent`'s own code is licensed under the MIT License ([`LICENSE`](LICENSE)).

- Vector icon outlines in `src/generated/*.clvr` are derived from Microsoft Fluent UI System Icons 1.1.347 (`6c2c9075cf8952ef48369b2475233b6e9761efed`), Copyright (c) 2020 Microsoft Corporation, licensed under the MIT License.
- Portions of `codec/src/lib.clvr` and `tools/icon_gen/src/{svg_parser,naming,fetcher}.clvr` are ported or adapted from Fuju (`https://github.com/eimsound/Fuju`), licensed under the Apache License, Version 2.0 ([`LICENSES/Apache-2.0.txt`](LICENSES/Apache-2.0.txt)).
- Verification and CI scripts are adapted from Cuju (`Copyright (c) 2026 Cuju contributors`), licensed under the MIT License.

See [`NOTICE`](NOTICE) and [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md) for complete third-party notices and provenance details.
