# Quickstart

Add `cuju.icons.fluent` to a Cuju project, render icons in a `Ui` builder, and run the verification suite.

## Prerequisites

- **Clever `0.3.0`.** The repository pins Clever `0.3.0` in `clever-toolchain`, `codec/clever-toolchain`, and `tools/icon_gen/clever-toolchain`. On Linux `x86_64` or `arm64`, install the checksum-verified toolchain with `scripts/install-clever.sh`:

    ```bash
    bin_dir=$(./scripts/install-clever.sh)
    export PATH="$bin_dir:$PATH"
    clever --version
    ```

- **Sibling `cuju` checkout.** Both `clever.toml` and `tools/icon_gen/clever.toml` reference `cuju` by relative path, so place `cuju` next to `cuju-icons-fluent`:

    ```text
    workspace/
      cuju/
      cuju-icons-fluent/
    ```

- **Registry packages for `tools/icon_gen`.** Only verification and icon regeneration need the six pinned Clever registry packages for `tools/icon_gen`. Fetch them into `~/.clever/store` or `$CLEVER_CACHE/store` with checksum verification:

    ```bash
    ./scripts/fetch-icon-gen-deps.sh
    ```

## Add the package dependency

Declare `cuju` and `"cuju.icons.fluent"` in your application `clever.toml`:

```toml
[deps]
cuju = { path = "../cuju" }
"cuju.icons.fluent" = { path = "../cuju-icons-fluent" }
```

At runtime, the icon library needs no capabilities. In the repository manifests, the root `clever.toml` sets `caps = []` on its `"cuju.icons.fluent.codec"` dependency, while `codec/clever.toml` declares only the package name.

## Draw icons in a Cuju UI

Import `cuju.*` and `cuju.icons.fluent.*`. Every icon in the catalog has a typed accessor function named `fluentIcon<ExportName>()`, such as `fluentIconAdd20Regular()` or `fluentIconStar20Filled()`.

```clever
import cuju.*
import cuju.icons.fluent.*

fun myToolbar(ui: &mut Ui) {
  ui.row(Style(id = "toolbar", gap = 8.0f32, align = Align.Center)) {
    // Draws at the native 20 px viewBox size with the theme foreground color
    fluentSystemIcon("add", fluentIconAdd20Regular())

    // Draws at 24 px with an explicit RGBA8 tint
    fluentSystemIcon("star", fluentIconStar20Filled(), 24.0f32, 0xffb9_00ffu32)

    // Mirrors horizontally when ui.st.isRtl is true
    fluentSystemIcon("reply", fluentIconArrowReply20Regular())

    // Paints inside a pre-allocated rectangle without advancing layout
    val slot = allocRect(16.0f32, 16.0f32)
    fluentSystemIconDrawAt(fluentIconSettings16Regular(), slot)
  }
}
```

## Look up icons at runtime

When icon names come from configuration or a picker, look them up through the runtime catalog instead of calling a typed accessor directly.

```clever
import cuju.*
import cuju.icons.fluent.*

fun drawNamedIcon(ui: &mut Ui, iconName: &String) {
  val icon = fluentIconCatalogFind(iconName)
  if (icon != null) {
    ui.fluentSystemIcon("dynamic.icon", icon, 20.0f32)
  }
}

fun searchRegularChevrons(): Buf<FluentSystemIcon> =
  fluentIconCatalogSearch("chevron", Some(FluentSystemIconStyle.Regular))
```

`fluentIconCatalogFind` runs binary search over the sorted catalog metadata in `O(log N)` time and constructs a `FluentSystemIcon` only if the exact name exists. `fluentIconCatalogSearch` scans metadata with a case-insensitive ASCII substring match and an optional `FluentSystemIconStyle` filter.

## Decode path geometry directly

To inspect or reuse icon contours outside `Ui`, call `fluentIconDecodePath` or `fluentIconDecodeLayers`:

```clever
import cuju.*
import cuju.icons.fluent.*

fun decodeExample(): SvgPathCmds {
  val icon = fluentIconAdd20Regular()
  fluentIconDecodePath(icon.encoded, icon.size.toF32(), false)
}
```

## Verify a local checkout

Run the full verification script from the `cuju-icons-fluent` repository root:

```bash
./scripts/verify.sh
```

`scripts/verify.sh` runs five ordered steps and stops on the first failure:

| Step | What it checks |
| --- | --- |
| `prereqs` | Pinned Clever `0.3.0` toolchain across all three manifests, sibling `../cuju`, `tools/icon_gen` store dependencies, and required CLI tools |
| `fmt` | `clever fmt --check` on every tracked `.clvr` file |
| `check` | `clever check` across `codec/`, `src/`, `tests/`, and `tools/icon_gen/` |
| `codec` | `codec/src/lib.clvr` type check, round-trip unit test, 100-input property tests for `fluentIconZigZagRoundTrip` and `fluentIconVerbCoordCountEven`, and `total: 0 sites` zero-trap check |
| `tests` | `total: 0 sites` checks on `src/decoder.clvr` and `src/svg_emit.clvr`, plus offline smoke suites `iconsSmoke`, `coreSmoke`, and `fetcherSmoke` |

To run selected steps or cap concurrency, pass step names and environment variables:

```bash
./scripts/verify.sh --list
CUJU_ICONS_VERIFY_JOBS=2 ./scripts/verify.sh prereqs fmt
```

With `uv` installed, build the bilingual documentation site locally into `site/`:

```bash
bash scripts/build-docs.sh
```

## Next steps

- Read [Catalog and rendering](catalog-and-rendering.md) for the full public API, RTL mirroring rules, transparent color handling, and memoization behavior.
- Read [Generator and codec](generator-and-codec.md) to regenerate custom icon subsets or inspect the wire format.
