# # 分块查询与条件式边框
#en # Block queries and conditional outlines
#
# 一张相关矩阵的行和列都分成两组，图上就有四个块。我们先找出右上块里的指标，给它加框，再用一个条件框出所有跨组的块。
#en Two groups on each axis make four blocks. Find the variables in the upper right block, outline it, then use one condition to outline every block that compares different groups.
#
# ## 准备排好序的聚类结果
#en ## Start with a cluster order
#
# 下面直接使用 11 个汽车指标的聚类结果。`order` 从左到右列出指标在原表中的编号，`cluster` 按原表顺序记录每个指标的簇号。
#en Start with a clustering of 11 vehicle variables. `order` lists the original variable numbers from left to right. `cluster` gives each variable’s cluster in the original order.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()

order   = [11, 6, 4, 2, 3, 7, 8, 1, 5, 9, 10]
cluster = [ 2, 1, 1, 1, 2, 1, 2, 2, 2, 2,  1]

labels[order]
cluster[order]  # [1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2]
nothing # hide

# 按这个顺序，第 5 个指标 `disp` 和第 6 个指标 `qsec` 之间就是两簇的分界。
#en In this order, the boundary falls between `disp` in position 5 and `qsec` in position 6.
#
# | 显示位置 | 簇号 | 指标 |
# |---|---|---|
# | 1–5 | 1 | carb、wt、hp、cyl、disp |
# | 6–11 | 2 | qsec、vs、mpg、drat、am、gear |
#en | Display positions | Cluster | Variables |
#en |---|---|---|
#en | 1–5 | 1 | carb, wt, hp, cyl, disp |
#en | 6–11 | 2 | qsec, vs, mpg, drat, am, gear |
#
# ## 按簇分块
#en ## Split both axes into blocks
#
# 相关矩阵的两轴使用相同的指标。`rowperm` 和 `colperm` 决定显示顺序，`rowgroups` 和 `colgroups` 把排好序后相邻且簇号相同的行、列分别合成一段。
#en Both axes use the same variables. `rowperm` and `colperm` set their display order. In that order, `rowgroups` and `colgroups` join consecutive rows or columns with the same cluster ID.

D = MatrixData(R; rownames=labels, colnames=labels)
L = MatrixLayout(D;
    rowperm=order, colperm=order,
    rowgroups=cluster, colgroups=cluster)
nothing # hide

# 如果手里的矩阵和标签已经排好序，省略 `rowperm` 和 `colperm`，直接传入排好序的分组向量。只给顺序而不给分组时，每条轴都只有一块。
#en If the matrix and labels are already sorted, omit `rowperm` and `colperm` and supply the group vectors in that same order. Without grouping, each axis has just one block.
#
# ## 查行块和列块
#en ## Look up row and column blocks
#
# **行块从上往下数。** `rowblocks(L)` 返回所有行块。取第一个，看看它覆盖图上的哪几行。
#en **Count row blocks from the top.** `rowblocks(L)` returns all row blocks. Take the first one and check which rows it covers.

rows = rowblocks(L)
length(rows)             # 2
rows[1].indices          # 1:5
rows[1].originalindices  # [11, 6, 4, 2, 3]
nothing # hide

# **列块从左往右数。** 用 `colblocks(L)` 取第二个列块。`indices` 给出图上的位置，`originalindices` 给出同一批指标在 `R` 中的编号。
#en **Count column blocks from the left.** Take the second block from `colblocks(L)`. `indices` gives positions on the plot and `originalindices` gives the corresponding column numbers in `R`.

cols = colblocks(L)
length(cols)             # 2
cols[2].indices          # 6:11
cols[2].originalindices  # [7, 8, 1, 5, 9, 10]
nothing # hide

# ## 用两个块号取一块数据
#en ## Extract a block by its two indices
#
# `matrixblocks(L)` 把行块和列块排成一张小表。和取矩阵元素一样，先写行号，再写列号。这里的 `B[1, 2]` 指第一行块和第二列块的交叉区域。
#en `matrixblocks(L)` arranges the blocks like a matrix. Give the row block first and the column block second. `B[1, 2]` is where the first row block meets the second column block.
#
# | 块号 | 第 1 列块 · 1–5 列 | 第 2 列块 · 6–11 列 |
# |---|---|---|
# | 第 1 行块 · 1–5 行 | `B[1, 1]` | **`B[1, 2]`** |
# | 第 2 行块 · 6–11 行 | `B[2, 1]` | `B[2, 2]` |
#en | Block indices | Column block 1 · 1–5 | Column block 2 · 6–11 |
#en |---|---|---|
#en | Row block 1 · 1–5 | `B[1, 1]` | **`B[1, 2]`** |
#en | Row block 2 · 6–11 | `B[2, 1]` | `B[2, 2]` |

