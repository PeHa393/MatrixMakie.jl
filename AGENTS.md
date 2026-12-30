# MatrixMakie.jl

## 总目标

开发一个专门服务于矩阵可视化的 Julia Makie 包。用户可以把矩阵元素映射为热图色块、气泡、标记、文字、扇形、柱形、棒棒糖或仪表盘，也可以用少量局部绘图命令组合误差棒等自定义图元。包负责定位、尺寸换算、掩膜、批量绘制和响应式更新。

- 支持方阵、矩形矩阵、稀疏矩阵，以及数值、区间、类别和实体关系等数据。允许多个同尺寸数据层共享命名行列元数据、标签、权重和排序。
- 支持非等宽行列、自定义排序、分块与间隙。三角、带状、块状、稀疏和自定义掩膜可以组合，并可在同一布局上叠加多个图层。
- 保留 Makie 原生 Axis 的比例、缩放、刻度和坐标轴链接能力，使矩阵能与树状图、边缘统计图等对齐。
- 让用户能直接查询任意单元格的位置，也能从鼠标位置或被选中的图元找回原始矩阵元素。

## 开发模块层级

全项目遵循[开发纲领](notebooks/开发纲领.md)中的三级策略，分别界定核心契约、扩展接口和内部实现的变更范围。

以下为设计约定，接口名称用于说明职责。实现时以项目环境实际加载的 Makie 版本为准。本设计依据 Makie 0.24.17 的 Recipe 和 ComputeGraph 机制。

讨论和拆分任务时用下表的编号与名称。L1–L5 表示主绘制流程，M1–M3 表示跨层模块。编号用于划分职责和描述依赖，无需逐层建立 Julia 子模块。下文的“数据层”指 `MatrixData` 中的命名矩阵，“图层”指一次绘制得到的 `MatrixPlot`。

```text
L1 本层矩阵与共享行列元数据 + L2 共享布局
                   ↓
            本层单元格上下文
                   ├─ L3a 映射 → 尺度与参数求值规则 ─┐
                   └─ L3b 掩膜 → 本图层选中的格子 ───┴→ L4 图元 → L5 绘制

L3a 映射 + L4 图元 → M1 图例 → L5 绘制
M2 样式 → 图元、网格、图例与坐标轴
L2 布局 + L5 拾取索引 → M3 坐标轴与交互
```

| 设计文档 | 职责 |
|---|---|
| [L1 数据](notebooks/reference/L1-数据.md) | 组织主矩阵、命名数据层与共享的 `rowdata`、`coldata`，按原始索引提供单元格数据。 |
| [L2 布局](notebooks/reference/L2-布局.md) | 根据排序、权重、分块与间隙计算单元格的边界和中心，支持位置查询。 |
| [L3a 映射](notebooks/reference/L3a-映射.md) | 从数据源取值并应用尺度，为选中的单元格计算图元参数。 |
| [L3b 掩膜](notebooks/reference/L3b-掩膜.md) | 按结构、数据条件或稀疏索引选择当前图层要绘制的单元格。 |
| [L4 图元](notebooks/reference/L4-图元.md) | 根据映射参数，通过 `Pen` 在单元格局部坐标中绘制点、线、面和文字。 |
| [L5 绘制](notebooks/reference/L5-绘制.md) | 按实际投影换算尺寸，将局部绘图命令合批提交给 Makie，并维护拾取索引。 |
| [M1 图例](notebooks/reference/M1-图例.md) | 复用映射尺度和图元生成图例，说明数据取值与视觉参数的对应关系。 |
| [M2 样式](notebooks/reference/M2-样式.md) | 管理图元、网格、图例与坐标轴的默认外观，以及显式参数的优先级。 |
| [M3 坐标轴与交互](notebooks/reference/M3-坐标轴与交互.md) | 用布局坐标对齐刻度和外部图表，并从鼠标位置或拾取结果找回矩阵元素。 |

<a id="block-roadmap"></a>
### 分块扩展路线

