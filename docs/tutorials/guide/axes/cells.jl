# # 单元格定位与反查
#en # Cell positions and coordinate lookup
#
# 给 S1 的 F10 加一个外框。先用原始索引找到它，再从图上读回偏差值。显示顺序改变、格子宽高不同时，都可以用同一套查询。
#en Outline F10 for sample S1. Locate it by its original indices, then read the deviation back from the plot. The same queries work after reordering and with unequal cell sizes.
#
# ## 区分原始索引与显示索引
#en ## Distinguish original and display indices
#
# 沿用[行列布局](layout.md)中的排序、权重和间隙。查询位置时先传行号、再传列号，返回的点则按 `(x, y)` 排列。
#en Use the order, weights and gaps from [Row and column layout](layout.md). Pass the row first and column second. The resulting point is in `(x, y)` order.

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
rows = (name=string.("S", 1:8), negative=r .< 0)
cols = (name=string.("F", 1:10), negative=s .< 0)
D = MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, colnames=:name,
    rowweights=[1.5, 1, 1, 1, 1, 1, 1, 1], colweights=[ones(9); 1.5])
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=:negative, colgroups=:negative, rowgap=0.25, colgap=0.25)

xy = cellcenter(L, 1, 10; index=:original)
@assert xy == cellcenter(L, 3, 3)
@assert Tuple(xy) == (2.75, 6.0)

# `index=:display` 是默认值。`A[1, 10]` 现在显示在第 3 行第 3 列。`cellcenter`、`cellrect` 和 `cellanchor` 既能在绘图前接收布局 `L`，也能在绘图后接收图层 `p`。
#en The default is `index=:display`. The entry `A[1, 10]` now appears in row 3, column 3. Pass a layout `L` to `cellcenter`, `cellrect` and `cellanchor` before plotting, or pass a live layer `p` afterward.
#
# ## 取边界和锚点，叠加 Makie 标注
#en ## Use bounds and anchors for Makie annotations

fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    axis=(aspect=DataAspect(),), gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
box = cellrect(p, 3, 3)
corner = cellanchor(p, 3, 3, :topright)
@assert Tuple(minimum(box)) == (2, 5.25)
@assert maximum(box) == corner
@assert corner == cellanchor(p, 3, 3, (1, 1))

poly!(ax, box; color=:transparent, strokecolor=:darkorange, strokewidth=4)
scatter!(ax, [xy]; color=:white, markersize=12)
scatter!(ax, [corner]; color=:darkorange, markersize=14)
fig
save("cells.png", fig); # hide

# ![橙色外框圈出 S1 的 F10，红色气泡上的白点是格心，橙点是右上角锚点](cells.png)
#en ![An orange outline marks F10 in S1. The white dot on the red bubble marks the center and the orange dot the top right corner.](../../../../generated/guide/axes/cells.png)
#
# `cellrect` 返回矩形，`minimum` 和 `maximum` 分别给出左下角与右上角。锚点可用 `(u, v)` 表示，从左下角起分别占宽和高的比例，两个数都在 0 到 1 之间。常用位置也有名称。
#en `cellrect` returns a rectangle. Use `minimum` and `maximum` for its lower left and upper right corners. An anchor `(u, v)` gives fractions of the width and height measured from the lower left, both between 0 and 1. There are also nine named anchors.
#
#md # | `(u, v)` | `u = 0` | `u = 0.5` | `u = 1` |
#md # |:---|:---|:---|:---|
#md # | `v = 1` | `:topleft` | `:top` | `:topright` |
#md # | `v = 0.5` | `:left` | `:center` | `:right` |
#md # | `v = 0` | `:bottomleft` | `:bottom` | `:bottomright` |
#
# 上面的原生标注使用查询当时的坐标。改变排序或权重后，要重新定位标注，或使用自动跟随布局的[图层](layers.md)。
#en The native annotations above use the positions at query time. After changing order or weights, reposition them or use a [matrix layer](layers.md) that follows the layout.
#
# ## 从数据坐标反查单元格
#en ## Look up a cell from data coordinates
#
# `cellat(p, xy)` 也可以写成 `cellat(p, x, y)`。它查找布局覆盖的格子，无论该图层是否在这里绘制了图元。返回的单元格上下文与 `Where` 和 `encode` 中函数接收的对象相同。
#en `cellat(p, xy)` also accepts `cellat(p, x, y)`. It looks up a cell in the layout even when the layer draws nothing there. The result is the same kind of cell context passed to functions in `Where` and `encode`.

c = cellat(p, xy)
@assert (c.row, c.col) == (3, 3)
@assert (c.i, c.j, c.value) == (1, 10, -0.92)
@assert (c.rowname, c.colname) == ("S1", "F10")
@assert c.rowgroup == c.rowdata.negative == true
@assert c.colgroup == c.coldata.negative == true

