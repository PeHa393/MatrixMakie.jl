# # 选择单元格
#en # Selecting cells
#
# 12 个传感器两两相关，交换行列得到的相关系数相同。把上三角留给数值，下三角留给气泡，对角线标设备名。这样每对设备只需比较一次。
#en Correlations between 12 sensors are symmetric. Put numbers above the diagonal, bubbles below and sensor IDs on the diagonal. Each pair can be compared in one place.
#
# ## 按显示位置划分区域
#en ## Split the display into regions
#
# 模拟 240 次同步读数。三个机组各有四个传感器，每组共享一条信号，最后一个传感器极性相反。`cor` 对各列求相关。行列使用同一排列，确保对角线上仍是同一台设备。
#en Simulate 240 synchronized readings from three units with four sensors each. Each unit has a common signal and its fourth sensor has reversed polarity. `cor` correlates columns. Apply the same order to both axes so the diagonal still pairs each sensor with itself.

using CairoMakie, MatrixMakie, Random, Statistics, Printf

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
# API 速查　[`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Where`](@ref) · [`Nonzero`](@ref)
#en API reference　[`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Where`](@ref) · [`Nonzero`](@ref)
