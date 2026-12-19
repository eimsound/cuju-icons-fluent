# Catalog and rendering

`cuju.icons.fluent` exposes typed icon accessors, a runtime catalog, multi-layer path decoders, and dual-backend `Ui` drawing helpers.

## Public API overview

`src/lib.clvr` exports the package `cuju.icons.fluent`. It re-exports `DecodedIconLayer`, `FluentSystemIconStyle`, and `fluentIconUnZigZag` from `cuju.icons.fluent.codec`, along with all generated `fluentIcon<ExportName>()` accessors from `src/generated/`.

### Core types and drawing helpers (`src/types.clvr`)

| Symbol | Signature or fields | Role |
| --- | --- | --- |
| `FluentSystemIconStyle` | `Regular = 0`, `Filled = 1`, `Light = 2` | Style enum backed by `U8` |
| `FluentIconMeta` | `name: String`, `size: U32`, `style: FluentSystemIconStyle` | Lightweight catalog metadata without path geometry |
| `FluentSystemIcon` | `name: String`, `size: U32`, `style: FluentSystemIconStyle`, `mirroredWhenRtl: Bool`, `encoded: String` | Full icon value with encoded path stream |
| `fluentSystemIconDefaultColor` | `(mode: ThemeMode): U32` | Fallback foreground color when no theme foreground color is set |
| `fluentSystemIconWithMirroredRtl` | `(icon: &FluentSystemIcon, mirrored: Bool): FluentSystemIcon` | Returns a copy with an overridden `mirroredWhenRtl` flag |
| `fluentSystemIconDraw` | `(ui: &mut Ui, id: String, icon: &FluentSystemIcon, sizePixels: F32 = 0.0f32, colorRgba8: U32? = null, accessibleName: String = "")` | Free function that allocates a square box, memoizes the leaf, records an `A11yRole.Image` node, and draws the icon |
| `fluentSystemIconPaintAt` | `(ui: &mut Ui, icon: &FluentSystemIcon, bounds: Rect, colorRgba8: U32? = null)` | Free function that scales and centers the icon inside `bounds` without advancing the layout cursor |
| `ui.fluentSystemIcon` | `(&mut this, id: String, icon: &FluentSystemIcon, sizePixels: F32 = 0.0f32, colorRgba8: U32? = null, accessibleName: String = "")` | `Ui` extension method forwarding to `fluentSystemIconDraw` |
| `ui.fluentSystemIconDrawAt` | `(&mut this, icon: &FluentSystemIcon, bounds: Rect, colorRgba8: U32? = null)` | `Ui` extension method forwarding to `fluentSystemIconPaintAt` |

### Runtime catalog (`src/catalog.clvr`)

The generated catalog stores icons in byte-ordinal order by official export name.

| Function | Signature | Behavior |
| --- | --- | --- |
| `fluentIconCatalogCount` | `(): U64` | Returns the compiled icon count, `571` in the default build |
| `fluentIconCatalogMetaAt` | `(index: U64): FluentIconMeta?` | Returns lightweight metadata at `index`, or `null` if out of range |
| `fluentIconCatalogAt` | `(index: U64): FluentSystemIcon?` | Returns the full icon at `index`, or `null` if out of range |
| `fluentIconCatalogIndexOf` | `(name: &String): U64?` | Binary searches `FluentIconMeta` by exact name in `O(log N)` time |
| `fluentIconCatalogFind` | `(name: &String): FluentSystemIcon?` | Looks up an exact export name such as `"CheckmarkCircle20Filled"` |
| `fluentIconCatalogSearch` | `(query: &String, styleFilter: FluentSystemIconStyle? = null): Buf<FluentSystemIcon>` | Scans metadata with case-insensitive ASCII substring matching and optional style filtering, then materializes matching icons |

Passing `""` as `query` to `fluentIconCatalogSearch` returns every icon matching `styleFilter`, or the entire catalog when `styleFilter` is `null`.

### Decoder and SVG emitter (`src/decoder.clvr`, `src/svg_emit.clvr`)

