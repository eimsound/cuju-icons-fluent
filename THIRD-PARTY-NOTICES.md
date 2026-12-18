# Third-Party Notices

`cuju-icons-fluent`'s own code is licensed under the MIT License ([`LICENSE`](LICENSE)). This file
lists the material in, or built into, `cuju-icons-fluent` that is not `cuju-icons-fluent`'s own,
under the license that material carries. Nothing here relicenses third-party material under the MIT
License.

This file is an inventory maintained alongside the repository. It is not legal advice. Where
provenance is not recorded, the entry says so instead of guessing.

There are two ways `cuju-icons-fluent` is distributed, and they carry different material:

- **Source** (this repository). Sections 1 and 2 apply.
- **Compiled packages and binaries** (an application compiling `cuju.icons.fluent` or
  `cuju.icons.fluent.codec`, or a compiled `icon_gen` binary). These compile in code from outside
  this repository as well. Section 3 lists them and their notices.

## 1. Third-party material in this repository

### 1.1 Microsoft Fluent UI System Icons 1.1.347 (MIT License)

| Files | `src/generated/icons_*.clvr`, `src/generated/catalog_buckets.clvr`, `src/generated/catalog_index.clvr`; embedded golden test payloads in `codec/src/lib.clvr` and `tools/icon_gen/tests/core_tests.clvr` |
|---|---|
| Upstream | Microsoft Fluent UI System Icons, <https://github.com/microsoft/fluentui-system-icons>, release `1.1.347` (commit `6c2c9075cf8952ef48369b2475233b6e9761efed`) |
| License | MIT License, Copyright (c) 2020 Microsoft Corporation ([`LICENSES/fluentui-system-icons.MIT.txt`](LICENSES/fluentui-system-icons.MIT.txt) and reproduced below) |
| Built into | Every application or library that compiles `cuju.icons.fluent` (`src/generated/*.clvr`, containing 571 curated monochrome square vector icons regenerated directly from the pinned 1.1.347 release by `tools/icon_gen`). |

