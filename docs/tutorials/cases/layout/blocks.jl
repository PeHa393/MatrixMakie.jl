# # 非等宽矩阵、分块与条件式边框
#en # Unequal cell sizes, blocks and conditional outlines
#
# 在[汽车指标表](../layout.md)里，`mpg` 和 `wt` 隔了四列。先给它们多留一点空间，再把同类指标排在一起。最后保留整张热图，只给组内强相关的指标对标数值。
#en Four columns separate `mpg` and `wt` in the [vehicle table](../layout.md). Give them more space, bring related variables together, then label strong pairs within each group while keeping the full heatmap.
#
# ## 加宽两列，也加高对应的行
#en ## Enlarge two columns and their matching rows
#
# 按原表顺序给每个指标记录名称、类别和绘图权重。行列表示同一批指标，两边可以共用 `meta`。`:space` 让 `mpg` 和 `wt` 各占 1.5 个单位，其余各占 1 个单位。格子大小表示阅读时的侧重点，相关系数仍由颜色表示。
#en Record a name, family and layout weight for each variable in the original order. Both axes describe the same variables and can share `meta`. The `:space` field gives `mpg` and `wt` 1.5 units each and every other variable one unit. Cell size draws attention to selected variables. Color encodes the correlation.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
family = split("Road Engine Engine Engine Drive Road Road Engine Drive Drive Engine")
space = [s in ("mpg", "wt") ? 1.5 : 1.0 for s in labels]
meta = (name=labels, family=family, space=space)
D = MatrixData(R; rowdata=meta, coldata=meta, rownames=:name, colnames=:name,
    rowweights=:space, colweights=:space)

fig, ax, heat = matrixplot(D; colormap=:RdBu, encode=(color=:value => Scale(domain=(-1, 1)),),
    gridvisible=true, gridcolor=:white, gridwidth=1, figure=(size=(770, 670),),
    axis=(aspect=DataAspect(), xaxisposition=:top, xticksvisible=false, yticksvisible=false))
hidespines!(ax)
matrixlegend(fig[1, 2], heat; title="r")
fig
save("weighted.png", fig); # hide

# ![原表顺序的热图，第一行和第六行较高，第一列和第六列较宽，交点为深红色](weighted.png)
#en ![The first and sixth rows and columns are enlarged in the original order. Their off-diagonal intersections are dark red.](../../../../generated/cases/layout/weighted.png)
#
# ## 把三类指标排成连续的块
#en ## Arrange the three families in contiguous blocks
#
# 分组只合并相邻的同名项。先用 `sortperm` 得到传动系统 `Drive`、发动机 `Engine`、燃耗与性能 `Road` 的显示顺序，组内保留原来的次序。把同一个置换交给两轴，对角线仍是各项与自身的相关。`R` 和 `meta` 都保持原样。
#en Grouping joins adjacent entries with the same key. Use `sortperm` to put the drivetrain (`Drive`) first, followed by the engine (`Engine`) and economy and performance (`Road`). Each family keeps its original internal order. Applying the same permutation to both axes keeps self-correlations on the diagonal. Leave `R` and `meta` in their original order.

order = sortperm(family)
L = MatrixLayout(D; rowperm=order, colperm=order, rowgroups=:family, colgroups=:family,
    rowgap=[0.25, 0.5], colgap=[0.25, 0.5])
@assert L.x.blocks == L.y.blocks == [1:3, 4:8, 9:11]
@assert labels[order[9:11]] == ["mpg", "wt", "qsec"]

updatedata!(heat => D; layout=L)
matrixgrid!(heat; blockvisible=true, blockcolor=:gray35, blockwidth=1.4)
fig
save("blocks.png", fig); # hide

# ![热图按三类指标切成九块，右下角的 mpg 和 wt 相邻，第二道间隙比第一道宽一倍](blocks.png)
#en ![Three families form nine blocks. The second gap is twice as wide as the first, with mpg and wt adjacent in the bottom right block.](../../../../generated/cases/layout/blocks.png)
#
# 三块之间有两道缝，按显示顺序各填一个宽度。`rowgap` 和 `colgap` 与权重共用数据坐标单位。前三列各宽 1，第一道列间隙从 3 延伸到 3.25。用 `cellat` 试一下，缝里查不到格子。
#en Three blocks leave two gaps. Supply one size per boundary in display order. The `rowgap` and `colgap` values use the same data units as the weights. The first three columns are one unit each, so the first gap runs from 3 to 3.25. Try `cellat` inside it.

c = cellat(heat, cellcenter(heat, 9, 10))
@assert (c.i, c.j, c.value) == (1, 6, -0.87)
gap = colgaps(heat)[1].center
@assert gap == 3.125 && isnothing(cellat(heat, gap, L.y.centers[9]))
@assert gapat(heat, gap, L.y.centers[9]).col.index == 1

