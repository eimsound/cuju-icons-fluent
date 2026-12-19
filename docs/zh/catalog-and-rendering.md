# 目录与渲染

`cuju.icons.fluent` 提供强类型图标访问器、运行时目录、多图层路径解码器以及支持双后端的 `Ui` 绘制接口。

## 公开 API 概览

`src/lib.clvr` 作为 `cuju.icons.fluent` 的公开入口，从 `cuju.icons.fluent.codec` 重导出 `DecodedIconLayer`、`FluentSystemIconStyle` 与 `fluentIconUnZigZag`，并重导出 `src/generated/` 中的全部 `fluentIcon<ExportName>()` 访问器。

### 核心类型与绘制扩展（`src/types.clvr`）

| 符号 | 签名或字段 | 说明 |
| --- | --- | --- |
| `FluentSystemIconStyle` | `Regular = 0`, `Filled = 1`, `Light = 2` | 基于 `U8` 的风格枚举 |
| `FluentIconMeta` | `name: String`, `size: U32`, `style: FluentSystemIconStyle` | 不含编码路径数据的轻量目录元数据 |
| `FluentSystemIcon` | `name: String`, `size: U32`, `style: FluentSystemIconStyle`, `mirroredWhenRtl: Bool`, `encoded: String` | 包含编码路径流的完整图标对象 |
| `fluentSystemIconDefaultColor` | `(mode: ThemeMode): U32` | 未配置主题前景色时的回退颜色 |
| `fluentSystemIconWithMirroredRtl` | `(icon: &FluentSystemIcon, mirrored: Bool): FluentSystemIcon` | 返回覆盖 `mirroredWhenRtl` 标记的副本 |
| `fluentSystemIconDraw` | `(ui: &mut Ui, id: String, icon: &FluentSystemIcon, sizePixels: F32 = 0.0f32, colorRgba8: U32? = null, accessibleName: String = "")` | 自由函数：分配方形布局区域、参与叶节点记忆化、写入 `A11yRole.Image` 节点并绘制图标 |
| `fluentSystemIconPaintAt` | `(ui: &mut Ui, icon: &FluentSystemIcon, bounds: Rect, colorRgba8: U32? = null)` | 自由函数：在已有 `bounds` 内等比缩放并居中绘制，不推进布局游标 |
| `ui.fluentSystemIcon` | `(&mut this, id: String, icon: &FluentSystemIcon, sizePixels: F32 = 0.0f32, colorRgba8: U32? = null, accessibleName: String = "")` | `Ui` 扩展方法，转发至 `fluentSystemIconDraw` |
| `ui.fluentSystemIconDrawAt` | `(&mut this, icon: &FluentSystemIcon, bounds: Rect, colorRgba8: U32? = null)` | `Ui` 扩展方法，转发至 `fluentSystemIconPaintAt` |

### 运行时目录（`src/catalog.clvr`）

生成的图标目录按官方导出名的字节序升序排列。

| 函数 | 签名 | 行为 |
| --- | --- | --- |
| `fluentIconCatalogCount` | `(): U64` | 返回当前编译目录的图标总数，默认构建为 `571` |
| `fluentIconCatalogMetaAt` | `(index: U64): FluentIconMeta?` | 按下标返回轻量元数据，越界返回 `null` |
| `fluentIconCatalogAt` | `(index: U64): FluentSystemIcon?` | 按下标返回完整图标，越界返回 `null` |
| `fluentIconCatalogIndexOf` | `(name: &String): U64?` | 在 `FluentIconMeta` 上按精确名称执行 `O(log N)` 二分查找 |
| `fluentIconCatalogFind` | `(name: &String): FluentSystemIcon?` | 按官方导出名精确查找，例如 `"CheckmarkCircle20Filled"` |
| `fluentIconCatalogSearch` | `(query: &String, styleFilter: FluentSystemIconStyle? = null): Buf<FluentSystemIcon>` | 在元数据上执行不区分大小写的 ASCII 子串匹配与可选风格过滤，仅对命中项构造完整图标 |

向 `fluentIconCatalogSearch` 传入空字符串 `""` 时，会返回所有匹配 `styleFilter` 的图标；当 `styleFilter` 为 `null` 时返回整个目录。

### 解码器与 SVG 输出器（`src/decoder.clvr`、`src/svg_emit.clvr`）