```text
MIT License

Copyright (c) 2020 Microsoft Corporation

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### 1.2 Code ported and adapted from Fuju (Apache License 2.0)

| Files | `codec/src/lib.clvr`, `tools/icon_gen/src/svg_parser.clvr`, `tools/icon_gen/src/naming.clvr`, `tools/icon_gen/src/fetcher.clvr` |
|---|---|
| Upstream | Fuju, <https://github.com/eimsound/Fuju>, `src/Fuju/Graphics/VectorPath.Encoded.cs` and `tools/icons/fluent-icons.cs`; Fuju's `NOTICE` reads "Fuju / Copyright 2026 Tryanks". Audited against Fuju commit `98ecbcf`; the exact Fuju revision originally referenced when creating this repository is not recorded. |
| License | Apache-2.0 ([`LICENSES/Apache-2.0.txt`](LICENSES/Apache-2.0.txt)); Fuju's `NOTICE` is reproduced in [`NOTICE`](NOTICE). Each file carries an `SPDX-License-Identifier: MIT AND Apache-2.0` header with a source and modification notice naming its ported portions. |
| Changes | Translated from C# to Clever and adapted for `cuju-icons-fluent` by the `cuju-icons-fluent` contributors, with new Clever-specific data types, error handling, XML/CLI/manifest/CA parsing, and machine-checked proofs added alongside the ported logic. |
| Built into | `codec/src/lib.clvr` is compiled into every downstream application or library that depends on `cuju.icons.fluent` or `cuju.icons.fluent.codec`. `tools/icon_gen/src/*.clvr` is compiled into the standalone `icon_gen` generator binary only. |

Function-by-function comparison against Fuju at commit `98ecbcf` identified the following ported
and adapted portions (these remain under Apache-2.0; the newly written code around them in the same
files is offered under the MIT License):

| File | Ported / adapted from Fuju (`98ecbcf`) |
|---|---|
| `codec/src/lib.clvr` | 5-bit printable ASCII wire format (`ASCII_BASE = 63`, `CONT_BIT = 32`, `GROUP_MASK = 31`, `GROUP_BITS = 5`, `PRECISION = 1024`, verb opcodes `0..4`), `fluentIconDecodeRawBytes`, `fluentIconReadVarUint`, `fluentIconUnZigZag`, `fluentIconVerbPointCount`, `fluentIconVerbCoordCount` (from `src/Fuju/Graphics/VectorPath.Encoded.cs`: `FromEncoded`, `Read`, `UnZigZag`, `PointsOf`); `fluentIconEncodeRawLayers`, `fluentIconPushVarUint`, `fluentIconZigZag`, `fluentIconEscapeLiteral` (from `tools/icons/fluent-icons.cs`: `Encoder.Encode`, `Put`, `ZigZag`, `Literal`). Newly added in Clever (MIT): `FluentSystemIconStyle`, `RawIconLayer`, `DecodedIconLayer`, `DecodedIconRaw`, `fluentIconEncodeRaw`, `fluentIconDecodeRaw`, Lean/`bv` proofs, and unit test. |
| `tools/icon_gen/src/svg_parser.clvr` | `svgIconParse` (monochrome walk and non-overlapping bounding-box layer merging), `readShape`, `readRect`, `clipCoversViewBox`, `clipReferenceId`, `boundsOf`, `boundsOverlap`, `boundsUnion`, `alphaByte` (from `tools/icons/fluent-icons.cs`: `SvgShape.TryReadMonochrome`, `SvgShape.ClipIsWholeBox`, `SvgShape.ExtractUrlId`, `Bounds.Of`/`Overlaps`/`Union`, `#212121`/`#242424` foreground allowlist, and banker's rounding). Newly added in Clever (MIT): the span-based XML scanner (`scanXml`, `scanAttributes`, helpers) and `SvgReject` reporting. |
| `tools/icon_gen/src/naming.clvr` | `fluentAssetClassify`, `fluentIconNameParse`, `fluentPascalCase`, `fluentCamelCase`, `joinWords`, `ordinalEnd`, `localeQualifier`, `fluentIconMirroredWhenRtl` (from `tools/icons/fluent-icons.cs`: `IsTaken`, `IconName.Parse`/`Export`/`CamelCase`/`UpperFirst`/`Words`, and mirroring rule `id.Direction is null && direction == "mirror"`, implementing Microsoft's official `fluentui-system-icons` naming rules). |
| `tools/icon_gen/src/fetcher.clvr` | `contentManifestSha256`, `assetsContentSha256`, `cacheIsVerified`, and the cache layout (`source.tar.gz`, `assets/`, `verified.txt`, `.partial` rename) and archive-vs-content SHA-256 verification flow in `fetchFluentIcons` (from `tools/icons/fluent-icons.cs`: `ContentHash`, `Fetch`, and pinned 1.1.347 source coordinates). Newly added in Clever (MIT): JSON manifest parsing (`parseSourceManifest`), PEM/DER CA parsing (`parseCaCertificateBytes`), pure-Clever gzip/tar extraction (`gunzipBytes`, `extractAssets`), and HTTPS client integration (`downloadArchive`). |

### 1.3 Verification and CI scripts adapted from Cuju (MIT License)

| Files | `scripts/install-clever.sh`, `scripts/fetch-icon-gen-deps.sh`, `scripts/verify.sh`, `.github/workflows/ci.yml` |
|---|---|
| Upstream | Cuju, `scripts/install-clever.sh`, `scripts/verify.sh`, `scripts/smoke.sh`, and `.github/workflows/ci.yml` |
| License | MIT License, Copyright (c) 2026 Cuju contributors ([`LICENSES/cuju.MIT.txt`](LICENSES/cuju.MIT.txt) and reproduced below) |
| Changes | Adapted for `cuju-icons-fluent`'s packages, checks, offline smoke suites, checksum-pinned `tools/icon_gen` registry dependency fetching, non-destructive log directory layout, and sibling `cuju` checkout in CI. |

```text
MIT License

Copyright (c) 2026 Cuju contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### 1.4 Embedded public X.509 CA certificate

| File | `tools/icon_gen/src/fetcher.clvr` (`githubIssuerCertificate`) |
|---|---|
| Upstream | Sectigo Public Server Authentication CA DV E36, <http://crt.sectigo.com/SectigoPublicServerAuthenticationCADVE36.crt> (DER SHA-256 `873f0ba80e3ac222656dfd04158cc15c2927d42d5d05f01dee4a47eb43a916df`, valid until 2036-03-21) |
| Purpose | Public intermediate CA trust anchor used by `icon_gen` to verify TLS connections to `codeload.github.com` (overridable via `--ca-cert` or bypassed offline via `--archive`). |

## 2. Other references and audited comparisons

All other tracked files in this repository were audited against Fuju at commit `98ecbcf`
(`src/Fuju.Icons.Fluent/` and `tools/icons/fluent-icons.cs`) and against Cuju:

- **Remaining runtime, test, and generator files (MIT, `cuju-icons-fluent`):**
  - `src/decoder.clvr`, `src/svg_emit.clvr`, `src/types.clvr`, `src/catalog.clvr`, `src/lib.clvr`,
    and `tests/icons_smoke.clvr` were written in Clever for Cuju's `SvgPathCmds`, `GpuScene`, and
    `PaintSink` APIs. `src/decoder.clvr` is a thin adapter over `codec/src/lib.clvr` (1.2).
    `src/catalog.clvr` and `fluentSystemIconWithMirroredRtl` follow the general API concepts of
    Fuju's `FluentIconCatalog` and `WithMirroredWhenRightToLeft()`, without porting Fuju's C#
    implementation (Fuju's `FluentIconCatalog.cs` uses a 12-byte packed binary record table, while
    `src/catalog.clvr` performs binary search over Clever metadata dispatchers).
  - `tools/icon_gen/src/encoder.clvr` is a thin adapter mapping `cuju.PathVerb` onto
    `codec/src/lib.clvr` (1.2).
  - `tools/icon_gen/src/codegen.clvr`, `tools/icon_gen/src/cli.clvr`,
    `tools/icon_gen/src/files.clvr`, `tools/icon_gen/src/main.clvr`,
    `tools/icon_gen/tests/core_tests.clvr`, and `tools/icon_gen/tests/fetcher_tests.clvr` are
    written in Clever for this repository (note: `tools/icon_gen/tests/core_tests.clvr` embeds
    golden SVG and encoded icon payloads derived from Microsoft Fluent UI System Icons 1.1.347,
    covered by section 1.1).
  - `tools/icon_gen/src/curated.clvr`: the 149-entry `curatedGalleryAndCoreIcons()` list
    originated as the set of Microsoft Fluent UI System Icons export names referenced across Fuju's
    Gallery and `ControlGlyph.All`, expanded with Cuju-specific `curatedControlStems16()`,
    `curatedStems20()`, and `curatedExtras24()` icon name lists and a glob/filter selector.
- **Microsoft `@fluentui/react-icons` / `fluentui-system-icons` conventions:** icon export naming
  follows Microsoft's official `importer/generate.js` and `importer/icon-name.js` rules (including
  lodash `camelCase` ordinal word-splitting behavior).

## 3. Material compiled into binaries and downstream packages

A binary or downstream application compiled with `cuju-icons-fluent` contains, besides
`cuju-icons-fluent`'s own MIT code, the components below. Each keeps its own license.

### 3.1 Section 1 material

- **Microsoft Fluent UI System Icons 1.1.347 (1.1):** encoded outlines from `src/generated/*.clvr`
  are compiled into applications using `cuju.icons.fluent`. Binary distributions must preserve
  Microsoft's MIT copyright and permission notice ([`LICENSES/fluentui-system-icons.MIT.txt`](LICENSES/fluentui-system-icons.MIT.txt)).
- **Fuju-derived Apache-2.0 code (1.2):** `codec/src/lib.clvr` is compiled into applications using
  `cuju.icons.fluent` or `cuju.icons.fluent.codec`, and `tools/icon_gen/src/{svg_parser,naming,fetcher}.clvr`
  are compiled into `icon_gen` binaries. Distributions containing compiled output from these files
  must carry [`NOTICE`](NOTICE) and [`LICENSES/Apache-2.0.txt`](LICENSES/Apache-2.0.txt).

### 3.2 `cuju` dependency

`clever.toml` and `tools/icon_gen/clever.toml` depend on `cuju` (`../cuju` / `../../../cuju`).
Cuju's own code is MIT-licensed (`Copyright (c) 2026 Cuju contributors`), and Cuju's own
`THIRD-PARTY-NOTICES.md` and `NOTICE` list third-party components compiled into Cuju-based
binaries.

### 3.3 Official CleverLang registry packages (`tools/icon_gen` only)

`tools/icon_gen/clever.toml` pins the following CleverLang registry packages (and their transitive
dependencies), which are used only by the offline/CLI generator `tools/icon_gen` and are **not**
dependencies of `cuju.icons.fluent` or `cuju.icons.fluent.codec`:

- `web@0.2.0` (`sha256:adea95b2c3de6f9c01c66d74f5210407e8c5881b856d9e5fbf10e73172d0e584`): `Apache-2.0 WITH LLVM-exception`. Its `NOTICE` reads "clever-web, an HTTP client for CleverLang (package `web`) / Copyright 2026 betterclever". `webClient()` initializes its trust store from `https`'s `defaultAnchors()`, and `tools/icon_gen/src/fetcher.clvr` adds the Sectigo CA via `.trust(...)` (retaining those default Google Trust Services WE1 and WE2 anchors alongside Sectigo).
- `https@0.2.0` (`sha256:b76f51c1191a76db47ff219085bb742e5caba295b8d328869ab7c635fb21d3bd`, transitive via `web`): `Apache-2.0 WITH LLVM-exception`. Its `NOTICE` reads "clever-https, HTTPS connections for CleverLang (package `https`) / Copyright 2026 betterclever", and records under Third-party material that `src/anchors/anchors.clvr` embeds the public X.509 certificates of Google Trust Services' ECDSA P-256 issuing CAs WE1 and WE2 (<https://pki.goog/repository/>, valid until 2029-02-20) as default trust anchors.
- `tls13@0.2.0` (`sha256:ee5a5c40d8490f556fdaafbbda734addeaf413164f18889ad2cc3ca796e906b9`, transitive via `https`, <https://github.com/cleverlang/clever-tls13>): `Apache-2.0 WITH LLVM-exception`. Its `NOTICE` reads "clever-tls13, TLS 1.3 in CleverLang / Copyright 2026 betterclever" (and also notes IETF Trust RFC 8448 example handshake traces in `tests/vectors/rfc8448-*.txt`, which are used by its test suite only and are not included in the published `0.2.0` package archive).
- `gzip@0.2.0` (`sha256:5d4e400360857df1d0e41e4d6b98c0dfc7de0e4744b027eb44348c215e3ff375`): no `license` field in `clever-pkg.toml` and no `LICENSE` or `NOTICE` file in the package archive (`clever-pkg.toml` notes `inflate from clever-png`); verify the package source and licensing before distributing `icon_gen` binaries.
- `tar@0.2.0` (`sha256:a497554fb823c6785a977eeb3bb95c614735329bfbc5e060fb84e443c30d196e`, <https://github.com/cleverlang/clever-tar>): `Apache-2.0 WITH LLVM-exception` declared in `clever-pkg.toml` (no separate `LICENSE` or `NOTICE` file in the package archive).
- `crypto@0.2.0` (`sha256:638a3a063fdc7f58702f1d75dfefb0c91a29ed7957553558733f9e8418c22b18`, <https://github.com/cleverlang/cleverlang>): `Apache-2.0 WITH LLVM-exception` declared in `clever-pkg.toml` (from CleverLang; no separate `LICENSE` or `NOTICE` file in the package archive).

Distributions of compiled `icon_gen` binaries should review the `LICENSE` and `NOTICE` files
shipped in the `web@0.2.0`, `https@0.2.0`, and `tls13@0.2.0` archives (including
`Copyright 2026 betterclever` and `https@0.2.0`'s notice for the embedded Google Trust Services
WE1 and WE2 certificates in `src/anchors/anchors.clvr`), as well as the upstream licensing of
`gzip@0.2.0`.

### 3.4 CleverLang standard library and runtime

Native and WebAssembly builds compile CleverLang's standard library and runtime into the program.
CleverLang is licensed under `Apache-2.0 WITH LLVM-exception`. Its `NOTICE` states that, under the
LLVM Exceptions, the parts of the standard library or runtime that the compiler embeds in a
compiled program may be redistributed in that program without carrying its license or notice, and
that third-party material keeps its own license. It lists one such item that a compiled program can
contain:

> simdutf (MIT License, Copyright 2021 The simdutf authors): the UTF-8 classification tables
> of the Keiser-Lemire lookup algorithm, used in the standard library's vector UTF-8
> validator. A program that compiles in this validator contains material under simdutf's MIT
> license.

A binary distribution of `icon_gen` or of an application built with `cuju-icons-fluent` should
therefore include `simdutf`'s notice (from CleverLang's `bench/utf8/NOTICE`):

```text
Copyright 2021 The simdutf authors

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

Check the CleverLang release you build with for its current `NOTICE`.

## 4. Keeping this file current

- When adding or updating icon data from another Microsoft Fluent UI System Icons release, update
  the release version, commit hash, and license text in section 1.1 and
  [`LICENSES/fluentui-system-icons.MIT.txt`](LICENSES/fluentui-system-icons.MIT.txt).
- When porting or adapting code from Fuju or any other third-party project, record it in section 1
  (not section 2), add `SPDX-License-Identifier` and `SOURCE NOTICE` headers to the affected files,
  update [`NOTICE`](NOTICE) if required by the upstream license, and place the upstream license
  text under `LICENSES/`.
- When updating pinned dependencies in `tools/icon_gen/clever.toml` or changing the CleverLang
  toolchain version in `clever-toolchain`, review sections 3.3 and 3.4 against the updated
  packages' and toolchain's `NOTICE` files.
