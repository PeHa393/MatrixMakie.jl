# # 坐标轴、刻度与网格
#en # Axes, ticks and grids
#
# Axis 的刻度标在格子中心，矩阵网格画在格子边界。下面先给气泡图加格线和块边框，再用同一张 8×10 矩阵比较完整网格和阶梯网格。
#en Axis ticks mark cell centers and matrix grid lines mark cell boundaries. Add cell and block borders to a bubble chart, then compare a full grid with a staircase grid on the same 8×10 matrix.
#
# ## 控制比例、范围和刻度
#en ## Control aspect, limits and ticks

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
D = MatrixData(A; rownames=string.("S", 1:8), colnames=string.("F", 1:10),
               colweights=[ones(9); 1.5])
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)
dots = Layer(Bubble(); colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))))
fig, ax, p = matrixplot(D, dots; layout=L, figure=(size=(720, 550),),
    axis=(aspect=DataAspect(), xaxisposition=:top))
@assert ax.xticks[][1] == L.x.centers
@assert L.x.centers[1:4] == [0.5, 1.5, 2.75, 4.0]

# `DataAspect()` 让横纵方向的一个数据单位显示为相同长度。F10 排在第三列，宽度是高度的 1.5 倍，其余格子是正方形。省略 `aspect` 时坐标轴可随可用空间伸展。
#en `DataAspect()` gives a data unit the same screen length in both directions. F10 is the third column. Its cells are 1.5 times as wide as they are tall, while the rest are square. Without `aspect` the axis can stretch to fill the available space.
#
# - `matrixplot(D)` 默认开启 `matrixticks`，把自动范围贴合矩阵。用 `matrixticks=false` 保留 Makie 的常规刻度设置。
# - `matrixplot!(ax, D)` 默认保留已有轴的刻度和边距。用 `matrixticks=true` 接管仍处于自动状态的刻度，必要时调用 `tightlimits!(ax)`。
# - 自己指定的 `xticks` 或 `yticks` 会保留。手动改写一侧刻度后，该侧不再跟随矩阵标签更新。
#en - `matrixplot(D)` enables `matrixticks` and fits the automatic limits to the matrix. Use `matrixticks=false` for regular Makie tick settings.
#en - `matrixplot!(ax, D)` keeps existing ticks and margins by default. Use `matrixticks=true` for ticks that are still automatic and call `tightlimits!(ax)` if needed.
#en - Explicit `xticks` or `yticks` take precedence. Once you set the ticks on one side manually, that side stops tracking matrix labels.
#
# ## 区分格线与块边框
#en ## Distinguish cell borders from block outlines
#
# 用浅灰线分隔单元格，用深色线框出四个分块。`matrixgrid!` 只修改传入的选项。可以从任意有效图层调用它，整组图层共用一套网格。
#en Use thin gray lines around cells and a darker outline around each of the four blocks. `matrixgrid!` changes only the supplied options. Call it from any live layer to update the one shared grid.

matrixgrid!(p; gridvisible=true, gridcolor=:gray80, gridwidth=1)
matrixgrid!(p; blockvisible=true, blockcolor=:midnightblue, blockwidth=2)
hidespines!(ax)
fig
save("grid.png", fig); # hide

# ![刻度对准气泡中心，浅灰线分隔单元格，深蓝边框围住四个分块](grid.png)
#en ![Ticks align with bubbles. Light gray lines separate cells and dark outlines enclose four blocks.](../../../../generated/guide/axes/grid.png)
#
# 格线和块边框默认关闭，也可在建图时设置。任一开启时，包会暂时关闭经过刻度中心的 Axis 原生网格。两者都关闭后，原先开启的原生网格会恢复。`hidespines!` 则单独隐藏 Axis 外框。
#en Matrix grid lines and block outlines are off by default. You can enable them at creation time too. While either is on, MatrixMakie temporarily disables the native Axis grids through tick centers. Turning both off restores previously enabled grids. `hidespines!` hides the Axis frame separately.
#
# 从当前布局取左上块，用两轴的数值边界放大。更新布局后重新调用 `matrixblocks(p)`，旧视图仍对应查询时的布局。用 `autolimits!` 恢复自动范围。
#en Get the upper left block and zoom to its data bounds. Query `matrixblocks(p)` again after a layout change. The old view keeps the previous layout. Restore automatic limits with `autolimits!`.

corner = matrixblocks(p)[1, 1]
@assert corner.rows == 1:4 && corner.cols == 1:5 && L.x.perm[3] == 10
xlims!(ax, corner.colblock.lo, corner.colblock.hi)
ylims!(ax, corner.rowblock.lo, corner.rowblock.hi)
fig
save("zoom.png", fig); # hide

# ![放大后只显示均值为负的四行和五列，F10 仍比其他列宽](zoom.png)
#en ![Zooming shows the four rows and five columns with negative means. F10 remains wider.](../../../../generated/guide/axes/zoom.png)

autolimits!(ax)
nothing # hide

# ## 分别选择图元和网格
#en ## Select glyphs and grid lines separately
#
# 两幅图都只在显示行号小于显示列号时画气泡。左图保留完整网格，右图只沿上三角和对角线画格线。8 行 10 列的矩阵有 8 个对角格，最后两列全部位于上三角。
#en Both panels draw bubbles only when the displayed row is less than the displayed column. The left grid covers all cells. The right grid covers the upper triangle and diagonal. With 8 rows and 10 columns, there are 8 diagonal cells and the last two columns lie entirely above the diagonal.

