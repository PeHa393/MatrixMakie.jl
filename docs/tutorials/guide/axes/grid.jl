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
# 想放大左上块，可以从 `blocks` 取出显示行列范围，再用 `lo` 和 `hi` 定位边界。纵轴向上增大，所以下边界来自该块最后一行。`xlims!`、`ylims!` 都接受数据坐标。用 `autolimits!` 恢复自动范围。
#en Zoom into the top left block using the display ranges in `blocks` and the edges in `lo` and `hi`. Since y increases upward, the lower edge comes from the last row in the block. Both `xlims!` and `ylims!` take data coordinates. Restore automatic limits with `autolimits!`.

rows, cols = first(L.y.blocks), first(L.x.blocks)
xlims!(ax, L.x.lo[first(cols)], L.x.hi[last(cols)])
ylims!(ax, L.y.lo[last(rows)], L.y.hi[first(rows)])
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
# `mask` 属于单个图层，可以用 `Where`、`Nonzero` 等按数据筛选。`gridmask` 只控制共享格线，接受 `nothing`、`Upper`、`Lower`、`Diag` 及其逻辑组合。这些区域按显示行列判断。块边框始终按布局中的完整块绘制。
#en `mask` belongs to a single layer and accepts data filters such as `Where` and `Nonzero`. `gridmask` controls only shared cell borders. It accepts `nothing`, `Upper`, `Lower`, `Diag` and logical combinations of these regions in display order. Block outlines always follow the full layout blocks.
#
# 用 `matrixgrid!(p; gridmask=nothing)` 恢复完整格线。即使某个格子既没有图元也没有格线，仍可按[数据坐标反查](cells.md)。
#en Use `matrixgrid!(p; gridmask=nothing)` to restore all cell borders. Even a cell with neither a glyph nor a border supports [coordinate lookup](cells.md).
#
# API 速查　[`matrixgrid!`](@ref) · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref)
#en API reference　[`matrixgrid!`](@ref) · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref)
