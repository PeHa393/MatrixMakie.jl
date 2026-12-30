# # 自定义
#en # Customization
#
# 浊度和叶绿素 a 在枯水期、丰水期都呈负相关。把两期的观测放在一起，相关系数却是 **+0.60**。沿着第一行第二列，看一个格子怎样同时展示这三个读数。
#en Turbidity and chlorophyll a are negatively correlated in both the dry and wet seasons. Pool the observations and the correlation is **+0.60**. Follow row 1, column 2 to see all three readings in a single cell.
#
# 四篇共用一次模拟湖泊监测的 8 × 8 方阵。点击成图进入相应步骤。每篇都能在[快速上手](../start/first_heatmap.md)的仓库环境里独立运行，篇内代码请从上到下执行。
#en The four examples share an 8 × 8 matrix from a simulated lake survey. Select a plot to open a step. Each page runs independently in the [getting started environment](../start/first_heatmap.md). Run its blocks in order.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./custom/glyphs.html"><img src="./custom/dials.png" alt="放大的三个双弧仪表盘，橙色外弧和蓝色内弧共用一根深色指针">自定义带参数的图元</a>
#   <a href="./custom/mappings.html"><img src="./custom/seasons.png" alt="上三角的 28 个表盘显示分季和合并相关，下三角标出合并值">自定义映射</a>
#   <a href="./custom/legends.html"><img src="./custom/comparisons.png" alt="矩阵右侧放大三对指标，按枯水期、丰水期、合并的顺序列出读数">自定义图例</a>
#   <a href="./custom/masks.html"><img src="./custom/reversals.png" alt="浅黄色背景标出五对分季和合并相关方向相反的指标">自定义掩膜规则</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./custom/glyphs.html"><img src="../../../generated/cases/custom/dials.png" alt="Three enlarged dials with an orange outer arc, a blue inner arc and a dark needle">Define a glyph with parameters</a>
#en   <a href="./custom/mappings.html"><img src="../../../generated/cases/custom/seasons.png" alt="Twenty-eight dials above the diagonal and pooled correlations below">Define custom mappings</a>
#en   <a href="./custom/legends.html"><img src="../../../generated/cases/custom/comparisons.png" alt="Three enlarged pairs with dry, wet and pooled readings beside the matrix">Build a custom legend</a>
#en   <a href="./custom/masks.html"><img src="../../../generated/cases/custom/reversals.png" alt="Five pairs with a reversal between seasonal and pooled signs have a yellow background">Define custom masking rules</a>
#en </div>
#en ```
#
# ## 先看两期合并的热图
#en ## Start with the pooled heatmap
#
# `examples/lake_water.jl` 模拟枯水期和丰水期各 48 次采样。每对指标只保留两项都有记录的日期。`data.value` 是合并这些日期后计算的 Pearson 相关系数，`dry` 和 `wet` 分别在两期内计算，`nd` 和 `nw` 记录各期的有效配对次数。五张表的行列顺序完全相同。
#en `examples/lake_water.jl` simulates 48 sampling dates per season. Each pair uses dates when both variables were recorded. `data.value` holds Pearson correlations across those dates. `dry` and `wet` hold the correlations within each season, and `nd` and `nw` count the paired observations. All five matrices share the same row and column order.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "lake_water.jl"))
labels, data = lake_water()
D = MatrixData(data; rownames=labels, colnames=labels)
fig, ax, heat = matrixplot(D; encode=(color=:value => Scale(domain=(-1, 1)),),
    colormap=["#A43828", "#EE9466", "#F5F7F8", "#4CB6A5", "#006354"],
    gridvisible=true, gridcolor=:white, gridwidth=1.5,
    axis=(aspect=DataAspect(), xaxisposition=:top, xticksvisible=false, yticksvisible=false),
    figure=(size=(730, 620),))
hidespines!(ax)
matrixplot!(heat; glyph=NumberGlyph(), mask=!Diag,
    encode=(text=c -> @sprintf("%+.2f", c.value), fontsize=15,
            color=c -> abs(c.value) > 0.65 ? :white : "#132C43"))
matrixlegend(fig[1, 2], heat; title="Pooled r", values=-1:0.5:1)
fig
save("pooled.png", fig); # hide

# ![八项水质指标合并后的相关热图，第一行第二列 Turb 与 Chl a 的交点是绿色，标着 +0.60](pooled.png)
#en ![Heatmap of eight water measurements. The green Turb and Chl a cell in row one, column two reads +0.60.](../../../generated/cases/pooled.png)
#
# 按图中顺序，八项指标是浊度（Turb）、叶绿素 a（Chl a）、总磷（TP）、总氮（TN）、水温（Temp）、溶解氧（DO）、电导率（EC）和透明度（SD）。
#en In order, the variables are turbidity (Turb), chlorophyll a (Chl a), total phosphorus (TP), total nitrogen (TN), water temperature (Temp), dissolved oxygen (DO), electrical conductivity (EC) and Secchi depth (SD).
#
# ## 沿着第一行找到叶绿素 a
#en ## Find chlorophyll a in the first row
#
# 热图只用了 `value` 着色。用 `cellat` 查这格，仍能读到另外四个字段。
#en The heatmap uses only `value` for color. Query the cell with `cellat` to read the other four fields as well.

c = cellat(heat, cellcenter(heat, 1, 2))
@assert (c.rowname, c.colname) == ("Turb", "Chl a")
@assert (c.data.nd, c.data.nw) == (44, 46)
@assert round.((c.data.dry, c.data.wet, c.value); digits=2) == (-0.75, -0.77, 0.60)
#md deletematrix!(heat); # hide

# | 采样日期 | 配对次数 | 相关系数 | 后面看哪里 |
# |:---|---:|---:|:---|
# | 枯水期 | 44 | −0.75 | 橙色外弧向左 |
# | 丰水期 | 46 | −0.77 | 蓝色内弧向左 |
# | 两期合并 | 90 | +0.60 | 深色指针向右 |
#en | Dates | Pairs | Correlation | Cue on the dial |
#en |:---|---:|---:|:---|
#en | Dry season | 44 | −0.75 | Orange outer arc to the left |
#en | Wet season | 46 | −0.77 | Blue inner arc to the left |
#en | Pooled | 90 | +0.60 | Dark needle to the right |
#
# 模拟中，丰水期这两项的平均值都比枯水期高。合并 90 对读数重新计算相关时，两期均值的差异也会影响结果。把两个分季系数加权平均得不到这个合并值。先从[一条弧](custom/glyphs.md)开始，把三个方向放在一起读。
#en In the simulation both variables have higher means in the wet season. Recomputing the correlation from all 90 pairs includes the difference between seasonal means. Averaging the two seasonal coefficients would miss that difference. Start with [one arc](custom/glyphs.md) to put all three directions on the same dial.
