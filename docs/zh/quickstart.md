# 快速上手

将 `cuju.icons.fluent` 引入 Cuju 项目，在 `Ui` 构建器中绘制图标，并运行本地验证套件。

## 环境准备

- **Clever `0.3.0`。** 仓库在 `clever-toolchain`、`codec/clever-toolchain` 与 `tools/icon_gen/clever-toolchain` 中固定为 Clever `0.3.0`。在 Linux `x86_64` 或 `arm64` 上，可直接运行 `scripts/install-clever.sh` 安装经 SHA-256 校验的工具链：

    ```bash
    bin_dir=$(./scripts/install-clever.sh)
    export PATH="$bin_dir:$PATH"
    clever --version
    ```

- **同级 `cuju` 仓库。** `clever.toml` 与 `tools/icon_gen/clever.toml` 均按相对路径引用 `cuju`，需将 `cuju` 放在 `cuju-icons-fluent` 的同级目录：

    ```text
    workspace/
      cuju/
      cuju-icons-fluent/
    ```

- **`tools/icon_gen` 的注册表依赖。** 仅在运行完整验证或重新生成图标时，需要 `tools/icon_gen` 固定的 6 个 Clever 注册表包。执行下方脚本可按字节数与 SHA-256 校验后拉取到 `~/.clever/store`（或 `$CLEVER_CACHE/store`）：

    ```bash
    ./scripts/fetch-icon-gen-deps.sh
    ```

## 添加包依赖

在应用的 `clever.toml` 中声明 `cuju` 与 `"cuju.icons.fluent"`：

```toml
[deps]
cuju = { path = "../cuju" }
"cuju.icons.fluent" = { path = "../cuju-icons-fluent" }
```

图标库在运行时不需要任何系统能力。在仓库清单中，根目录 `clever.toml` 为依赖项 `"cuju.icons.fluent.codec"` 声明了 `caps = []`，而 `codec/clever.toml` 仅声明了包名。

## 在 Cuju UI 中绘制图标

导入 `cuju.*` 与 `cuju.icons.fluent.*`。目录中的每个图标都对应一个强类型访问器 `fluentIcon<ExportName>()`，例如 `fluentIconAdd20Regular()` 与 `fluentIconStar20Filled()`。

```clever
import cuju.*
import cuju.icons.fluent.*

fun myToolbar(ui: &mut Ui) {
  ui.row(Style(id = "toolbar", gap = 8.0f32, align = Align.Center)) {
    // 按图标原生 20 px viewBox 尺寸和当前主题前景色绘制
    fluentSystemIcon("add", fluentIconAdd20Regular())

    // 指定 24 px 尺寸与显式 RGBA8 着色
    fluentSystemIcon("star", fluentIconStar20Filled(), 24.0f32, 0xffb9_00ffu32)

    // 当 ui.st.isRtl 为 true 时自动水平镜像
    fluentSystemIcon("reply", fluentIconArrowReply20Regular())

    // 直接绘制到已分配的矩形区域，不推进布局游标
    val slot = allocRect(16.0f32, 16.0f32)
    fluentSystemIconDrawAt(fluentIconSettings16Regular(), slot)
  }
}
```

## 运行时按名称查找与搜索

当图标名来自配置或图标选择器时，可通过运行时目录查找，无需写死访问器函数。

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

`fluentIconCatalogFind` 在按字节序排列的元数据表上执行 `O(log N)` 二分查找，命中精确名称后才构造 `FluentSystemIcon`。`fluentIconCatalogSearch` 在元数据上按不区分大小写的 ASCII 子串匹配，并支持按 `FluentSystemIconStyle` 过滤。

## 直接解码路径几何

如需在 `Ui` 之外读取或复用图标轮廓，可直接调用 `fluentIconDecodePath` 或 `fluentIconDecodeLayers`：

```clever
import cuju.*
import cuju.icons.fluent.*

fun decodeExample(): SvgPathCmds {
  val icon = fluentIconAdd20Regular()
  fluentIconDecodePath(icon.encoded, icon.size.toF32(), false)
}
```

## 验证本地仓库

在 `cuju-icons-fluent` 根目录运行完整验证脚本：

```bash
./scripts/verify.sh
```

`scripts/verify.sh` 按顺序执行以下五个阶段，遇到首个失败即停止：

| 阶段 | 检查内容 |
| --- | --- |
| `prereqs` | 校验三处清单固定的 Clever `0.3.0` 工具链、同级 `../cuju`、`tools/icon_gen` 本地 store 依赖及必需 CLI 工具 |
| `fmt` | 对所有受跟踪 `.clvr` 文件运行 `clever fmt --check` |
| `check` | 对 `codec/`、`src/`、`tests/` 与 `tools/icon_gen/` 运行 `clever check` |
| `codec` | `codec/src/lib.clvr` 类型检查、编解码往返单元测试、`fluentIconZigZagRoundTrip` 与 `fluentIconVerbCoordCountEven` 各 100 轮属性测试，以及 `total: 0 sites` 零陷阱校验 |
| `tests` | `src/decoder.clvr` 与 `src/svg_emit.clvr` 的 `total: 0 sites` 校验，以及离线冒烟测试 `iconsSmoke`、`coreSmoke`、`fetcherSmoke` |

可按需指定阶段名称或通过环境变量限制并发度：

```bash
./scripts/verify.sh --list
CUJU_ICONS_VERIFY_JOBS=2 ./scripts/verify.sh prereqs fmt
```

安装 `uv` 后，可在本地将双语文档站点构建到 `site/`：

```bash
bash scripts/build-docs.sh
```

## 后续阅读

- 阅读[目录与渲染](catalog-and-rendering.md)，了解完整公开 API、RTL 镜像规则、透明色行为与记忆化机制。
- 阅读[生成器与编解码](generator-and-codec.md)，了解自定义图标子集生成方式与线协议细节。
