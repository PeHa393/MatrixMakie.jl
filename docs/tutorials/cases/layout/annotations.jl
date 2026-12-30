# # 带分类注释和边缘统计的热图
#en # Heatmaps with categorical annotations and marginal statistics
#
# [上一张热图](blocks.md)里，`mpg` 所在的块只标出了 `wt`。把范围扩大到全部 11 项，和 `mpg` 强相关的指标还有哪些？先用色带说明行列属于哪一类，再用两张边缘柱状图比较平均强度和强相关项数。
#en In the [previous heatmap](blocks.md), only `wt` was labeled next to `mpg` in its block. Which other variables have a strong correlation with `mpg` across the full table? Use strips to identify the variables, then add two bar charts to compare average strength and counts of strong correlations.
#
# ## 保留分块，补上变量类型
#en ## Keep the blocks and add variable types
#
# 沿用原来的权重、组间隙和文字筛选。新字段 `kind` 区分测量值 `Measure`、计数 `Count` 和二元编码 `Binary`。例如 `cyl` 是气缸数，`vs` 区分两种发动机排列形式，二者都属于 `Engine`。
#en Keep the weights, gaps and text filter. Add `kind` to distinguish measurements (`Measure`), counts (`Count`) and binary codes (`Binary`). For example, `cyl` counts cylinders and `vs` distinguishes two engine configurations. Both belong to `Engine`.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
family = split("Road Engine Engine Engine Drive Road Road Engine Drive Drive Engine")
space = [s in ("mpg", "wt") ? 1.5 : 1.0 for s in labels]
kind = split("Measure Count Measure Measure Measure Measure Measure Binary Binary Count Count")
meta = (name=labels, family=family, space=space, kind=kind)
D = MatrixData(R; rowdata=meta, coldata=meta, rownames=:name, colnames=:name,
    rowweights=:space, colweights=:space)
order = sortperm(family)
L = MatrixLayout(D; rowperm=order, colperm=order, rowgroups=:family, colgroups=:family,
    rowgap=[0.25, 0.5], colgap=[0.25, 0.5])

fig = Figure(size=(900, 810), figure_padding=20)
ax = Axis(fig[2, 2]; xticksvisible=false, yticksvisible=false,
    xautolimitmargin=(0, 0), yautolimitmargin=(0, 0))
heat = matrixplot!(ax, D; layout=L, matrixticks=true, colormap=:RdBu,
    encode=(color=:value => Scale(domain=(-1, 1)),),
    gridvisible=true, gridcolor=:white, gridwidth=1)
same = Where(c -> c.rowgroup == c.colgroup)
strong = Where(c -> abs(c.value) >= 0.70)
numbers = matrixplot!(heat; glyph=NumberGlyph(), mask=Upper & same & strong,
    encode=(text=c -> @sprintf("%.2f", c.value), color=:white, fontsize=14))
nothing # hide

# ## 在上方和左侧各画两条色带
#en ## Draw two strips above and two on the left
#
# `marginalaxis` 创建的 `:col` 轴与主图共用横向范围和绘图区宽度，`:row` 轴共用纵向范围和绘图区高度。`axisvars` 给出显示顺序下每格的低、高边界 `lo`、`hi`。用它们画色带，宽格会自然加宽，缝隙也会留白。
#en A `:col` axis created by `marginalaxis` shares the horizontal limits and viewport width of the matrix. A `:row` axis shares its vertical limits and height. Use the lower and upper edges `lo` and `hi` from `axisvars` in display order. The strips widen over larger cells and leave gaps empty.

x, y = axisvars(heat, :col), axisvars(heat, :row)
col = marginalaxis(fig[1, 2], heat, :col)
row = marginalaxis(fig[2, 1], heat, :row)
palette = Dict("Drive"=>"#25877C", "Engine"=>"#DC993C", "Road"=>"#7761A6",
               "Measure"=>"#A3CBE0", "Count"=>"#365C7D", "Binary"=>"#C06180")
paint(s) = palette[s]

vspan!(col, x.lo, x.hi; ymin=0.5, color=axismeta(paint, x, :family), strokewidth=0)
vspan!(col, x.lo, x.hi; ymax=0.5, color=axismeta(paint, x, :kind), strokewidth=0)
hspan!(row, y.lo, y.hi; xmax=0.5, color=axismeta(paint, y, :family), strokewidth=0)
hspan!(row, y.lo, y.hi; xmin=0.5, color=axismeta(paint, y, :kind), strokewidth=0)
hidedecorations!.((col, row))
hidespines!.((ax, col, row))
rowsize!(fig.layout, 1, 32)
colsize!(fig.layout, 1, 32)
keys_in_order = split("Drive Engine Road Measure Count Binary")
Legend(fig[3, 1:2], [PolyElement(color=paint(s)) for s in keys_in_order], keys_in_order;
    orientation=:horizontal, framevisible=false, patchsize=(17, 14), colgap=12)