| 符号 | 签名 | 行为 |
| --- | --- | --- |
| `DecodedIconPath` | `verbs: Buf<PathVerb>`, `coordinates: Buf<F32>`, `layers: Buf<DecodedIconLayer>`, `ok: Bool` | 基于 Cuju `PathVerb` 的多图层解码结果 |
| `fluentIconDecodeLayers` | `(encoded: &String, viewBoxSize: F32, mirrorX: Bool = false): DecodedIconPath` | 解码全部图层并按需水平镜像 X 坐标 |
| `fluentIconDecodeLayersBytes` | `(rawBytes: &Bytes, viewBoxSize: F32, mirrorX: Bool): DecodedIconPath` | 接受字节切片的 `fluentIconDecodeLayers` 变体 |
| `fluentIconDecodePath` | `(encoded: &String, viewBoxSize: F32 = 0.0f32, mirrorX: Bool = false): SvgPathCmds` | 直接解码为 Cuju `SvgPathCmds` |
| `fluentIconDecodePathBytes` | `(rawBytes: &Bytes, viewBoxSize: F32 = 0.0f32, mirrorX: Bool = false): SvgPathCmds` | 接受字节切片的 `fluentIconDecodePath` 变体 |
| `fluentIconLayerToSvgCmds` | `(decoded: &DecodedIconPath, layerIndex: U64): SvgPathCmds` | 提取单个图层为 `SvgPathCmds`；单图层完整图标通过 `.share()` 零拷贝返回 |
| `fluentIconCmdsToSvgBytes` | `(commands: &SvgPathCmds): Bytes` | 将 `SvgPathCmds` 序列化为紧凑的 UTF-8 SVG `d` 字节流（`M`、`L`、`Q`、`C`、`Z`） |

`fluentIconCmdsToSvgBytes` 会将坐标绝对值限幅在 `100000.0f32` 以内，四舍五入保留最多 3 位小数，并省略末尾多余的零。

## 风格与尺寸

Microsoft Fluent UI System Icons 提供三种单色风格，对应 `FluentSystemIconStyle`：

- `Regular`：线框描边风格，默认精选目录包含 285 个。
- `Filled`：实心填充风格，默认精选目录包含 285 个。
- `Light`：更细的线框风格，仅部分大尺寸图标提供，默认精选目录包含 1 个（`Mail32Light`）。

每个图标保存其方形整数 `size`（单位为像素），与上游 SVG `viewBox` 一致。默认的 571 个图标覆盖 `12`、`16`、`20`、`24`、`28`、`32` 与 `48` 像素，其中 20 像素 410 个、16 像素 88 个。

调用 `ui.fluentSystemIcon` 时，传入 `sizePixels <= 0.0f32` 或非有限浮点数会使用 `icon.size.toF32()`。当 `icon.size == 0u32` 时，尺寸回退为 `20.0f32`。传入正有限值时，尺寸下限钳制为 `1.0f32` 并按 viewBox 等比缩放。调用 `ui.fluentSystemIconDrawAt` 时，图标按 `bounds` 的较短边（不小于 `1.0f32`）等比缩放，并在 `bounds` 内居中绘制。

## RTL 镜像与本地化变体

具有方向含义的图标可在 RTL 布局中自动水平翻转：

1. **上游元数据。** 代码生成阶段，`tools/icon_gen/src/naming.clvr` 读取图标分组的 `metadata.json` 中的 `directionType` 字段。当 `directionType == "mirror"` 且该资源本身不是专用 `ltr`/`rtl` 绘图时，图标标记 `mirroredWhenRtl = true`。默认精选目录中有 34 个此类图标，例如 `fluentIconArrowReply20Regular()`。
2. **运行时翻转。** 绘制阶段，`fluentSystemIconPaintAt` 计算 `mirrorX = icon.mirroredWhenRtl && ui.st.isRtl`。当 `mirrorX` 为 `true` 且 `viewBoxSize > 0.0f32` 时，解码器对所有 X 坐标执行 `x' = viewBoxSize - x`，Y 坐标保持不变。
3. **按调用点覆盖。** 可通过 `fluentSystemIconWithMirroredRtl(icon, false)` 在特定位置关闭镜像，或传 `true` 为自定义图标开启镜像。

    ```clever
    val unmirroredReply = fluentSystemIconWithMirroredRtl(fluentIconArrowReply20Regular(), false)
    ui.fluentSystemIcon("reply.fixed", unmirroredReply)
    ```

4. **本地化与方向变体。** 使用 `--all` 或 `--filter` 生成时，位于语言目录（如 `ko`、`sr-latn`）或方向目录（如 `LTR`、`RTL`）下的 SVG 会在导出名后追加 `_` 与驼峰后缀，例如 `TextBold16Regular_ko`。带有专用方向标记的图标 `mirroredWhenRtl` 固定为 `false`。