comparison = Figure(size=(940, 410))
for (k, region) in enumerate((nothing, Upper | Diag))
    title = k == 1 ? "Full grid" : "Upper + diagonal"
    a = Axis(comparison[1, k]; title, aspect=DataAspect(), xaxisposition=:top)
    q = matrixplot!(a, D, dots; layout=L, mask=Upper, matrixticks=true,
                    gridvisible=true, gridmask=region, gridwidth=1, gridcolor=:gray70)
    tightlimits!(a)
    hidespines!(a)
    @assert cellat(q, cellcenter(q, 8, 1)).value == A[4, 5] # hide
end
comparison
save("regions.png", comparison); # hide

# ![两幅图的上三角气泡位置相同，左图网格完整，右图网格沿对角线呈阶梯状](regions.png)
#en ![Identical upper-triangle bubbles on a full grid and a staircase grid.](../../../../generated/guide/axes/regions.png)
#
# `mask` 属于单个图层，可以用 `Where`、`Nonzero` 等按数据筛选。`gridmask` 只控制共享格线，接受 `nothing`、`Upper`、`Lower`、`Diag` 及其逻辑组合。这些区域按显示行列判断。用 `blockmask` 单独选择块边框。
#en `mask` belongs to a single layer and accepts data filters such as `Where` and `Nonzero`. `gridmask` controls only shared cell borders. It accepts `nothing`, `Upper`, `Lower`, `Diag` and logical combinations of these regions in display order. Use `blockmask` to select block outlines independently.
#
# 用 `matrixgrid!(p; gridmask=nothing)` 恢复完整格线。即使某个格子既没有图元也没有格线，仍可按[数据坐标反查](cells.md)。
#en Use `matrixgrid!(p; gridmask=nothing)` to restore all cell borders. Even a cell with neither a glyph nor a border supports [coordinate lookup](cells.md).
#
# ## 同一个 Diag 选中了什么
#en ## What does Diag select
#
# 改用固定直径的点，让零值也可见。每幅图只改一项。格线和块框都打开，计数按显示位置算，共边只画一次。
#en Use fixed-size dots so zeros remain visible. Change one option per panel and enable both kinds of borders. Count display positions even when adjacent outlines share an edge.

targets = Figure(size=(1110, 360), fontsize=14)
for (k, key) in enumerate((:mask, :gridmask, :blockmask))
    panel = Axis(targets[1, k]; title="$key = Diag", aspect=DataAspect())
    q = matrixplot!(panel, D; layout=L, matrixticks=true, glyph=Bubble(),
        encode=(size=0.55, color=:steelblue), gridvisible=true, gridcolor=:gray65,
        blockvisible=true, blockcolor=:midnightblue, blockwidth=3, key => Diag)
    tightlimits!(panel)
    hidespines!(panel)
    cells = [(i,j) for i in 1:8 for j in 1:10]
    blocks = [(b.row,b.col) for b in matrixblocks(q)]
    diagonal(pair) = first(pair) == last(pair)
    selected = (k == 1 ? filter(diagonal, cells) : cells,
                k == 2 ? filter(diagonal, cells) : cells,
                k == 3 ? filter(diagonal, blocks) : blocks)
    @assert length.(selected) == ((8,80,4), (80,8,4), (80,80,2))[k]
    @assert length(q.index_map[]) == length(first(selected)) # hide
end
save("mask-targets.png", targets); # hide

# ![左图剩八个点，中图只画八个对角格的边，右图只描两个对角块](mask-targets.png)
#en ![Eight dots on the left, borders on eight diagonal cells in the middle and two diagonal block outlines on the right.](../../../../generated/guide/axes/mask-targets.png)
#
# | 参数 | 选择范围和输入 | 点 / 有格线的格 / 框 |
# |---|---|---|
# | `mask` | 本层单元格，可按结构、值或稀疏项 | 8 / 80 / 4 |
# | `gridmask` | 共享格线，只按结构及逻辑组合 | 80 / 8 / 4 |
# | `blockmask` | 共享块框，可按块坐标列表、结构或块谓词 | 80 / 80 / 2 |
#en | Option | Scope and inputs | Dots / bordered cells / outlines |
#en |---|---|---|
#en | `mask` | Layer cells by structure, value or sparse entry | 8 / 80 / 4 |
#en | `gridmask` | Shared cell borders by structure and logical combinations | 80 / 8 / 4 |
#en | `blockmask` | Shared outlines by block list, structure or block predicate | 80 / 80 / 2 |
#
# 试用 `matrixgrid!(p; blockmask=Diag)` 只框两个对角块。继续看[按块取数与选框](blocks.md)或[单元格定位](cells.md)。
#en Try `matrixgrid!(p; blockmask=Diag)` to outline just two blocks. Continue with [block queries and outlines](blocks.md) or [cell positions](cells.md).
#
# API 速查　[`matrixgrid!`](@ref) · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`matrixblocks`](@ref) · [`Where`](@ref)
#en API reference　[`matrixgrid!`](@ref) · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`matrixblocks`](@ref) · [`Where`](@ref)