fig
save("strips.png", fig); # hide
@assert axismeta(x, :kind)[][1:3] == ["Measure", "Binary", "Count"] # hide

# ![外侧色带把指标分成三组，内侧色带中 drat、am、gear 依次是浅蓝、粉红、深蓝](strips.png)
#en ![The outer strips show three families. The inner strips mark drat, am and gear in light blue, pink and dark blue.](../../../../generated/cases/layout/strips.png)
#
# 两个方向都是外侧看类别，内侧看类型。`ymin`、`ymax` 或 `xmin`、`xmax` 用 0 到 1 的比例分配色带厚度。`axismeta` 已经按显示顺序把字段值交给 `paint`，因此前三列依次是后桥速比、变速器类型和前进挡数。
#en Read the family on the outside and the type on the inside. The `ymin`, `ymax` or `xmin`, `xmax` fractions split the strip thickness between 0 and 1. `axismeta` passes field values to `paint` in display order, starting with rear axle ratio, transmission type and number of forward gears.
#
# ## 比较平均强度与强相关项数
#en ## Compare means above and count strong pairs on the right
#
# 上方按列求与其余十项的平均绝对相关系数，右侧按行统计有多少个其他指标满足 `|r| ≥ 0.70`。这张表完整且对角线全为 1，所以求和与计数后都减去 1，扣掉自身的贡献。即使另一项恰好与它完全相关，也会保留。
#en Average the absolute correlations with the other ten variables in each column. In each row, count other variables with `|r| ≥ 0.70`. The table is complete with ones on the diagonal, so subtract exactly one self-contribution from both the sum and the count. This retains any perfect correlations with other variables.

mean_other(v) = (sum(abs, v) - 1) / (length(v) - 1)
count_other(v) = count(r -> abs(r) >= 0.70, v) - 1
averages = axisstat(mean_other, x, :value)
counts = axisstat(count_other, y, :value)
@assert averages[][9] ≈ 0.674
@assert counts[][9] == 4

top = marginalaxis(fig[0, 2], heat, :col; ylabel="Mean |r|", yticks=0:0.4:0.8)
right = marginalaxis(fig[2, 3], heat, :row; xlabel="|r| ≥ 0.70", xticks=0:2:8)
barplot!(top, x.centers, averages; width=x.widths, gap=0.12, color="#436883")
barplot!(right, y.centers, counts; direction=:x, width=y.widths, gap=0.12, color="#436883")
ylims!(top, 0, 0.8)
xlims!(right, 0, 8)
hidexdecorations!(top)
hideydecorations!(right)
hidespines!.((top, right))
rowsize!(fig.layout, 0, 112)
colsize!(fig.layout, 3, 128)
rowgap!(fig.layout, 8)
colgap!(fig.layout, 8)
matrixlegend(fig[2, 4], heat; title="r")
fig
save("annotations.png", fig); # hide
@assert maximum(top.scene.viewport[])[1] == maximum(ax.scene.viewport[])[1] # hide
@assert minimum(right.scene.viewport[])[2] == minimum(ax.scene.viewport[])[2] # hide

# ![柱子跟随非等宽行列，mpg 上方的柱高约为 0.67，右边的横柱到达 4](annotations.png)
#en ![Bars follow the unequal cells. The bar above mpg reaches about 0.67, and the bar on its right reaches 4.](../../../../generated/cases/layout/annotations.png)
#
# 沿 `mpg` 这一行看，除了 `wt`，还有 `cyl`、`disp` 和 `hp` 达到阈值。`axisstat` 使用完整的行或列，结果已经按显示位置排列。检查某个值时用 `[]` 读取当前结果，传给 `barplot!` 时保留变量本身，中心、宽度和统计量才能一起更新。
#en Follow the `mpg` row. Besides `wt`, the variables `cyl`, `disp` and `hp` reach the threshold. `axisstat` works on complete rows or columns and returns results in display order. Use `[]` to inspect a value. Pass the variables directly to `barplot!` to keep centers, widths and statistics reactive.
#
# ## 放大最后一个块
#en ## Zoom into the last block
#
# 从 `matrixblocks` 取得右下块的边界。只改主轴范围，观察四个边轴怎样跟随。这里保留格线和文字，省去块框，让色带直接对准格子。
#en Read the lower right bounds from `matrixblocks`. Change only the main limits and watch all four margins follow. Keep the cell borders and labels here, leaving the block edges clear next to the strips.