B = matrixblocks(L)
size(B)                  # (2, 2)
b = B[1, 2]
b.rows, b.cols           # (1:5, 6:11)
b.rowgroup, b.colgroup   # (1, 2)
nothing # hide

# `b` 描述这块的位置。要读出里面的 30 个相关系数，用 `b.originalrows` 和 `b.originalcols` 回到原矩阵取值。
#en `b` describes the block’s location. To read its 30 correlations, use `b.originalrows` and `b.originalcols` to index the input matrix.

part = view(R, b.originalrows, b.originalcols)
size(part)   # (5, 6)
part[2, 3]   # -0.87
nothing # hide

# 对照上面的指标表，第一簇的第 2 项是 `wt`，第二簇的第 3 项是 `mpg`。所以 `part[2, 3]` 就是原表的 `R[6, 1]`。
#en In the table above, `wt` is second in cluster 1 and `mpg` is third in cluster 2. So `part[2, 3]` reads `R[6, 1]`.
#
# ## 给块加框线
#en ## Draw block outlines
#
# 画热图只需 `fig, ax, p = matrixplot(D; layout=L)`。这里用同一份布局画气泡图，后面的加框语句两种图都能用。气泡越大，相关性越强。红色表示负相关，蓝色表示正相关。对角格写指标名。
#en For a heatmap, use just `fig, ax, p = matrixplot(D; layout=L)`. Here we’ll draw bubbles. The same outline commands work for both. Larger bubbles show stronger correlations. Red indicates negative values and blue indicates positive values. The diagonal cells show the variable names.

fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), mask=!Diag,
    encode=(size=c -> 0.93 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    colormap=:RdBu, gridvisible=true,
    axis=(aspect=DataAspect(),), figure=(size=(660, 620),))
matrixplot!(p; glyph=NumberGlyph(), mask=Diag, encode=(text=c -> c.rowname, color=:red))
hidespines!(ax)
nothing # hide

# **先框出全部四块。** `gridvisible=true` 画的是每个格子的细线。用 `matrixgrid!` 打开 `blockvisible`，再用 `blockwidth` 设置块框的线宽。
#en **Outline all four blocks.** `gridvisible=true` draws thin lines around cells. Use `matrixgrid!` to turn on `blockvisible` and set the outline width with `blockwidth`.

matrixgrid!(p; blockvisible=true, blockwidth=2)
fig
save("block-indices.png", fig); # hide

# ![四个块在 disp 和 qsec 之间分界，左上块有五行五列，右下块有六行六列](block-indices.png)
#en ![Four blocks meet between disp and qsec. The upper left is five by five and the lower right is six by six.](../../../../generated/guide/axes/block-indices.png)
#
# **只框右上块。** 取块写 `B[1, 2]`，选框就把同一对编号写进 `blockmask`。它接受一个坐标列表，所以只选一块也要加方括号。
#en **Outline just the upper right block.** Pass the two indices from `B[1, 2]` to `blockmask`. It takes a list of coordinates, so keep the square brackets even for one block.

matrixgrid!(p; blockmask=[(1, 2)])
fig
save("one-block.png", fig); # hide

# ![右上框覆盖五行六列，框内第 2 行第 3 列的红色大气泡对应 wt 与 mpg](one-block.png)
#en ![The five-by-six outline encloses a large red bubble at local row 2, column 3 for wt and mpg.](../../../../generated/guide/axes/one-block.png)
#
# ## 用条件批量加框
#en ## Outline multiple blocks with a condition
#
# **框出同一簇内部的相关性。** 这里两轴的簇顺序相同，直接用 `Diag` 选取行块号等于列块号的所有块，即左上和右下两块。
#en **Show correlations within clusters.** Both axes list clusters in the same order. `Diag` selects every block whose row and column numbers match, here the upper left and lower right.

matrixgrid!(p; blockmask=Diag)
fig
save("diagonal-blocks.png", fig); # hide

