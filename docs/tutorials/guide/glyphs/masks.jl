# # 掩膜 · 选择哪些格子
#en # Masks and cell selection
#
# `mask` 决定本图层在哪些格子里画图元。省略它等同于 `mask=nothing`，所有格子都通过筛选。下面用[六格订单表](../../bubbles.md)试一试。先固定填色，这样订单数为 0 的格子也能看见。
#en `mask` selects cells for one layer. Omitting it is equivalent to `mask=nothing`, which selects every cell. Try the [six order counts](../../bubbles.md) with a fixed fill so even a zero stays visible.

using CairoMakie, MatrixMakie

A = [2 0 6; 1 4 3]
fig0, ax0, tiles = matrixplot(A; glyph=Tile(), mask=Upper,
    encode=(color=:teal,), gridvisible=true, gridcolor=:gray80);

# ## 按位置或数值选择
#en ## Select by position or value
#
# 只改 `mask`，观察青色格子的位置。矩形矩阵也能按三角区筛选。上三角包含右下角的 3，因为它在第 2 行、第 3 列。
#en Change just `mask` and follow the teal cells. Triangular masks work on rectangular matrices too. The bottom-right 3 belongs to the upper triangle because it is in row 2, column 3.
#
# ```@setup masks
# let
#     f = Figure(size=(880, 188), fontsize=17)
#     for (k, (label, rule, n)) in enumerate((("nothing", nothing, 6), ("Upper", Upper, 3),
#                                          ("Diag", Diag, 2), ("Lower", Lower, 1)))
#         ax = Axis(f[1,k]; title=label, aspect=DataAspect(), limits=(0, 3, 0, 2))
#         hidedecorations!(ax)
#         p = matrixplot!(ax, A; glyph=Tile(), mask=rule, encode=(color=:teal,),
#                         gridvisible=true, gridcolor=:gray82)
#         @assert length(p.encoded[].cells) == n
#         matrixplot!(p; glyph=NumberGlyph(), encode=(text=c -> string(c.value), color=:gray65, fontsize=21))
#         matrixplot!(p; glyph=NumberGlyph(), mask=rule, encode=(text=c -> string(c.value), color=:white, fontsize=21))
#     end
#     save("mask_regions.png", f)
# end
# ```
#
# ![青色从左到右标出全部六格、上三角的三格、对角线的两格、下三角的一格。灰字保留未选中的原值](mask_regions.png)
#en ![Teal marks all six cells, three above the diagonal, two on it and one below. Gray numbers show excluded values.](../../../../generated/guide/glyphs/mask_regions.png)
#
# | 写法 | 选中条件 | 选中的值 |
# |---|---|---|
# | `mask=nothing` | 默认全选 | 全部六格 |
# | `mask=Upper` | 显示行号小于列号 | 0、6、3 |
# | `mask=Diag` | 显示行列号相同 | 2、4 |
# | `mask=Lower` | 显示行号大于列号 | 1 |
# | `mask=Nonzero(:value)` | 主矩阵里的有限非零数 | 除 0 外的五格 |
# | `mask=Where(c -> c.value >= 3)` | 自定义条件 | 6、4、3 |
#en | Setting | Selection | Values |
#en |---|---|---|
#en | `mask=nothing` | All cells by default | All six |
#en | `mask=Upper` | Display row smaller than column | 0, 6, 3 |
#en | `mask=Diag` | Equal display indices | 2, 4 |
#en | `mask=Lower` | Display row larger than column | 1 |
#en | `mask=Nonzero(:value)` | Finite nonzero numbers in the main matrix | All five except zero |
#en | `mask=Where(c -> c.value >= 3)` | A custom condition | 6, 4, 3 |
#
# ## 写自己的掩膜
#en ## Write a custom mask
#
# 单独的条件可以直接写成 `mask=c -> c.value >= 3`。[`c` 是当前单元格](../contexts/metadata.md#从-c-读取数据)，箭头右边的表达式决定是否选中。只有 `true` 选中，`false` 和 `missing` 跳过，其他返回值报错。
#en A single condition can be written as `mask=c -> c.value >= 3`. The function receives the [current cell `c`](../contexts/metadata.md#Read-data-from-c). Only `true` selects it. Both `false` and `missing` skip it. Other results raise an error.
#
# | 要判断什么 | 在 `c` 上读什么 |
# |---|---|
# | 画面中的位置 | `c.row`、`c.col`，随排序变化 |
# | 原矩阵位置 | `c.i`、`c.j` |
# | 当前值或另一张表的值 | `c.value`、`c.data.p`（需有名为 `p` 的矩阵） |
# | 行列属性 | 例如 `c.rowdata.group`、`c.coldata.group`，需先[提供对应字段](../axes/data.md) |
#en | What to test | Fields of `c` |
#en |---|---|
#en | Position on screen | `c.row` and `c.col` follow display order |
#en | Original position | `c.i` and `c.j` |
#en | Current value or another matrix | `c.value` or `c.data.p` if a matrix named `p` exists |
#en | Row and column properties | For example, `c.rowdata.group` and `c.coldata.group` after [providing these fields](../axes/data.md) |
#
# 要组合条件，用 `Where` 包住函数。`&` 取交集，`|` 取并集，`!` 取补集。下面把门槛从 3 提到 5，最后恢复全选。每一步都在同一个图层上操作。
#en Wrap the function in `Where` to combine masks. Use `&` for intersection, `|` for union and `!` for complement. Raise the cutoff from 3 to 5 on the same layer, then restore all cells.

