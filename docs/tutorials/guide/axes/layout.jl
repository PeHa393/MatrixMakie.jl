# # 行列布局
#en # Row and column layout
#
# 对 8 个样本和 10 个指标分别按均值排序，把负均值与非负均值分开。再加高 S1、加宽 F10，观察权重和标签怎样跟着排序移动。整个过程保留矩阵和元数据的原始顺序。
#en Sort 8 samples and 10 features by their respective means. Separate negative from nonnegative means, make S1 taller and F10 wider, and follow their labels and weights through the sort. The matrix and metadata stay in their original order.
#
# ## 行从上到下，列从左到右
#en ## Rows run down and columns run across

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
plain = MatrixLayout(MatrixData(A))
@assert Tuple(cellcenter(plain, 1, 1)) == (0.5, 7.5)
@assert Tuple(cellcenter(plain, 8, 10)) == (9.5, 0.5)

# 默认每格宽高各为 1，左下角是坐标原点。列对应 `x`，行对应 `y`。原生 Axis 的 `y` 仍向上增大，所以越靠上的行，中心的 `y` 越大。无需手动反转纵轴。
#en By default, each cell is one unit wide and high with the origin at the lower left of the matrix. Columns use `x` and rows use `y`. A native Axis still increases upward in `y`, so the top row has the largest center coordinate. No axis reversal is needed.
#
# ## 分别排列行和列
#en ## Reorder rows and columns independently
#
# `rowperm[k]` 是显示在第 `k` 行的原始行号，`colperm` 同理。两者都必须恰好包含对应轴的所有索引各一次。`sortperm` 直接给出这样的置换。
#en `rowperm[k]` gives the original index for displayed row `k`, and `colperm` works the same way. Each permutation must include every index on that axis exactly once. `sortperm` returns precisely that order.

r = mean.(eachrow(A))
s = mean.(eachcol(A))
rows = (name=string.("S", 1:8), negative=r .< 0)
cols = (name=string.("F", 1:10), negative=s .< 0)
D = MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, colnames=:name,
    rowweights=[1.5, 1, 1, 1, 1, 1, 1, 1], colweights=[ones(9); 1.5])
ri, ci = sortperm(r), sortperm(s)
ordered = MatrixLayout(D; rowperm=ri, colperm=ci)
@assert ri == [5, 6, 1, 8, 3, 7, 2, 4]
@assert ci == [5, 7, 10, 1, 3, 6, 4, 2, 9, 8]
@assert ordered.y.widths[3] == ordered.x.widths[3] == 1.5

# 权重按原始顺序写在 `MatrixData` 中。行权重决定高度，列权重决定宽度，单位都是数据坐标。S1 移到第三行，F10 移到第三列，加大的格子就在两者交点。
#en Weights belong to `MatrixData` in original order. Row weights set heights and column weights set widths in data units. S1 moves to row 3 and F10 to column 3. Their intersection is both taller and wider.
#
# ## 先排序，再按连续分组切块
#en ## Split consecutive groups after reordering
#
# `rowgroups` 和 `colgroups` 可以引用字段，也可以直接给原始顺序的向量。分组只合并显示顺序中相邻且组名相同的项。原始行中负均值和非负均值交错，分为五段。按均值排序后只剩两段。
#en `rowgroups` and `colgroups` accept field names or vectors in original order. Only adjacent equal labels in display order form a block. The original rows alternate between negative and nonnegative means in five runs. Sorting by mean leaves two runs.

original = MatrixLayout(D; rowgroups=:negative, rowgap=[0.1, 0.2, 0.1, 0.2])
L = MatrixLayout(D; rowperm=ri, colperm=ci,
    rowgroups=:negative, colgroups=:negative, rowgap=0.25, colgap=0.25)
@assert original.y.blocks == [1:1, 2:4, 5:6, 7:7, 8:8]
@assert L.y.blocks == [1:4, 5:8]
@assert L.x.blocks == [1:5, 6:10]

# 间隙只加在块之间。标量表示每处相同，向量按显示顺序给出每处间隙，长度为块数减一。间隙必须有限且非负。总宽是 `9 + 1.5 + 0.25 = 10.75`，总高是 `7 + 1.5 + 0.25 = 8.75`。
#en Gaps occur only between blocks. A scalar sets every gap to the same size. A vector lists one gap per boundary in display order, so its length is the block count minus one. Gaps must be finite and nonnegative. Here the total width is `10.75` and the total height is `8.75`.
#
# ## 绘制并查询当前布局
#en ## Plot and inspect the current layout

fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    axis=(aspect=DataAspect(),), gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
fig
save("layout.png", fig); # hide

# ![八行十列分成四块，第三行更高，第三列更宽，交点是 S1 的 F10](layout.png)
#en ![Four blocks of bubbles. The taller third row and wider third column intersect at S1 and F10.](../../../../generated/guide/axes/layout.png)
#
# 气泡直径按格子的显示短边换算，S1 和 F10 的交点两边都更长。比较不同大小的格子时，颜色仍按同一个 `[-1, 1]` 范围解释。
#en Bubble diameter is relative to the shorter displayed side of its cell. Both sides are longer where S1 meets F10. When comparing differently sized cells, use the common `[-1, 1]` color scale.
#
# `matrixlayout(p)` 返回图层当前使用的布局。`x` 和 `y` 的数组都按显示顺序排列，`lo` 和 `hi` 始终表示数值较小和较大的边界。左上角是 `A[5, 5]`。
#en `matrixlayout(p)` returns the layer’s current layout. Both `x` and `y` store arrays in display order. The fields `lo` and `hi` always mean the lower and higher numerical bounds. The top left is `A[5, 5]`.

layout = matrixlayout(p)
@assert layout.x.limits == (0, 10.75)
@assert layout.y.limits == (0, 8.75)
@assert (layout.y.perm[1], layout.x.perm[1]) == (5, 5)
@assert cellcenter(p, 3, 3) == cellcenter(p, 1, 10; index=:original)

# 更新权重、分组或排序后，重新调用 `matrixlayout(p)` 取最新结果。需要让外部图表自动跟随时，使用[边缘坐标轴与外部图表](marginals.md)中的 `axisvars`。
#en Query `matrixlayout(p)` again after a change to weights, groups or order. To keep another plot synchronized automatically, use `axisvars` as shown in [Marginal axes and external plots](marginals.md).
#
# API 速查　[`MatrixLayout`](@ref) · [`matrixlayout`](@ref) · [`cellcenter`](@ref)
#en API reference　[`MatrixLayout`](@ref) · [`matrixlayout`](@ref) · [`cellcenter`](@ref)
