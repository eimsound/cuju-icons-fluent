# cuju-icons-fluent

`cuju-icons-fluent` 是面向 [Cuju](https://github.com/eimsound/cuju) 的纯 Clever 微软 Fluent UI System Icons 矢量图标包。运行时库不需要任何系统能力，可将紧凑的可打印 ASCII 路径流无陷阱地解码为 Cuju 矢量几何数据，并在 `GpuScene` 与 `PaintSink` 两种后端上渲染。

仓库默认内置 571 个精选单色方形图标，生成自 Microsoft Fluent UI System Icons `1.1.347` 版本（提交 `6c2c9075cf8952ef48369b2475233b6e9761efed`）。所有网络与文件系统操作均隔离在独立的 `tools/icon_gen` 包中，可按需重新生成自定义子集或完整的 20,922 个图标目录。

## 架构总览

仓库按单向依赖拆分为三个 Clever 包，将运行时渲染、共享编解码协议与离线代码生成分开维护。

```mermaid
flowchart LR
  subgraph Offline["离线生成器 (tools/icon_gen)"]
    SRC["Microsoft Fluent UI System Icons 1.1.347 归档"]
    FETCH["fetcher.clvr: HTTPS 或本地 --archive + SHA-256 校验"]
    PARSE["svg_parser.clvr + naming.clvr: 单色 SVG 解析与官方命名"]
    ENC["encoder.clvr + codegen.clvr: 5 位可打印 ASCII 编码与代码生成"]
  end

  subgraph Shared["共享协议 (codec/)"]
    CODEC["cuju.icons.fluent.codec: 线协议常量、varuint/zigzag 与原始编解码"]
  end

  subgraph Runtime["运行时库 (cuju.icons.fluent，无需系统能力)"]
    GEN["src/generated/*.clvr: 8 个图标分桶与目录分发"]
    CAT["src/catalog.clvr: 元数据检索与 O(log N) 精确查找"]
    DEC["src/decoder.clvr: SvgPathCmds 与单图层零拷贝解码"]
    EMIT["src/svg_emit.clvr + src/types.clvr: Ui 绘制扩展与记忆化复用"]
  end

  subgraph Backends["Cuju 渲染后端"]
    GPU["GpuScene: 路径展平与三角化填充"]
    PAINT["PaintSink: DefinePath 与 DrawPath SVG 指令"]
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

- **纯运行时库。** `cuju.icons.fluent` 在运行时不需要系统能力，也不访问网络、时钟或文件系统。根目录 `clever.toml` 只依赖 `cuju` 与声明了 `caps = []` 的 `"cuju.icons.fluent.codec"`，而 `codec/clever.toml` 仅声明包名。
- **分桶生成模块。** `src/generated/` 将 571 个精选图标拆分到 8 个命名访问器模块（`icons_00_a_a.clvr` 至 `icons_07_t_z.clvr`），并与 `catalog_buckets.clvr`、`catalog_index.clvr` 分离，以缩短 Clever 编译耗时。
- **元数据优先检索。** `src/catalog.clvr` 先检索轻量的 `FluentIconMeta`，仅在命中后才构造完整的 `FluentSystemIcon`。
- **零运行时陷阱解码。** `clever checks --input` 对 `codec/src/lib.clvr`、`src/decoder.clvr` 与 `src/svg_emit.clvr` 均输出 `total: 0 sites`。

## 默认精选目录

仓库内置的 `src/generated/` 包含 571 个图标，编码数据合计 170,987 字节，分布在 8 个分桶文件中。

| 维度 | 默认目录分布 |
| --- | --- |
| 风格 | `Regular` 285 个、`Filled` 285 个、`Light` 1 个（`Mail32Light`） |
| 尺寸 | 12 px：36 个；16 px：88 个；20 px：410 个；24 px：30 个；28 px：2 个；32 px：3 个；48 px：2 个 |
| RTL 镜像 | 34 个图标标记为 `mirroredWhenRtl == true` |
| 上游来源 | Microsoft Fluent UI System Icons `1.1.347`，提交 `6c2c9075cf8952ef48369b2475233b6e9761efed` |
| Clever 工具链 | `0.4.2`，固定于 `clever-toolchain`、`codec/clever-toolchain` 与 `tools/icon_gen/clever-toolchain` |

## 上游图标与许可证

- `cuju-icons-fluent` 自研代码采用 MIT 许可证，见 [LICENSE](https://github.com/eimsound/cuju-icons-fluent/blob/main/LICENSE)。
- `src/generated/*.clvr` 中的矢量轮廓源自 Microsoft Fluent UI System Icons `1.1.347`（Copyright (c) 2020 Microsoft Corporation），采用 MIT 许可证。
- `codec/src/lib.clvr` 及 `tools/icon_gen/src/{svg_parser,naming,fetcher}.clvr` 中的路径编解码、SVG 解析、命名规则与内容清单哈希逻辑移植或改写自 [Fuju](https://github.com/eimsound/Fuju)，采用 Apache License 2.0。
- 完整的第三方声明与二进制分发要求见 [NOTICE](https://github.com/eimsound/cuju-icons-fluent/blob/main/NOTICE) 与 [THIRD-PARTY-NOTICES.md](https://github.com/eimsound/cuju-icons-fluent/blob/main/THIRD-PARTY-NOTICES.md)。

## 文档导航

| 文档 | 内容范围 |
| --- | --- |
| [快速上手](quickstart.md) | 环境准备、`clever.toml` 依赖配置、按访问器与按目录渲染图标以及运行 `scripts/verify.sh` |
| [目录与渲染](catalog-and-rendering.md) | 公开 API 参考、风格与尺寸、RTL 镜像与本地化变体、着色与透明色行为、双后端渲染以及零陷阱校验 |
| [生成器与编解码](generator-and-codec.md) | 构建与运行 `tools/icon_gen`、CLI 参数、SHA-256 校验、5 位可打印 ASCII 线协议以及二进制分发声明 |