atleast(t) = Where(c -> c.value >= t)
Makie.update!(tiles; mask=Upper & atleast(3))
@assert A[tiles.encoded[].cells] == [6, 3] # hide
Makie.update!(tiles; mask=Upper & atleast(5))
@assert A[tiles.encoded[].cells] == [6] # hide
Makie.update!(tiles; mask=nothing)
@assert length(tiles.encoded[].cells) == 6 # hide

# 第一次保留 6 和 3，第二次只留 6，最后六格全部恢复。再试试 `Upper | Diag`（含对角线的上三角）、`!Diag`（去掉对角线）和 `Where(c -> abs(c.row - c.col) <= 1)`（对角线及两侧各一条带）。
#en The first update keeps 6 and 3, the second keeps only 6, and the last restores all six. Try `Upper | Diag` to include the diagonal, `!Diag` to exclude it, or `Where(c -> abs(c.row - c.col) <= 1)` for the diagonal and its two neighbors.
#
# 如果 `f(c)` 返回 `missing`，`Where(f)` 先把它判为未选中，所以 `!Where(f)` 会选中它。把取反写进谓词 `Where(c -> !f(c))` 则仍会跳过它。通过掩膜后，[无效的图元参数](styles.md)也可能使格子留白。
#en If `f(c)` returns `missing`, `Where(f)` excludes the cell, so `!Where(f)` includes it. Negating inside the function with `Where(c -> !f(c))` still skips it. [Invalid glyph parameters](styles.md) can also leave a selected cell blank.
#
# ## 案例 · 传感器相关矩阵
#en ## Sensor correlations
#
# 12 个传感器两两相关，交换行列得到的相关系数相同。把上三角留给数值，下三角留给气泡，对角线标设备名。这样每对设备只需比较一次。
#en Correlations between 12 sensors are symmetric. Put numbers above the diagonal, bubbles below and sensor IDs on the diagonal. Each pair can be compared in one place.
#
# ## 按显示位置划分区域
#en ## Split the display into regions
#
# 模拟 240 次同步读数。三个机组各有四个传感器，每组共享一条信号，最后一个传感器极性相反。`cor` 对各列求相关。行列使用同一排列，确保对角线上仍是同一台设备。
#en Simulate 240 synchronized readings from three units with four sensors each. Each unit has a common signal and its fourth sensor has reversed polarity. `cor` correlates columns. Apply the same order to both axes so the diagonal still pairs each sensor with itself.

using Random, Statistics, Printf

rng = Xoshiro(27)
unit = repeat(["A", "B", "C"], 4)
signal = randn(rng, 240, 3)
readings = [signal[t, mod1(j, 3)] * (j > 9 ? -1 : 1) + 0.55 * randn(rng)
            for t in 1:240, j in 1:12]
R = cor(readings)
ids = unit .* string.(repeat(1:4, inner=3))
D = MatrixData(R; rownames=ids, colnames=ids)
order = sortperm(unit)
L = MatrixLayout(D; rowperm=order, colperm=order,
    rowgroups=unit, colgroups=unit, rowgap=0.2, colgap=0.2);

# `Upper` 选择 `c.row < c.col`，`Lower` 选择 `c.row > c.col`，`Diag` 选择相等的位置。它们看的是重排后的行列号。`c.i` 和 `c.j` 始终指向原矩阵。
#en `Upper` tests `c.row < c.col`, `Lower` tests `c.row > c.col` and `Diag` tests equality. They use display indices after reordering. `c.i` and `c.j` always refer to the original matrix.

bubbles = Layer(Bubble(); colormap=:RdBu,
    encode=(size=Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.84)),
            color=:value => Scale(domain=(-1, 1))))
fig, ax, p = matrixplot(D, bubbles; layout=L, mask=Lower,
    legend=(values=-1:0.5:1, title="Correlation"),
    gridvisible=true, gridcolor=:gray88, axis=(xaxisposition=:top,),
    figure=(size=(740, 660),))
labels = matrixplot!(p; glyph=NumberGlyph(), mask=Upper,
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=13,
            color=c -> abs(c.value) >= 0.7 ? :midnightblue : :gray55))
matrixplot!(p; glyph=NumberGlyph(), mask=Diag,
    encode=(text=c -> c.rowname, color=:teal, fontsize=16))
fig
save("masks.png", fig); # hide