| Symbol | Signature | Behavior |
| --- | --- | --- |
| `DecodedIconPath` | `verbs: Buf<PathVerb>`, `coordinates: Buf<F32>`, `layers: Buf<DecodedIconLayer>`, `ok: Bool` | Multi-layer decoded geometry using Cuju `PathVerb` |
| `fluentIconDecodeLayers` | `(encoded: &String, viewBoxSize: F32, mirrorX: Bool = false): DecodedIconPath` | Decodes all layers and optionally mirrors X coordinates |
| `fluentIconDecodeLayersBytes` | `(rawBytes: &Bytes, viewBoxSize: F32, mirrorX: Bool): DecodedIconPath` | Byte-slice variant of `fluentIconDecodeLayers` |
| `fluentIconDecodePath` | `(encoded: &String, viewBoxSize: F32 = 0.0f32, mirrorX: Bool = false): SvgPathCmds` | Decodes directly into Cuju `SvgPathCmds` |
| `fluentIconDecodePathBytes` | `(rawBytes: &Bytes, viewBoxSize: F32 = 0.0f32, mirrorX: Bool = false): SvgPathCmds` | Byte-slice variant of `fluentIconDecodePath` |
| `fluentIconLayerToSvgCmds` | `(decoded: &DecodedIconPath, layerIndex: U64): SvgPathCmds` | Extracts one layer as `SvgPathCmds`, using zero-copy `.share()` when the icon has one full layer |
| `fluentIconCmdsToSvgBytes` | `(commands: &SvgPathCmds): Bytes` | Serializes `SvgPathCmds` into compact UTF-8 SVG `d` bytes using `M`, `L`, `Q`, `C`, and `Z` |

`fluentIconCmdsToSvgBytes` clamps coordinate magnitudes to `100000.0f32`, rounds to 3 decimal places, and omits trailing fractional zeros.

## Styles and sizes

Microsoft Fluent UI System Icons uses three monochrome styles represented by `FluentSystemIconStyle`:

- `Regular`: outlined stroke-weight style, 285 icons in the default curated set.
- `Filled`: solid filled style, 285 icons in the default curated set.
- `Light`: thinner outlined style available on select larger icons, 1 icon in the default curated set, `Mail32Light`.

Every icon stores its square integer `size` in pixels, matching the upstream SVG `viewBox`. The default 571-icon catalog covers sizes `12`, `16`, `20`, `24`, `28`, `32`, and `48` pixels, with 410 icons at 20 pixels and 88 icons at 16 pixels.

With `ui.fluentSystemIcon`, passing `sizePixels <= 0.0f32` or a non-finite value uses `icon.size.toF32()`. If `icon.size == 0u32`, it falls back to `20.0f32`. Positive finite `sizePixels` values clamp to at least `1.0f32` and scale uniformly from the icon viewBox. With `ui.fluentSystemIconDrawAt`, the icon scales uniformly to the smaller side of `bounds`, clamped to at least `1.0f32`, and centers within `bounds`.

## Right-to-left mirroring and locale variants

Directional icons can flip horizontally when the UI runs in right-to-left layout.

1. **Upstream metadata.** During generation, `tools/icon_gen/src/naming.clvr` reads `directionType` from each icon group's `metadata.json`. An icon gets `mirroredWhenRtl = true` when `directionType == "mirror"` and the icon asset itself is not already specific to `ltr` or `rtl`. In the default curated catalog, 34 icons have `mirroredWhenRtl == true`, including `fluentIconArrowReply20Regular()`.
2. **Runtime reflection.** During rendering, `fluentSystemIconPaintAt` sets `mirrorX = icon.mirroredWhenRtl && ui.st.isRtl`. When `mirrorX` is `true` and `viewBoxSize > 0.0f32`, the decoder reflects every X coordinate with `x' = viewBoxSize - x` while keeping Y coordinates unchanged.
3. **Per-call override.** Call `fluentSystemIconWithMirroredRtl(icon, false)` to disable mirroring for a specific call site, or pass `true` to enable mirroring on a custom icon.

    ```clever
    val unmirroredReply = fluentSystemIconWithMirroredRtl(fluentIconArrowReply20Regular(), false)
    ui.fluentSystemIcon("reply.fixed", unmirroredReply)
    ```