# ![两个对角框各包住一簇，跨簇气泡仍然可见](diagonal-blocks.png)
#en ![Two diagonal outlines enclose one cluster each. Cross-cluster bubbles remain visible.](../../../../generated/guide/axes/diagonal-blocks.png)
#
# **改为框出跨簇的相关性。** `Where` 会把每个块依次交给条件函数。这里的 `b` 和刚才取出的块有相同的属性。行簇号与列簇号不同时，条件为真，这个块就会加框。
#en **Switch to correlations across clusters.** `Where` passes each block to a function. Its argument `b` has the same fields as the block you queried earlier. Return `true` to outline the block, here whenever its row and column clusters differ.

across = Where(b -> b.rowgroup != b.colgroup)
matrixgrid!(p; blockmask=across)
fig
save("block-groups.png", fig); # hide

# ![右上和左下两个跨簇块同时加框，两个对角块的框线消失](block-groups.png)
#en ![The upper right and lower left blocks are outlined together. The diagonal outlines are gone.](../../../../generated/guide/axes/block-groups.png)
#
# 这次选中了 `(1, 2)` 和 `(2, 1)`。四次绘图只换了框线，`wt` 与 `mpg` 的气泡一直留在原位。试着把条件改成 `Where(b -> b.rowgroup == 1)`，上方两块就会同时加框。
#en This selects `(1, 2)` and `(2, 1)`. Only the outlines changed across the four views. The `wt` and `mpg` bubble stayed in place. Try `Where(b -> b.rowgroup == 1)` to outline both blocks in the top row.
#
# **块号和组名何时不同？** 假设两轴的组名都是 `[:A, :B, :A]`。两段 `:A` 被 `:B` 隔开，分别是第 1 块和第 3 块。`Diag` 选中三个同号块，`Where(b -> b.rowgroup == b.colgroup)` 还会选中 `(1, 3)` 和 `(3, 1)`，共五块。
#en **When do indices and labels differ?** With `[:A, :B, :A]` on each axis, `:B` separates the two runs of `:A` into blocks 1 and 3. `Diag` selects three blocks. `Where(b -> b.rowgroup == b.colgroup)` also selects `(1, 3)` and `(3, 1)`, for five in total.
#
# `matrixgrid!` 会保留省略的设置。用 `blockmask=nothing` 恢复全选，`blockmask=[]` 清空选择，`blockvisible=false` 暂时隐藏框线。
#en `matrixgrid!` keeps omitted settings. Use `blockmask=nothing` to select all blocks, `blockmask=[]` to clear the selection, or `blockvisible=false` to hide outlines temporarily.
#
# ## 在块内标出中心和锚点
#en ## Mark the center and an anchor
#
# 图已经画好时，`rowblocks`、`colblocks` 和 `matrixblocks` 都可以直接查询图层 `p`。用 `b.center` 取中心，用 `blockanchor` 从左下角向右走四分之一块宽、向上走四分之三块高。两个点都用数据坐标表示。
#en Once the plot exists, `rowblocks`, `colblocks` and `matrixblocks` also accept the layer `p`. Use `b.center` for the center. For the other point, `blockanchor` measures a quarter of the width to the right and three quarters of the height up from the lower left. Both points use data coordinates.

b = matrixblocks(p)[1, 2]
point = blockanchor(b, (0.25, 0.75))
scatter!(ax, [b.center, point]; color=:gold, strokecolor=:black, strokewidth=2, markersize=16)
fig
save("block-anchors.png", fig); # hide

# ![右上块中两个黄点分别位于中心和中心的左上方](block-anchors.png)
#en ![Two gold dots in the upper right block mark its center and a point above and left of center.](../../../../generated/guide/axes/block-anchors.png)
#
# 布局变化后，重新查询块和位置。索引视图按只读使用。
#en Query blocks and positions again after a layout change. Treat index views as read-only.
#
# 继续看[按用途分块](../../cases/layout/blocks.md)、[间隙区域](gaps.md)或[重分组时处理越界编号](updates.md)。
#en Continue with [blocks by purpose](../../cases/layout/blocks.md), [gap regions](gaps.md) or [out-of-range selections after regrouping](updates.md).
#
# API 速查　[`rowblocks`](@ref) · [`colblocks`](@ref) · [`matrixblocks`](@ref) · [`blockanchor`](@ref) · [`matrixplot`](@ref) · [`matrixgrid!`](@ref) · [`Where`](@ref)
#en API reference　[`rowblocks`](@ref) · [`colblocks`](@ref) · [`matrixblocks`](@ref) · [`blockanchor`](@ref) · [`matrixplot`](@ref) · [`matrixgrid!`](@ref) · [`Where`](@ref)