## 着色与透明色行为

`fluentSystemIcon` 与 `fluentSystemIconDrawAt` 接受 `colorRgba8: U32? = null`，字节序为 `0xRRGG_BBAA`。

- **`null` 默认前景色。** 省略 `colorRgba8` 或传入 `null` 时优先取 `ui.foregroundColor()`；若当前设计系统未配置前景色，则使用 `fluentSystemIconDefaultColor(ui.st.themeMode)`：
    - `ThemeMode.Light`：`0x0000_00e4u32`
    - `ThemeMode.Dark`：`0xffff_ffffu32`
    - `ThemeMode.HighContrast`：`0xffff_ffffu32`
- **多图层透明度。** 每个解码图层带有 8 位 `alpha` 值。`alpha == 255u8` 时直接使用解析后的基色；半透明图层通过 `premultiplyChannel` 将基色透明通道与 `layer.alpha` 相乘。
- **全透明色跳过绘制。** 当解析结果透明通道为 0，例如显式传入 `0u32`、`Some(0u32)` 或 `0x1234_5600u32` 时，`fluentSystemIconPaintAt` 在解码前直接返回。`GpuScene` 与 `PaintSink` 都不会产生绘制指令。`ui.fluentSystemIcon` 仍会分配方形布局框、写入记忆化记录并添加无障碍节点。当 `null` 解析出的前景色与 `0u32` 不同时，在 `0u32` 与 `null` 之间切换会改变缓存键并触发重绘。

## 双后端渲染与记忆化

`cuju.icons.fluent` 通过 Cuju 的 `ui.paintVectorPath` 同时支持两种渲染后端：

- **`GpuScene`。** 逐层调用 `pathFlattenCommands`（容差 `PATH_FLATTEN_TOLERANCE`）与 `pathTriangulateFill`，提交三角化填充顶点。
- **`PaintSink`。** 逐层调用 `fluentIconCmdsToSvgBytes` 序列化路径，由 Cuju 输出 `PaintOp.DefinePath` 与填充型 `PaintOp.DrawPath`（`isStroke == 0`）。

为将图标路径与较小的应用自定义路径 ID 区分开，`fluentSystemIconPathId` 会对固定种子、`icon.name`、`icon.encoded`、`icon.size`、`layerIndex` 与 `mirrored` 标志做混合哈希，保留低 30 位并将第 30 位置 1（`0x4000_0000u32`）。将路径数据与镜像标志纳入哈希后，常规场景下同名但路径不同的自定义图标，以及同一图标的 LTR 与 RTL 形态会映射到不同的 `pathId`。由于路径 ID 仅保留 30 位哈希，理论上仍存在哈希碰撞的可能。

`ui.fluentSystemIcon` 接入了 Cuju 的保留树叶节点记忆化：将 `nodeId`、路径负载哈希与有效镜像标志混入 `propertiesHash`，将解析后的颜色与解析后的 `iconSize` 混入 `appearanceHash`。当 Cuju 返回 `RetainedDecision.ReuseMemo` 时，`fluentSystemIconDraw` 会调用 `tryReplayLeafGpu` 复用 GPU 绘制片段，或调用 `tryRetainPaintNode` 保留绘制节点；若复用失败，则回退为全量重建并重新绘制。在 `tests/icons_smoke.clvr` 的冒烟测试中，连续未变化的帧在 `GpuScene` 与 `PaintSink` 上均命中 `RetainedDecision.ReuseMemo` 且全量重建次数为 0。

## 静态零陷阱校验

`scripts/verify.sh` 与 CI 都会对编解码器、Cuju 解码适配层和 SVG 输出器执行 `clever checks --input`：

```bash
clever checks codec/src/lib.clvr --input
clever checks src/decoder.clvr --input
clever checks src/svg_emit.clvr --input
```

三条命令均要求输出 `total: 0 sites`，确认解码与序列化路径中不存在剩余的越界、移位或算术运行时检查点。此外，`codec/src/lib.clvr` 包含两条机器证明定律：

- `fluentIconZigZagRoundTrip(value: U32)`：通过 Lean 证明 `fluentIconZigZag(fluentIconUnZigZag(value)) == value.toU64()`。
- `fluentIconVerbCoordCountEven(code: U8)`：通过 `bv` 位向量求解器证明每个路径动词消耗偶数个标量坐标。
