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

# ## 让行高和列宽随标签移动
#en ## Move heights and widths with their labels
#
# 权重按原始顺序写在 `MatrixData` 中。行权重决定高度，列权重决定宽度，单位都是数据坐标。S1 移到第三行，F10 移到第三列，加大的格子就在两者交点。
#en Weights belong to `MatrixData` in original order. Row weights set heights and column weights set widths in data units. S1 moves to row 3 and F10 to column 3. Their intersection is both taller and wider.
#
# ## 先排序，再按连续分组切块
#en ## Split consecutive groups after reordering
#
# `rowgroups` 和 `colgroups` 可以引用字段，也可以直接给原始顺序的向量。分组只合并显示顺序中相邻且组名相同的项。原始行中负均值和非负均值交错，分为五段。按均值排序后只剩两段。
#en `rowgroups` and `colgroups` accept field names or vectors in original order. Only adjacent equal labels in display order form a block. The original rows alternate between negative and nonnegative means in five runs. Sorting by mean leaves two runs.

unit = MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, colnames=:name)
dots = Layer(Bubble(); colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))))
panels = Figure(size=(1110, 365), fontsize=14)
for (k, title) in enumerate(("A   Input", "B   Sorted", "C   Grouped + 0.25"))
    axis = Axis(panels[1, k]; title, aspect=DataAspect())
    perm = k == 1 ? (1:8, 1:10) : (ri, ci)
    groups = k == 3 ? (rowgroups=:negative, colgroups=:negative, rowgap=0.25, colgap=0.25) : (;)
    layout = MatrixLayout(unit; rowperm=collect(perm[1]), colperm=collect(perm[2]), groups...)
    matrixplot!(axis, unit, dots; layout, matrixticks=true, gridvisible=true)
    for (i, j) in enumerate(layout.y.perm)
        color = rows.negative[j] ? "#AD3933" : "#27608E"
        lines!(axis, [-0.25, -0.25], [layout.y.lo[i], layout.y.hi[i]];
               color, linewidth=7, xautolimits=false, yautolimits=false)
    end
    limits!(axis, -0.5, 10.25, 0, 8.25)
    hidespines!(axis)
end
save("layout-order.png", panels); # hide

# ![原序行侧色带分五段，排序后只剩两段，右图按行列均值的符号分块再留缝](layout-order.png)
#en ![The row strip has five runs in input order and two after sorting. The last panel groups both axes by sign and adds gaps.](../../../../generated/guide/axes/layout-order.png)
#
# 左侧短线以红色表示负均值，蓝色表示非负均值。下方两张图沿用 C 的顺序和分组。用 [`matrixblocks(L)[1, 2]`](blocks.md) 可以取到右上块。
#en Red side marks indicate negative means and blue marks nonnegative ones. Both plots below keep the order and groups from C. Retrieve the upper right block with [`matrixblocks(L)[1, 2]`](blocks.md).
#
# ## 固定间隙与当前布局
#en ## Fixed gaps and the current layout

original = MatrixLayout(D; rowgroups=:negative, rowgap=[0.1, 0.2, 0.1, 0.2])
L = MatrixLayout(D; rowperm=ri, colperm=ci,
    rowgroups=:negative, colgroups=:negative, rowgap=0.25, colgap=0.25)
@assert original.y.blocks == [1:1, 2:4, 5:6, 7:7, 8:8]
@assert L.y.blocks == [1:4, 5:8]
@assert L.x.blocks == [1:5, 6:10]

# 按分类决定距离或查询空白带时，见[块间距与间隙区域](gaps.md)。
#en For conditional distances and strip lookup see [Block spacing and gap regions](gaps.md).
#
# 间隙只加在块之间。标量表示每处相同，向量按显示顺序给出每处间隙，长度为块数减一。间隙必须有限且非负。总宽是 `9 + 1.5 + 0.25 = 10.75`，总高是 `7 + 1.5 + 0.25 = 8.75`。
#en Gaps occur only between blocks. A scalar sets every gap to the same size. A vector lists one gap per boundary in display order, so its length is the block count minus one. Gaps must be finite and nonnegative. Here the total width is `10.75` and the total height is `8.75`.

uniform = MatrixLayout(unit; rowperm=ri, colperm=ci, rowgroups=:negative,
    colgroups=:negative, rowgap=0.25, colgap=0.25)
options = (axis=(aspect=DataAspect(),), gridvisible=true, gridcolor=:gray85,
           gridwidth=1, figure=(size=(680, 550),))
equal_fig, _, _ = matrixplot(unit, dots; layout=uniform, options...)
save("layout-equal.png", equal_fig); # hide
fig, ax, p = matrixplot(D, dots; layout=L, options...)
fig
save("layout.png", fig); # hide

# ```@raw html
# <div class="start-plots">
#   <div><img src="./layout-equal.png" alt="原有置换与分组下，每个格子大小相同">单位权重</div>
#   <div><img src="./layout.png" alt="第三行更高，第三列更宽，交点是 S1 的 F10">S1 和 F10 加权</div>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots">
#en   <div><img src="../../../../generated/guide/axes/layout-equal.png" alt="Equal cells in the same order and groups">Unit weights</div>
#en   <div><img src="../../../../generated/guide/axes/layout.png" alt="A taller third row and wider third column meet at S1 and F10">Extra weight on S1 and F10</div>
#en </div>
#en ```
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
# 保持原始顺序，五段之间始终有四条边界。虚线标出边界中心，零间距也能看见。三图的额外高度依次为 0、0.8 和 0.6。
#en In input order the five runs always have four boundaries. Dashed lines mark their centers even at zero width. The added heights are 0, 0.8 and 0.6.

@assert A[5, 5] == -0.38 && A[1, 10] == -0.92 && iszero(A[1, 6])
@assert Tuple(cellcenter(p, 3, 3)) == (2.75, 6)
spacing = Figure(size=(1110, 370), fontsize=14)
for (k, gap) in enumerate((0, 0.2, [0.1, 0.2, 0.1, 0.2]))
    m = MatrixLayout(unit; rowgroups=:negative, rowgap=gap)
    axis = Axis(spacing[1, k]; title="rowgap = $gap", aspect=DataAspect())
    matrixplot!(axis, unit, dots; layout=m, matrixticks=true, gridvisible=true)
    edges = [g.center for g in rowgaps(m)]
    @assert length(edges) == 4 && m.y.limits[2] ≈ 8 + (0, 0.8, 0.6)[k]
    hlines!(axis, edges; color=:gray30, linestyle=:dash, xautolimits=false, yautolimits=false)
    limits!(axis, 0, 10, 0, 8.8)
end
save("layout-spacing.png", spacing); # hide

# ![四条虚线依次标出零间距、统一 0.2 和交替 0.1 与 0.2 的边界](layout-spacing.png)
#en ![Four dashed boundaries with zero, uniform 0.2 and alternating 0.1 and 0.2 spacing.](../../../../generated/guide/axes/layout-spacing.png)
#
# API 速查　[`MatrixLayout`](@ref) · [`matrixlayout`](@ref) · [`cellcenter`](@ref) · [`matrixblocks`](@ref) · [`rowgaps`](@ref)
#en API reference　[`MatrixLayout`](@ref) · [`matrixlayout`](@ref) · [`cellcenter`](@ref) · [`matrixblocks`](@ref) · [`rowgaps`](@ref)
