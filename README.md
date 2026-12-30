# MatrixMakie

在 Makie 的原生 `Axis` 上绘制矩阵。默认显示热图，也可以在同一布局上叠加气泡、符号、文字和自定义图元。缩放、平移或更新数据时，图例和拾取结果跟随图层更新。

## 从一张气泡图开始

使用 Julia 1.13，在本仓库根目录运行 `julia --project=. -e 'using Pkg; Pkg.instantiate()'`，再用 `julia --project=.` 启动 REPL。

```julia
using CairoMakie, MatrixMakie

A = [2 0 6; 1 4 3]
D = MatrixData(A; rownames=["North", "South"], colnames=["Q1", "Q2", "Q3"])
fig, ax, p = matrixplot(D; glyph=Bubble(), mask=Nonzero(:value),
    encode=(size=Source(:value) => Scale(sqrt; domain=(0, 6), range=(0, 0.85)),
            color=:value => identity))
matrixlegend(fig[1, 2], p; source=:value, title="Count")
stars = matrixplot!(p; glyph=Marker(:star5), mask=Where(c -> c.value >= 5),
                    encode=(size=0.35cs, color=:white))
fig
```

气泡面积随数值变化。零值不画气泡，也能查到原始数据。以下代码接着上例运行。

```julia
xy = cellcenter(p, 1, 2; index=:original)
@assert cellat(p, xy).value == 0
A[1, 2] = 5
notifydata!(p, :value)
@assert cellat(stars, xy).value == 5
fig
```

用 `save("counts.png", fig)` 保存图像。交互窗口可在新会话中改用 `GLMakie` 并调用 `display(fig)`。在 Julia 帮助模式输入 `?matrixplot` 或下列名称查看说明。

## 按任务查接口

| 任务 | 接口与约定 | 可运行示例 |
|---|---|---|
| 组织数据和布局 | `MatrixData` 接受单矩阵或含 `value` 的同尺寸命名矩阵组。`MatrixLayout` 按行列置换、权重、连续分组和间隙确定几何。 | [元数据](examples/phase1a_metadata.jl)、[分块](examples/phase5_blocks.jl) |
| 建图和叠层 | `matrixplot(D)` 返回图、轴和 `MatrixPlot`。`matrixplot!(ax, D)` 在已有轴建图。`matrixplot!(p)` 共用数据，`matrixplot!(p, D2)` 只共用布局和矩阵设置并使用独立数据。可用 `Layer` 复用参数。 | [叠层](examples/phase2_layers.jl) |
| 选择与编码 | `Upper`、`Lower`、`Diag` 用显示顺序。`Nonzero(:value)` 选择有限非零值，`Where` 接受单元格谓词。可用 `&`、`\|` 和 `!` 组合。普通掩膜不改变统计范围。 | [分区](examples/phase5_regions.jl)、[稀疏](examples/phase7_sparse.jl) |
| 设置尺度 | `Source` 的 `scope` 可选 `:all`、`:stored`、`:nonzero`。`Scale` 支持连续、分组或共享域，`Levels` 映射类别，`Bins` 的分界值归入右档。 | [共享尺度](examples/phase6_scales.jl)、[分类](examples/phase4_symbols.jl) |
| 图元与图例 | `Tile()`、`Bubble()`、`Marker(:rect)`、`NumberGlyph()` 或绘图函数。用 `matrixlegend` 放置颜色条或图例，`GlyphLegend` 指定原值、真实单元格或参数样本。`matrixgrid!` 调整共享网格。 | [文字与符号](examples/phase4_regions.jl)、[图例](examples/phase4_samples.jl) |
| 比例、正负与方向 | `Sector()` 用 `fraction` 表示占比，外圈默认跟随填色。`Bar()` 和 `Lollipop()` 共用带符号的 `height` 和 `direction=:x` 或 `:y`。柱形零线为长实线，棒棒糖为短虚线。`Dial()` 用弧度 `angle` 控制指针。 | [六行对照与完整案例](examples/builtin_glyphs.jl)、[教程](docs/tutorials/builtin_glyphs.jl) |
| 查询和拾取 | `matrixlayout(p)` 取当前布局。`cellcenter`、`cellrect`、`cellanchor` 默认用显示行列。`cellat` 接受数据坐标，`mousecell` 按鼠标位置查格子，`pickcell` 取最上层命中，空白处可返回 `nothing`。 | [交互](examples/phase5_interaction.jl) |
| 修改或删除 | `updatedata!` 替换数据，原地改动后用 `notifydata!`。尺寸变化时一起提交所有独立绑定。`updatemeta!`、`notifymeta!` 作用于共享行列属性。`matrixvisible!` 控制整体显隐，`delete!(ax, p)` 删一层，`deletematrix!(p)` 删整组。 | [多绑定更新](examples/phase6_flow.jl) |
| 对齐边图 | `axisvars(p, :row)` 或 `axisvars(p, :col)` 提供响应式布局。`axismeta`、`axisstat` 按显示顺序输出元数据和统计量。`marginalaxis` 链接绘图区。 | [边缘统计](examples/phase5_marginals.jl) |

## 扩展绘图与尺度

自定义函数接收 `pen` 和编码关键字。单元格中心为局部原点。`cw`、`ch`、`cs` 分别表示投影后的宽、高、短边，`px` 表示逻辑像素。用 `MatrixMakie.resolve(x, pen, cs)` 将长度换成像素，普通数字按给定的默认单位解释。可以组合 `Makie.scatter!`、`lines!`、`linesegments!`、`poly!` 和 `text!`。见[误差棒](examples/phase6_intervals.jl)和[曲线路径](examples/phase6s_paths.jl)。

自定义尺度扩展 `MatrixMakie.prepare`，返回可调用的尺度对象。按需提供同一模块下的 `domain`、`outputrange`、`get_ticks` 和 `get_ticklabels`。见[百分位示例](examples/phase6_flow.jl)。

## 运行与验证

从根目录运行 `julia --project=. examples/phase7_viewport.jl`。静态示例将图像保存在 [notebooks/plan/figure/](notebooks/plan/figure/)。GL 交互示例需要桌面环境，`phase5_interaction.jl` 和 `phase6_interaction.jl` 会在窗口内移动鼠标。常规测试用 `julia --project=. -e 'using Pkg; Pkg.test()'`。

已在线性二维轴上验证 CairoMakie 和 GLMakie。自动视口裁剪适用于可确定覆盖上界的气泡，跨格路径保留全量绘制。WGLMakie 0.13.17 仅核对了[统一描边宽度的静态气泡图](notebooks/plan/figure/d12-wgl-bubbles.png)，同一批标记的描边宽度需一致。[案例索引和运行记录](notebooks/plan/D12-项目收尾.md)列出逐项证据与限制。

[![Build Status](https://github.com/Peter/MatrixMakie.jl/actions/workflows/CI.yml/badge.svg?branch=master)](https://github.com/Peter/MatrixMakie.jl/actions/workflows/CI.yml?query=branch%3Amaster)