# | 字段 | 含义 |
# |:---|:---|
# | `row`、`col` 与 `i`、`j` | 显示行列号与原始行列号 |
# | `value`、`data` | 本层主值及本层所有命名矩阵在该格的值 |
# | `rowdata`、`coldata` | 按原始索引读取的行列字段 |
# | `rowname`、`colname` | 当前行列标签 |
# | `rowweight`、`colweight` | 当前行列权重 |
# | `rowgroup`、`colgroup` | 布局使用的组名，未分组时为 `nothing` |
# | `width`、`height` | 数据坐标中的格宽与格高 |
#en | Fields | Meaning |
#en |:---|:---|
#en | `row`, `col` and `i`, `j` | Display indices and original indices |
#en | `value`, `data` | Main value and the values of all named matrices in this binding |
#en | `rowdata`, `coldata` | Metadata fields read by original index |
#en | `rowname`, `colname` | Current row and column labels |
#en | `rowweight`, `colweight` | Current row and column weights |
#en | `rowgroup`, `colgroup` | Layout groups, or `nothing` if ungrouped |
#en | `width`, `height` | Cell dimensions in data units |
#
# ## 边界和间隙归谁
#en ## Edges and gaps
#
# 每个坐标方向都包含较小端点，通常不含较大端点。共用竖边归右格，共用横边归上格。最外侧的最大坐标也计入矩阵。块间隙和矩阵外返回 `nothing`，因此处理任意位置前先判断是否命中。
#en Each interval includes its lower coordinate and normally excludes its upper coordinate. A shared vertical edge belongs to the cell on the right and a shared horizontal edge to the cell above. The outermost maximum is included. Gaps and positions outside the matrix return `nothing`, so check the result before reading fields.

@assert cellat(p, 2, 6).col == 3
@assert cellat(p, 2.75, 6.75).row == 2
@assert cellat(p, 10.75, 8.75).col == 10
@assert isnothing(cellat(p, 5.625, 6))
@assert gapat(p, 5.625, 6).col.index == 1
@assert isnothing(gapat(p, -1, 0))
@assert isnothing(cellat(p, -1, 0))
@assert cellat(p, 2.75, 6).value == -0.92 && isnothing(gapat(p, 2.75, 6))
@assert isnothing(gapat(p, 5.625, 6).row)
crossing = gapat(p, 5.625, 4.125)
@assert crossing.row.index == crossing.col.index == 1
@assert isnothing(cellat(p, 5.625, 4.125))

# `cellat` 为空时，用 [间隙反查](gaps.md) 区分空白带与矩阵外的位置。交叉处可同时读到行、列两条带。
#en When `cellat` returns `nothing`, use [gap lookup](gaps.md) to distinguish gaps from points outside the matrix. A crossing returns both strips.
#
# | 数据坐标 | 单元格 | 间隙 |
# |---|---|---|
# | (2.75, 6) | S1 / F10 | — |
# | (5.625, 6) | — | 列 1 |
# | (5.625, 4.125) | — | 行 1、列 1 |
# | (−1, 0) | — | — |
#en | Data coordinates | Cell | Gap |
#en |---|---|---|
#en | (2.75, 6) | S1 / F10 | — |
#en | (5.625, 6) | — | Column 1 |
#en | (5.625, 4.125) | — | Row 1 and column 1 |
#en | (−1, 0) | — | — |

# ## 数据坐标与两种像素坐标
#en ## Data coordinates and two pixel origins
#
# 传入图层时，三个位置查询都支持 `space`。默认 `:data` 使用坐标轴的数据单位。`:pixel` 从绘图区左下角算起，`:figure` 从整张画布左下角算起。先让 Makie 完成布局，再查询像素位置。
#en All three geometry queries support `space` on a layer. The default `:data` uses axis units. `:pixel` starts at the lower left of the plotting area, and `:figure` at the lower left of the whole figure. Let Makie finish layout before reading pixel positions.

Makie.colorbuffer(fig);
local_xy = cellcenter(p, 3, 3; space=:pixel)
figure_xy = cellcenter(p, 3, 3; space=:figure)
@assert figure_xy ≈ local_xy .+ minimum(ax.scene.viewport[])

# 缩放或调整窗口后需要重新查询像素位置。`cellat` 只接收数据坐标。要按当前鼠标位置查询，直接使用 [`mousecell`](picking.md)。
#en Query pixel positions again after zooming or resizing. `cellat` expects data coordinates. To query the current pointer position, use [`mousecell`](picking.md).
#
# API 速查　[`cellcenter`](@ref) · [`cellrect`](@ref) · [`cellanchor`](@ref) · [`cellat`](@ref) · [`gapat`](@ref)
#en API reference　[`cellcenter`](@ref) · [`cellrect`](@ref) · [`cellanchor`](@ref) · [`cellat`](@ref) · [`gapat`](@ref)