4. **Locale and direction variants.** With `--all` or `--filter`, assets under locale directories such as `ko` or `sr-latn`, or direction directories such as `LTR` or `RTL`, keep a camelCase suffix after `_`. For example, `TextBold16Regular_ko` keeps the `_ko` suffix. Direction-specific icons always have `mirroredWhenRtl == false`.

## Color tinting and transparent colors

`fluentSystemIcon` and `fluentSystemIconDrawAt` accept `colorRgba8: U32? = null` in `0xRRGG_BBAA` order.

- **`null` color.** Omitting `colorRgba8` or passing `null` uses `ui.foregroundColor()`. If the active design system has not configured foreground colors, `fluentSystemIconDefaultColor(ui.st.themeMode)` supplies the fallback:
    - `ThemeMode.Light`: `0x0000_00e4u32`
    - `ThemeMode.Dark`: `0xffff_ffffu32`
    - `ThemeMode.HighContrast`: `0xffff_ffffu32`
- **Multi-layer opacity.** Each decoded layer carries an 8-bit `alpha` value. Layers with `alpha == 255u8` render with the resolved base color. Translucent layers multiply the base color alpha by `layer.alpha` with `premultiplyChannel`.
- **Transparent color handling.** Any zero-alpha color such as `0u32`, `Some(0u32)`, or `0x1234_5600u32` makes `fluentSystemIconPaintAt` return before decoding or emitting paint commands. Both `GpuScene` and `PaintSink` emit zero draw operations. `ui.fluentSystemIcon` still allocates the square layout box, records the retained memo entry, and pushes the accessibility node. Switching between `0u32` and `null` invalidates the memo key and triggers a repaint when `null` resolves to a color different from `0u32`.

## Dual-backend rendering and memoization

`cuju.icons.fluent` draws through Cuju's `ui.paintVectorPath` on both rendering modes:

- **`GpuScene`.** Each layer is flattened via `pathFlattenCommands` with `PATH_FLATTEN_TOLERANCE`, triangulated via `pathTriangulateFill`, and submitted as filled triangles.
- **`PaintSink`.** Each layer is serialized via `fluentIconCmdsToSvgBytes` and submitted so Cuju emits `PaintOp.DefinePath` and filled `PaintOp.DrawPath` with `isStroke == 0`.

To separate icon paths from low application-defined path IDs, `fluentSystemIconPathId` hashes a fixed seed, `icon.name`, `icon.encoded`, `icon.size`, `layerIndex`, and the `mirrored` flag. It masks the result to 30 bits and sets bit 30 with `0x4000_0000u32`. Including the payload and mirror flag distinguishes same-name icons with different geometry as well as LTR and RTL renderings in normal use. Because the ID keeps only 30 hash bits, collisions remain theoretically possible.

`ui.fluentSystemIcon` participates in Cuju's retained leaf memoization. It mixes `nodeId`, payload hash, and the effective mirror flag into `propertiesHash`, and mixes the resolved `color` and resolved `iconSize` into `appearanceHash`. When Cuju returns `RetainedDecision.ReuseMemo`, `fluentSystemIconDraw` replays the cached GPU span via `tryReplayLeafGpu` or retains the paint node via `tryRetainPaintNode`. If replay or retention fails, it falls back to a full rebuild and repaints the icon. In `tests/icons_smoke.clvr`, unchanged consecutive frames hit `RetainedDecision.ReuseMemo` with zero full rebuilds on both `GpuScene` and `PaintSink`.

## Verified zero-trap guarantees

The codec, Cuju decoder, and SVG emitter are checked statically with `clever checks --input` in both `scripts/verify.sh` and CI:

```bash
clever checks codec/src/lib.clvr --input
clever checks src/decoder.clvr --input
clever checks src/svg_emit.clvr --input
```

All three commands must report `total: 0 sites`. That output confirms that zero runtime trap sites remain for bounds, shift, or arithmetic checks in the decoding and serialization paths. `codec/src/lib.clvr` also includes two machine-checked laws:

- `fluentIconZigZagRoundTrip(value: U32)`: proven by Lean that `fluentIconZigZag(fluentIconUnZigZag(value)) == value.toU64()`.
- `fluentIconVerbCoordCountEven(code: U8)`: proven by the `bv` bitvector solver that every verb consumes an even number of scalar coordinates.