# ![三个机组沿对角线成块，左下方显示红蓝气泡，右上方标出相关系数](masks.png)
#en ![Three units form diagonal blocks with bubbles below and coefficients above.](../../../../generated/guide/glyphs/masks.png)
#
# ## 组合位置和数据条件
#en ## Combine position and data filters
#
# `Where(f)` 把单元格传给 `f`。返回 `true` 才选中，`false` 和 `missing` 都跳过。用 `&` 求交、`|` 求并、`!` 取反。例如 `(Upper | Diag) & strong` 保留上三角及对角线上的强相关，`!Diag` 排除对角线。
#en `Where(f)` passes the cell to `f`. Only `true` selects it. Both `false` and `missing` skip it. Use `&` for intersection, `|` for union and `!` for negation. For instance, `(Upper | Diag) & strong` keeps strong correlations on or above the diagonal. `!Diag` excludes the diagonal.

strong = Where(c -> abs(c.value) >= 0.7)
same = Where(c -> c.rowgroup == c.colgroup)
Makie.update!(labels; mask=Upper & strong & same)
Makie.update!(p; mask=Lower & !same)
@assert cellat(p, cellcenter(p, 2, 1)).value == R[4, 1]
@assert length(labels.index_map[]) == count(i -> i[1] < i[2] && unit[i[1]] == unit[i[2]] && abs(R[i]) >= 0.7, CartesianIndices(R)) # hide
@assert length(p.index_map[]) == 48 # hide
nothing # hide

# 现在右上角只标同组强相关，左下角只看跨组关系。`mask` 只作用于本层。没画气泡的格子仍可查询，自动尺度仍统计整个数据源。要改变统计样本，见 [`Source` 的统计范围](encoding.md)。
#en Labels now show strong within-unit pairs and bubbles show only cross-unit pairs. Each `mask` affects its layer alone. Hidden cells remain queryable and automatic scales still use the whole source. To change the statistical sample, see [source scope](encoding.md).
#
# ## 从稀疏矩阵选非零值
#en ## Select nonzero sparse entries
#
# 只存下绝对值达到 `0.7` 的相关系数。`Nonzero(:value)` 可利用稀疏列中的存储位置。再与 `!Diag` 相交，去掉传感器与自身的相关。
#en Store only correlations with magnitude at least `0.7`. `Nonzero(:value)` can use stored positions in sparse columns. Intersect with `!Diag` to remove self-correlations.

using SparseArrays

S = sparse(ifelse.(abs.(R) .>= 0.7, R, 0.0))
D2 = MatrixData(S; rownames=ids, colnames=ids)
fig2, ax2, q = matrixplot(D2, bubbles; layout=L, mask=Nonzero(:value) & !Diag,
    blockvisible=true, blockcolor=:gray65, gridvisible=true, gridcolor=:gray90,
    axis=(xaxisposition=:top,), figure=(size=(650, 630),))
@assert 12 < nnz(S) < length(S)
fig2
save("sparse_pairs.png", fig2); # hide
@assert length(q.index_map[]) == nnz(S) - 12 # hide

# ![只显示强相关的非对角元素，三块中的反向传感器对应红色气泡](sparse_pairs.png)
#en ![Strong off-diagonal pairs remain. Reversed sensors form red bubbles in each block.](../../../../generated/guide/glyphs/sparse_pairs.png)
#
# `Nonzero(:name)` 检查指定矩阵里的原值，只保留有限非零数。显式存储的零、`missing`、`NaN` 和无穷值都跳过。若要改变格线覆盖区域，另设 [`gridmask`](../axes/grid.md)。
#en `Nonzero(:name)` tests raw entries in the named matrix and keeps finite nonzero numbers. It skips stored zeros, `missing`, `NaN` and infinities. Configure [`gridmask`](../axes/grid.md) separately to change the grid coverage.
#
# 此处有 12 个对角格和 3 个对角块。`mask=Where(c -> c.rowgroup == c.colgroup)` 逐格选值，`blockmask=Where(b -> b.rowgroup == b.colgroup)` 只选块框。`Nonzero` 只能筛单元格。对照[三种选择](../axes/grid.md)与[重复组名](../axes/blocks.md)。
#en There are 12 diagonal cells and three diagonal blocks. `mask=Where(c -> c.rowgroup == c.colgroup)` selects cells. `blockmask=Where(b -> b.rowgroup == b.colgroup)` selects outlines. `Nonzero` applies only to cells. Compare [three selections](../axes/grid.md) and [repeated groups](../axes/blocks.md).
#
# 继续用[水质案例](../../cases/custom/masks.md)组合方向、强度和配对次数三个条件，或在[映射页](encoding.md)比较 `mask` 与 `scope`。
#en Combine sign, magnitude and sample size in the [water quality example](../../cases/custom/masks.md), or compare `mask` and `scope` in [Mappings](encoding.md).
#
# API 速查　[`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Where`](@ref) · [`Nonzero`](@ref)
#en API reference　[`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Where`](@ref) · [`Nonzero`](@ref)