保留现有分组、置换、连续块、间隙和单元格查询行为。分块扩展的三个阶段单独编号，详见 [L2 三阶段路线](notebooks/reference/L2-布局.md#block-roadmap)。第一、二阶段已实现，第三阶段保留规划。

- **第一阶段**　[L2 布局](notebooks/reference/L2-布局.md#block-index)提供块索引、原始行列回查与几何查询。[L3b 掩膜](notebooks/reference/L3b-掩膜.md#block-selection)选择要描边的块，[L5 绘制](notebooks/reference/L5-绘制.md#block-lines)合批边线，[M2 样式](notebooks/reference/M2-样式.md#block-style)保留统一外观，[M3 坐标轴与交互](notebooks/reference/M3-坐标轴与交互.md#block-grid)协调共享更新。见[实施计划与进度](notebooks/plan/分块扩展第一阶段-块索引、几何查询与条件式边框.md#status)。
  - 通过 `rowblocks`、`colblocks`、`matrixblocks` 查询布局或有效图层。`b = matrixblocks(p)[r,c]` 使用显示块编号，`view(A,b.originalrows,b.originalcols)` 按显示顺序回查输入值。`b.rect`、`b.center` 和 `blockanchor(b, anchor)` 使用数据坐标。索引视图按只读使用，布局更新后重新查询。
  - 首层与 `matrixgrid!` 接受 `blockmask`。`blockvisible=true` 开启边框，`blockmask=Diag` 只框对角块。显式坐标、结构掩膜或 `Where` 只选边框，不影响图层 `mask` 或 `gridmask`。若候选布局使显式坐标越界，先拒绝整次更新。
- **第二阶段**　[实施计划与进度](notebooks/plan/分块扩展第二阶段-条件式间隙、间隙区域查询与多级分类间距.md#status)落实 [D1–D6](notebooks/plan/分块扩展第二阶段-条件式间隙、间隙区域查询与多级分类间距.md#decisions)。[L2 布局](notebooks/reference/L2-布局.md#gap-layout)在已有块边界解析条件式间隙与首变层级，提供静态条带和数据坐标反查。[M3](notebooks/reference/M3-坐标轴与交互.md#gapvars)用独立的 `gapvars(p, :row)` 和 `gapvars(p, :col)` 暴露响应式边界数据，保留 `axisvars`。填色、分隔线与文字交给 [Makie 原生绘图](notebooks/plan/分块扩展第二阶段-条件式间隙、间隙区域查询与多级分类间距.md#native)。
  - `rowgap`、`colgap` 接受标量、向量、相邻块函数或 `LevelGaps(:region=>1, :team=>0.2; fallback=0)`。回调依赖同轴所有命名字段，多级配置按声明顺序检查前块末项和后块首项。首变字段与距离同步保存，分类不改变块身份。
  - `rowgaps`、`colgaps` 返回查询时的只读条带，包含零宽项。`gapat(p, x, y)` 在交叉处同时返回行、列带。`gapvars` 按边界提供响应式节点，辅助图形应同时关闭 `xautolimits` 与 `yautolimits`。见[双语教程](docs/tutorials/guide/axes/layout.jl)和[间隙测试](test/gaps.jl)。
- **第三阶段**　研究块级标注、统计、独立样式、选择与拾取，以及保持行列对齐的局部内边距。

### 内置图元与图例维护

[src/MatrixMakie.jl](src/MatrixMakie.jl) 统一导入、导出并显式加载文件。所有图元都在同一个 `MatrixMakie` 模块内。[src/glyphs/](src/glyphs/) 按图元分文件，[src/glyphs.jl](src/glyphs.jl) 放局部长度单位、`resolve`、共享圆弧构造和函数图元入口。

- **改一种图元**　从 [L4 图元索引](notebooks/reference/L4-图元.md#5-内置图元与通用-marker) 找到对应文件。类型与 docstring、`defaults`、专属辅助函数、`draw!` 和 [M1 预设规则](notebooks/reference/M1-图例.md#94-单通道图元预设) 放在一起。用 `legend_channel` 指定预设解释的通道。柱形和棒棒糖共用 [signed.jl](src/glyphs/signed.jl) 的方向换算、基线和跨零取样。
- **改通用行为**　[encoding.jl](src/encoding.jl) 负责通道校验、样式合并和参数求值。[batches.jl](src/batches.jl) 与 [paths.jl](src/paths.jl) 负责 `Pen`、合批和路径处理。[legend.jl](src/legend.jl) 管理图例入口、通用取样和颜色条，[glyphlegends.jl](src/glyphlegends.jl) 负责图例样本、排列和更新。图例用自己的 `Pen` 复用 `draw!`。[Tile](src/glyphs/tile.jl) 在矩阵中走热图或矩形路径，在图例中画方块。
- **新增内置图元**　在 `src/glyphs/` 新建小写文件，在包入口登记 `include`、导出和内部联合类型 `BuiltinGlyph`。先加载依赖，全部类型定义后再声明联合类型。同步检查[图元测试](test/builtin_glyphs.jl)、[预设测试](test/legend_presets.jl)和[两份图鉴](docs/README.md#维护图元与图例图鉴)。包外函数图元无需登记。

只调整组织结构时，保持公开接口、默认值、参数优先级、绘制顺序、拾取和响应式更新行为。涉及绘制或预设迁移时，先留存原图，再用相同环境重跑文档绘图和完整测试。具体命令与对图方法见[拆分计划与验收记录](notebooks/plan/L4-M1-内置图元按文件拆分实施计划.md)。

### 行列元数据

- [L1 数据](notebooks/reference/L1-数据.md#行列元数据与字段引用) 接受 `MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, rowweights=:area)`。`A` 也可以是含 `value` 的命名矩阵组。无位置参数时，所有关键字仍表示矩阵数据层。
- `rowdata`、`coldata` 是由标准一基索引的 `AbstractVector` 组成的 `NamedTuple`，各向量长度分别匹配原始行数、列数。首版建图时分别固定两侧的字段名集合，允许替换已有字段，禁止增删和重命名。
- `rownames`、`colnames`、`rowweights`、`colweights` 以及 [L2 布局](notebooks/reference/L2-布局.md#6-分块与间隙) 的 `rowgroups`、`colgroups` 均可直接传向量或用 `Symbol` 引用对应轴字段。字段名没有默认用途。引用随字段更新，分组不触发排序，显式置换保持固定。
- [单元格上下文](notebooks/reference/L1-数据.md#3-单元格上下文) 从本层绑定按 `(i, j)` 读取 `c.data`，按原始 `i`、`j` 惰性读取共享的 `c.rowdata`、`c.coldata`。保留 `c.rowname`、`c.rowweight`、`c.rowgroup` 及列侧属性，分别反映当前标签、权重和分组设置。

### 图层与 Recipe 协调

- [每次绘制](notebooks/reference/M3-坐标轴与交互.md#2-recipe-与-axis-的职责划分)创建一个独立的 `MatrixPlot`，可直接指定参数或传入可复用的 [`Layer` 配置](notebooks/reference/L3a-映射.md#12-映射执行与性能)。按调用顺序叠放。传入 Axis 创建矩阵上下文，传入有效的 `MatrixPlot` 复用其上下文。`matrixplot!(p; …)` 共享 `p` 的数据绑定，`matrixplot!(p, D2; …)` 使用独立数据绑定。
- [内部 `MatrixContext`](notebooks/reference/M3-坐标轴与交互.md#6-多图层布局共享) 管理共享行列元数据及标签与权重设置、布局、网格、刻度、矩阵级默认样式、显式共享尺度和整体显隐。追加图层（含独立绑定）沿用共享属性，显式提供的元数据或用途冲突时拒绝追加。各图层地位相同，删除首层后其余图层仍可使用共享资源，最后一层删除时释放上下文。
- Recipe 通过 ComputeGraph 连接各模块。每层的 L3a 与 L3b 使用同一份 `CellContext`，普通掩膜不参与尺度准备。绘制时先筛选，再为选中格子求参数并调用图元，避免为全部格子创建参数对象。
- **M1 图例** 与矩阵共享 L3a 的尺度和 L4 的图元定义。数据、共享属性或映射改变时，两者从同一组计算节点更新。
- **M2 样式** 提供外观默认值，显式通道值（常量或映射结果）优先于同名默认值。例如椭圆颜色由 `encode.color` 取值，数值对应的色板由 `colormap` 指定。
- **M3 坐标轴与交互** 直接使用 L2 的边界画网格、用中心放刻度，并将 Axis 的实际绘图区和坐标范围提供给尺寸解析。命中格子时查询 L2，命中具体图元时用 L5 的拾取索引回查 L1。网格与刻度独立于逐格图元，即使掩膜为空也能定位。

例如“上三角画相关性椭圆，叠加显著性星号”共用 L1 的相关系数与 p 值以及 L2 的布局。L3b 选择上三角，L3a 把相关系数映射为角度、轴比和颜色。星号图层可叠加显著性条件，并用 `Bins` 把 p 值映射为文字。L4 分别生成椭圆与文字，L5 按图层顺序合批，同一上下文只绘制一套网格。

### 响应式数据修改协议

通过任一有效的 `MatrixPlot` 修改数据或元数据。`updatedata!` 和 `notifydata!` 按数据绑定定位命名矩阵，`updatemeta!` 和 `notifymeta!` 作用于整个 `MatrixContext`，包括独立绑定的图层。各层的绘图属性仍可单独修改。

| 操作 | 接口与作用范围 |
|---|---|
| [完整替换](notebooks/reference/L1-数据.md#数据替换与原地通知) | `updatedata!(p, D2)` 接受单矩阵、命名元组或 `MatrixData`。首版保留原有数据层名称集合 |
| 局部替换 | `updatedata!(p; p=P2)` 只换 `:p`，`updatedata!(p; value=R2, p=P2)` 一次替换多个命名数据层。`updatedata!(p; rowdata=B)` 仍指名为 `rowdata` 的矩阵 |
| 原地修改后通知 | `notifydata!(p)` 通知整份绑定，`notifydata!(p, :value, :p)` 指定字段。`notifydata!(p1, p2)` 一次通知同一上下文中的多个绑定 |
| [元数据局部替换](notebooks/reference/L1-数据.md#元数据替换与原地通知) | `updatemeta!(p; rowdata=(group=g2,), coldata=(name=cn2,), rowweights=:area)` 可同时替换已有字段并改变用途，省略项保留 |
| 元数据原地通知 | `notifymeta!(p)` 通知全部共享元数据，`notifymeta!(p; rowdata=(:group,), coldata=(:group,))` 指定两侧字段。未知字段报错 |
| [多绑定协调更新](notebooks/reference/M3-坐标轴与交互.md#多图层数据更新) | `updatedata!(base => D2, bubble => N2)` 按绑定完整替换。可在同一次调用中用 `layout=L2` 提交新布局 |

Recipe 先解析目标绑定，拒绝已删除的图层、跨上下文请求和重复指定的绑定。完整替换可通过 `MatrixData` 同时提供[共享元数据](notebooks/reference/L1-数据.md#数据与元数据协调提交)。先校验候选数据、[共享布局与元数据](notebooks/reference/L2-布局.md#9-布局共享与响应式更新)及[真实单元格图例](notebooks/reference/M1-图例.md#10-图例布局与响应式更新)，再把通过校验的输入一次提交给计算图。尺寸变化须覆盖所有仍在使用的绑定，含隐藏图层的独立绑定。替换前的结构校验失败时保留原绑定、共享元数据、用途和布局。包无法撤销用户已做的原地修改，也不保证回滚提交后任意自定义函数抛出的异常。

每次替换或通知都要让[相关计算依赖失效](notebooks/reference/L5-绘制.md#14-computegraph-与响应式更新)，即使新旧矩阵或向量逐元素相等。包按依赖更新统计量、尺度、掩膜、编码及图例，保持绘制批次与拾取索引一致。用户先维护[闭包引用的外部统计量](notebooks/reference/L1-数据.md#4-统计量与派生数据)，再替换或通知。无法判定字段依赖的自定义映射和谓词按本层整份绑定与共享元数据重新求值。

## 文档站

[文档站维护说明](docs/README.md)包含首次安装和写作示例。文档使用独立的 [Julia 环境](docs/Project.toml)，通过 `[sources]` 引用仓库中的 MatrixMakie。Literate 将脚本转换为 Markdown，Documenter 执行示例并检查公开接口文档，DocumenterVitepress 将结果交给 VitePress 生成静态网站。

- **教程**放在 [docs/tutorials/](docs/tutorials/)，参考 [bubbles.jl](docs/tutorials/bubbles.jl)。在 [docs/make.jl](docs/make.jl) 的 `tutorials` 中按阅读顺序登记 `"标题" => "文件名（无扩展名）"`，同步生成导航、侧栏和上下篇链接。静态示例使用 CairoMakie，图片用相对路径保存并写明替代文字。需要桌面窗口或鼠标操作的示例只展示代码和运行说明。
- **首页与 API** 分别维护在 [index.md](docs/src/index.md) 和 [api.md](docs/src/api.md)。首页手工选择教程生成的图片，API 页通过 `@autodocs` 收录公开接口。修改公开接口时同步更新源码中的 docstring 和相关教程。
- **外观与导航** 在 [style.css](docs/src/.vitepress/theme/style.css) 调整字体、背景、配色和画廊布局，在 [config.mts](docs/src/.vitepress/config.mts) 配置搜索和导航，保留 DocumenterVitepress 的替换占位符。

在仓库根目录使用 PowerShell。修改教程、页面、样式或 docstring 后先重新生成文档，预览服务不会自行执行 Julia。

| 任务 | 命令 |
|---|---|
| 生成页面、图片并检查文档 | `julia --project=docs docs/make.jl` |
| 启动本地开发预览 | `npm.cmd --prefix docs run docs:dev -- --host 127.0.0.1` |
| 构建静态网站到 `docs/build/1/` | `npm.cmd --prefix docs run docs:build` |
| 预览静态构建结果 | `npm.cmd --prefix docs run docs:preview` |

预览地址以终端输出为准，前台服务用 Ctrl+C 停止。`docs/src/generated/` 和 `docs/build/` 由构建生成，不直接编辑或提交。[GitHub Pages 工作流样例](docs/pages.yml.example)尚未启用。

## 参考资料

- [原始需求讨论](notebooks/reference/Julia-Makie-矩阵可视化映射机制---Claude.md)记录矩阵可视化的使用场景与设计动机。
- [模块接口一致性审查](notebooks/reference/MatrixMakie-模块接口一致性审查.md)记录待讨论的跨模块接口问题。