b = matrixblocks(heat)[3, 3]
@assert (b.colblock.lo, b.colblock.hi) == (8.75, 12.75)
@assert (b.rowblock.lo, b.rowblock.hi) == (0, 4)
xlims!(ax, b.colblock.lo, b.colblock.hi)
ylims!(ax, b.rowblock.lo, b.rowblock.hi)
fig
save("road.png", fig); # hide
@assert minimum(top.finallimits[])[1] ≈ x.lo[][9] # hide
@assert maximum(right.finallimits[])[2] ≈ y.hi[][9] # hide
@assert counts[][9] == 4 # hide

# ![只显示 mpg、wt 和 qsec 的三行三列，色带和柱子一起放大，mpg 的横柱仍停在 4](road.png)
#en ![Only mpg, wt and qsec remain in view. The strips and bars expand with the cells and the mpg count stays at 4.](../../../../generated/cases/layout/road.png)
#
# ## 只用 Road 的三项重算
#en ## Recompute counts within Road
#
# 同样的三行，左边保留全表统计，右边只看另两项。逐行按索引排除自身，避免依赖对角线的数值。`mpg` 在全表中有四项达标，缩放后仍有四项，取子表后只剩 `wt`。
#en The left view keeps counts against ten other variables. The right compares each row with just two others. Exclude self by index so the calculation works independently of the diagonal values. Four partners qualify for `mpg` before and after zoom. Only `wt` qualifies within Road.

road = view(R, b.originalrows, b.originalcols)
@assert road == [1 -0.87 0.42; -0.87 1 -0.17; 0.42 -0.17 1]
partners(M, i) = [j for j in axes(M, 2) if j != i && abs(M[i, j]) >= 0.70]
@assert labels[partners(R, 1)] == ["cyl", "disp", "hp", "wt"]
local_counts = [length(partners(road, i)) for i in axes(road, 1)]
@assert local_counts == [1, 1, 0]
ids = b.originalrows
names3 = labels[ids]
trio = MatrixData(road; rownames=names3, colnames=names3,
                  rowweights=space[ids], colweights=space[ids])
compare = Figure(size=(940, 340), fontsize=15)
for (k, title) in enumerate(("A   Zoom   /   10 partners", "B   Road   /   2 partners"))
    panel = Axis(compare[1, 2k-1]; title)
    data, layout = k == 1 ? (D, L) : (trio, MatrixLayout(trio))
    q = matrixplot!(panel, data; layout, matrixticks=true, gridvisible=true,
        gridcolor=:white, colormap=:RdBu, encode=(color=:value => Scale(domain=(-1, 1)),))
    block = last(matrixblocks(q))
    xlims!(panel, block.colblock.lo, block.colblock.hi)
    ylims!(panel, block.rowblock.lo, block.rowblock.hi)
    bars = marginalaxis(compare[1, 2k], q, :row; xticks=0:2:6, xlabel="|r| ≥ 0.70")
    vars = axisvars(q, :row)
    n = k == 1 ? counts[][b.rows] : local_counts
    centers = vars.centers[][block.rows]
    barplot!(bars, centers, n; direction=:x, width=space[ids], color="#436883")
    text!(bars, n, centers; text=string.(n), offset=(6, 0), align=(:left, :center),
          xautolimits=false, yautolimits=false)
    xlims!(bars, 0, 6)
    hideydecorations!(bars)
    colsize!(compare.layout, 2k, 130)
    for (i, r) in enumerate(block.rows), (j, s) in enumerate(block.cols)
        item = cellat(q, cellcenter(q, r, s))
        @assert (item.rowname, item.colname, item.value) == (names3[i], names3[j], road[i, j])
    end
end
save("road-counts.png", compare); # hide
for (side, dim) in ((top,1), (col,1), (row,2), (right,2)) # hide
    @assert all(f -> f(side.scene.viewport[])[dim] == f(ax.scene.viewport[])[dim], (minimum, maximum)) # hide
end # hide

# ![两张 Road 热图相同。全表统计的 mpg 柱长为 4，子表的三根柱长为 1、1、0](road-counts.png)
#en ![Identical Road cells. The full mpg count is four. The subset counts are one, one and zero.](../../../../generated/cases/layout/road-counts.png)
#
# 用 `autolimits!(ax)` 恢复全图。[下一篇](trees.md)将按聚类树的叶序重排，再用色带对照原来的类别。
#en Restore the full view with `autolimits!(ax)`. [Next](trees.md), order the matrix by tree leaves and compare the clusters with the original families.
#
# API 速查　[`marginalaxis`](@ref) · [`axisvars`](@ref) · [`axismeta`](@ref) · [`axisstat`](@ref) · [`matrixlegend`](@ref)
#en API reference　[`marginalaxis`](@ref) · [`axisvars`](@ref) · [`axismeta`](@ref) · [`axisstat`](@ref) · [`matrixlegend`](@ref)