# ## 取出 Road，只框三个对角块
#en ## Extract Road and outline three diagonal blocks
#
# 全部九个块都在。右下块的输入行列是第 1、6、7 项。按同一顺序读出名称与子表，再把共享边框改为 `Diag`。跨组颜色和矩阵范围保持不变。
#en All nine blocks are present. The bottom right uses input rows and columns 1, 6 and 7. Read names and values in that order, then switch the shared outlines to `Diag`. Cross-family colors and matrix limits stay fixed.

b = matrixblocks(heat)[3, 3]
@assert b.originalrows == b.originalcols == [1, 6, 7]
road = view(R, b.originalrows, b.originalcols)
println((rows=labels[b.originalrows], cols=labels[b.originalcols], values=road))
@assert L.x.limits == L.y.limits == (0, 12.75)
matrixgrid!(heat; blockmask=Diag, blockwidth=2.5)
@assert matrixlayout(heat) === L
save("family-outlines.png", fig); # hide

# ![热图仍有九块，深框只围住 Drive、Engine 和 Road 三个对角块](family-outlines.png)
#en ![All nine blocks remain. Dark borders enclose only the Drive, Engine and Road diagonal blocks.](../../../../generated/cases/layout/family-outlines.png)
#
# `blockmask` 的谓词接收块。接下来给文字层的 `Where` 接收单元格，可以读取每格的值。
#en A `blockmask` predicate receives a block. The next `Where` predicates receive cells and can read individual values.

# ## 只标出组内的强相关
#en ## Label strong pairs within each family
#
# `Upper` 按显示位置选严格上三角，每对只出现一次。再用两个 `Where` 条件要求行列同组，且相关系数的绝对值至少为 0.70。条件只交给文字层，跨组的色块仍然可见。
#en `Upper` selects the strict upper triangle in display order, so each pair appears once. Two `Where` predicates require a shared family and an absolute correlation of at least 0.70. Apply the mask to the text layer alone so the colors of cross-family pairs remain visible.

same = Where(c -> c.rowgroup == c.colgroup)
strong = Where(c -> abs(c.value) >= 0.70)
numbers = matrixplot!(heat; glyph=NumberGlyph(), mask=Upper & same & strong,
    encode=(text=c -> @sprintf("%.2f", c.value), color=:white, fontsize=14))
fig
save("within.png", fig); # hide
rank = invperm(order)
expected = Dict(minmax(rank[i], rank[j]) => R[i, j] for i in 1:11 for j in i+1:11
                if family[i] == family[j] && abs(R[i, j]) >= 0.70)
@assert length(expected) == 11 && expected[(9, 10)] == -0.87
@assert count(k -> k[1] >= 9, keys(expected)) == 1 && R[1, 3] == -0.85
encoded = numbers.encoded[] # hide
@assert length(encoded.cells) == length(expected) # hide
@assert Dict(Tuple(k) => v.text for (k,v) in zip(encoded.cells, encoded.params)) == # hide
    Dict(k => @sprintf("%.2f", r) for (k,r) in expected) # hide

# ![三个对角块的上三角共标出 11 对强相关指标，右下块只有 mpg 与 wt 标着负 0.87](within.png)
#en ![Eleven strong pairs are labeled in the upper halves of the diagonal blocks. Only mpg and wt carry a label of −0.87 in the last block.](../../../../generated/cases/layout/within.png)
#
# `mpg` 与排量 `disp` 的相关系数也有 −0.85，分属两组，所以只有颜色。要比较所有强相关，去掉 `same` 即可。若只关心显示时相邻的两项，可以把 `same` 换成 `Where(c -> c.col == c.row + 1)`，这会跨过组间隙。
#en The correlation between `mpg` and displacement (`disp`) is −0.85. They belong to different families, so only the color appears. Drop `same` to compare all strong pairs. To check adjacent display positions instead, replace `same` with `Where(c -> c.col == c.row + 1)`. This can cross a gap.
#
# [下一篇](annotations.md)沿用这张图，在边上标出类别，再统计每个指标与其余十项的关系。
#en [Next](annotations.md), add category strips and summarize how each variable relates to the other ten.
#
# 回查[按编号和组名选框](../../guide/axes/blocks.md)或[间隙坐标](../../guide/axes/gaps.md)。
#en Revisit [outlines by number or label](../../guide/axes/blocks.md) or [gap coordinates](../../guide/axes/gaps.md).
#
# API 速查　[`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`updatedata!`](@ref) · [`matrixgrid!`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref) · [`Upper`](@ref) · [`Where`](@ref)
#en API reference　[`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`updatedata!`](@ref) · [`matrixgrid!`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref) · [`Upper`](@ref) · [`Where`](@ref)
