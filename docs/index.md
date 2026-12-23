# cuju-icons-fluent

`cuju-icons-fluent` packages Microsoft Fluent UI System Icons for [Cuju](https://github.com/eimsound/cuju) in pure Clever. The runtime library requires no system capabilities, decodes compact printable ASCII path streams into Cuju vector geometry without runtime traps, and renders on both `GpuScene` and `PaintSink`.

The default repository ships 571 curated monochrome square icons generated from Microsoft Fluent UI System Icons release `1.1.347`, commit `6c2c9075cf8952ef48369b2475233b6e9761efed`. All network and filesystem work stays in the standalone `tools/icon_gen` package, which regenerates `src/generated/` for custom subsets or for the full 20,922-icon catalog.

## Architecture

The repository separates runtime rendering, shared codec logic, and offline code generation into three Clever packages with one-way dependencies.

```mermaid
flowchart LR
  subgraph Offline["Offline generator (tools/icon_gen)"]
    SRC["Microsoft Fluent UI System Icons 1.1.347 archive"]
    FETCH["fetcher.clvr: HTTPS or local --archive + SHA-256 check"]
    PARSE["svg_parser.clvr + naming.clvr: monochrome SVG & export names"]
    ENC["encoder.clvr + codegen.clvr: 5-bit ASCII wire encoding"]
  end

  subgraph Shared["Shared protocol (codec/)"]
    CODEC["cuju.icons.fluent.codec: wire constants, varuint/zigzag, raw codec"]
  end

  subgraph Runtime["Runtime library (cuju.icons.fluent, no capabilities)"]
    GEN["src/generated/*.clvr: 8 icon buckets + catalog dispatch"]
    CAT["src/catalog.clvr: metadata search & O(log N) lookup"]
    DEC["src/decoder.clvr: SvgPathCmds & zero-copy single-layer decode"]
    EMIT["src/svg_emit.clvr + src/types.clvr: Ui helpers & memoized draw"]
  end

  subgraph Backends["Cuju render backends"]
    GPU["GpuScene: flattened & triangulated path fills"]
    PAINT["PaintSink: DefinePath & DrawPath SVG ops"]
  end

  SRC --> FETCH
  FETCH --> PARSE
  PARSE --> ENC
  ENC --> CODEC
  ENC --> GEN
  GEN --> CAT
  GEN --> DEC
  CODEC --> DEC
  DEC --> EMIT
  EMIT --> GPU
  EMIT --> PAINT
```

- **Pure runtime library.** Package `cuju.icons.fluent` needs no runtime capabilities and has no network, clock, or filesystem access. Its root `clever.toml` depends only on `cuju` and on `"cuju.icons.fluent.codec"` with `caps = []`, while `codec/clever.toml` declares only the package name.
- **Split generated modules.** `src/generated/` splits the 571 curated icons across 8 named accessor modules, `icons_00_a_a.clvr` through `icons_07_t_z.clvr`, alongside `catalog_buckets.clvr` and `catalog_index.clvr`. Keeping accessors separate from catalog dispatch keeps Clever compilation fast.
- **Metadata-first catalog.** `src/catalog.clvr` searches lightweight `FluentIconMeta` values first and allocates full `FluentSystemIcon` records only when a lookup or search matches.
- **Zero-trap decoding.** `clever checks --input` reports `total: 0 sites` for `codec/src/lib.clvr`, `src/decoder.clvr`, and `src/svg_emit.clvr`.

## Default curated catalog

The checked-in `src/generated/` modules contain 571 icons totaling 170,987 encoded bytes across 8 bucket files.

| Dimension | Breakdown in default catalog |
| --- | --- |
| Styles | 285 `Regular`, 285 `Filled`, 1 `Light` (`Mail32Light`) |
| Sizes | 12 pixels: 36, 16 pixels: 88, 20 pixels: 410, 24 pixels: 30, 28 pixels: 2, 32 pixels: 3, 48 pixels: 2 |
| RTL mirroring | 34 icons have `mirroredWhenRtl == true` |
| Upstream source | Microsoft Fluent UI System Icons `1.1.347`, commit `6c2c9075cf8952ef48369b2475233b6e9761efed` |
| Clever toolchain | `0.4.2`, pinned in `clever-toolchain`, `codec/clever-toolchain`, and `tools/icon_gen/clever-toolchain` |

## Upstream icons and licensing

- Code written for `cuju-icons-fluent` uses the MIT License. See [LICENSE](https://github.com/eimsound/cuju-icons-fluent/blob/main/LICENSE).
- Vector outlines in `src/generated/*.clvr` come from Microsoft Fluent UI System Icons `1.1.347`, Copyright (c) 2020 Microsoft Corporation, under the MIT License.
- Wire codec, SVG parsing, naming, and content-manifest hashing routines in `codec/src/lib.clvr` and `tools/icon_gen/src/{svg_parser,naming,fetcher}.clvr` are ported or adapted from [Fuju](https://github.com/eimsound/Fuju) under the Apache License, Version 2.0.
- Full third-party and binary distribution notices live in [NOTICE](https://github.com/eimsound/cuju-icons-fluent/blob/main/NOTICE) and [THIRD-PARTY-NOTICES.md](https://github.com/eimsound/cuju-icons-fluent/blob/main/THIRD-PARTY-NOTICES.md).

## Documentation map

| Guide | Contents |
| --- | --- |
| [Quickstart](quickstart.md) | Prerequisites, `clever.toml` setup, drawing icons by typed accessor or catalog lookup, and running `scripts/verify.sh` |
| [Catalog and rendering](catalog-and-rendering.md) | Public API reference, styles and sizes, RTL mirroring, color tinting and transparent colors, dual-backend rendering, and zero-trap verification |
| [Generator and codec](generator-and-codec.md) | Building and running `tools/icon_gen`, CLI options, SHA-256 verification, the 5-bit printable ASCII wire format, and binary distribution notices |
