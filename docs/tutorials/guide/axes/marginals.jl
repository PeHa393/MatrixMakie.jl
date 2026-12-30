# # 边缘坐标轴与外部图表
#en # Marginal axes and external plots
#
# 上方的折线连接每列的均值，右侧的每条密度曲线对应一个样本。沿一列向上看，可以比较 8 个样本的平均偏差。沿一行向右看，可以观察该样本的 10 个指标偏向哪一侧。
#en The line above the matrix joins column means. Each density curve on the right belongs to one sample. Look up a column for the mean deviation across 8 samples, or follow a row to the right to see how its 10 features are distributed.
#
# ## 为主图和边图留位置
#en ## Reserve space for the matrix and its margins
#
# 先按行、列均值升序排列，把负均值和非负均值分开。主图放在 `fig[2, 1]`。`marginalaxis` 返回原生 Makie Axis。`:col` 让上方的轴共享横向范围和绘图区宽度，`:row` 让右侧的轴共享纵向范围和绘图区高度。
#en Sort rows and columns by their means and separate negative from nonnegative means. Put the matrix at `fig[2, 1]`. `marginalaxis` returns a native Makie Axis. A `:col` axis shares the horizontal limits and viewport width. A `:row` axis shares the vertical limits and viewport height.

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
cols = (name=string.("F", 1:10), negative=s .< 0)
D = MatrixData(A; rownames=string.("S", 1:8), coldata=cols, colnames=:name,
               rowweights=fill(1.5, 8), colweights=fill(1.5, 10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=:negative, rowgap=0.4, colgap=0.4)

fig = Figure(size=(920, 690), figure_padding=20)
ax = Axis(fig[2, 1]; xautolimitmargin=(0, 0), yautolimitmargin=(0, 0))
p = matrixplot!(ax, D; layout=L, matrixticks=true, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1)
top = marginalaxis(fig[1, 1], p, :col; ylabel="Mean")
side = marginalaxis(fig[2, 2], p, :row; xlabel="Value", xticks=[-1, 0, 1])
rowsize!(fig.layout, 1, 125)
colsize!(fig.layout, 2, 210)
nothing # hide

# ## 按显示顺序读取位置与数据
#en ## Read positions and data in display order
#
# `axisvars` 返回响应式变量。加 `[]` 读取当前值，传给绘图函数时保留变量本身。`axisstat(mean, x, :value)` 对每个完整列求均值，再按显示顺序排列。`axisstat(collect, y, :value)` 按显示行依次取出整行数据，每行内部仍按原始列号排列。
#en `axisvars` returns reactive variables. Use `[]` to inspect a current value and pass the variables themselves to plotting functions. `axisstat(mean, x, :value)` averages each complete column and returns the results in display order. `axisstat(collect, y, :value)` collects complete rows in display order, keeping the original column order within each row.

x = axisvars(p, :col)
y = axisvars(p, :row)
averages = axisstat(mean, x, :value)
samples = axisstat(collect, y, :value)
groups = axismeta(x, :negative)
colors = axismeta(neg -> neg ? :firebrick : :steelblue, x, :negative)

@assert averages[] ≈ s[x.perm[]]
@assert samples[][3] == A[1, :]
@assert groups[] == [trues(5); falses(5)]

# | 变量 | 用途 |
# |:---|:---|
# | `centers`、`widths` | 每列的中心和宽度，或每行的中心和高度 |
# | `lo`、`hi` | 每段的低、高边界，可用来定位曲线基线或设置缩放范围 |
# | `perm`、`blocks`、`limits` | 原始索引的显示顺序、块的显示索引范围、整个轴的范围 |
#en | Variables | Use |
#en |:---|:---|
#en | `centers`, `widths` | Column centers and widths or row centers and heights |
#en | `lo`, `hi` | Lower and upper bounds for positioning baselines or zooming |
#en | `perm`, `blocks`, `limits` | Original indices in display order, displayed block ranges and full axis extent |
#
# `axismeta` 读取共享列字段 `:negative`。加上函数就能把初始分组转成折线上的点色。`axisstat` 使用 `p` 绑定的数据。要统计另一份独立数据，需从对应图层创建 `axisvars`。掩膜和缩放都不会删减统计样本。
#en `axismeta` reads the shared column field `:negative`. Its function form maps the initial groups to marker colors. `axisstat` works on the binding of `p`. For a separate binding, create `axisvars` from that layer. Masks and zoom limits leave the samples intact.
#
# ## 对齐折线和逐行密度曲线
#en ## Align the line and row densities
#
# 折线上的点对准 `x.centers`。右侧用 `density!` 逐行估计核密度。`offset` 将每条曲线的基线放在该行下边界稍上方。`map` 让每条曲线都能跟随数据和位置更新。
#en Align the markers with `x.centers`. On the right, estimate each row’s kernel density with `density!`. Use `offset` to place its baseline just above the row’s lower edge. The two `map` calls keep its values and position reactive.

# 每轴两个块，只有一道间隙。把同一中心节点传给主轴和边轴，蓝绿色点线会一起移动。上方灰色虚线是均值零线。
#en Each axis has two blocks and one gap. Pass the same center node to the main and marginal axes so the teal dotted lines move together. The gray dashed line above marks zero mean.

rg, cg = gapvars(p, :row), gapvars(p, :col)
deco = (color="#006965", linewidth=2, linestyle=:dot, xautolimits=false, yautolimits=false)
for panel in (ax, side)
    hlines!(panel, rg.centers; deco...)
end
for panel in (ax, top)
    vlines!(panel, cg.centers; deco...)
end
@assert only(rg.centers[]) ≈ 6.2 && only(cg.centers[]) ≈ 7.7
hlines!(top, [0]; color=:gray65, linestyle=:dash)
scatterlines!(top, x.centers, averages; color=:slategray, linewidth=2.5,
              markercolor=colors, markersize=13)
ylims!(top, -0.5, 0.5)

for k in eachindex(y.centers[])
    values_k = map(rows -> rows[k], samples)
    baseline = map(lo -> lo[k] + 0.1, y.lo)
    density!(side, values_k; offset=baseline, bandwidth=0.18, boundary=(-2, 2),
             color=:x, colormap=:RdBu, colorrange=(-1, 1),
             strokecolor=:slategray, strokewidth=1.5)
end
xlims!(side, -1, 1)
hidexdecorations!(top)
hideydecorations!(side)
hidespines!.((ax, top, side))
fig
save("marginals.png", fig); # hide
@assert minimum(top.scene.viewport[])[1] == minimum(ax.scene.viewport[])[1] # hide
@assert maximum(side.scene.viewport[])[2] == maximum(ax.scene.viewport[])[2] # hide

# ![上方十个点与列中心对齐，右侧八条红蓝密度曲线分别展示每行的取值分布](marginals.png)
#en ![Ten markers align with column centers. Eight red and blue density curves show the row distributions.](../../../../generated/guide/axes/marginals.png)
#
# 右图横轴是偏差值，峰越高表示附近的观测越集中。各行统一使用 `0.18` 的带宽，在两端留出计算余量，再用 `xlims!` 只显示 `[-1, 1]`。每行仅有 10 个值，曲线用于比较大致分布。这里为每条曲线留了 1.5 个单位的行高，换数据或减小带宽后要留意相邻曲线是否重叠。
#en The horizontal axis on the right shows deviations. A higher peak means more observations nearby. Use a common bandwidth of `0.18`, allow padding at both ends for estimation, then show only `[-1, 1]` with `xlims!`. With just 10 values per row, compare broad shapes. Each row has 1.5 units of height here. Check for overlapping curves after changing data or reducing the bandwidth.
#
# ## 同时移动主图和边图的分隔线
#en ## Move separators across all three axes
#
# 保持置换和分组，把两道间距从 0.4 加到 0.8。行间隙中心移到 6.4，列间隙中心移到 7.9。取样不变，均值也不变。
#en Keep the order and grouping and increase both gaps from 0.4 to 0.8. The row gap moves to 6.4 and the column gap to 7.9. The samples and means stay the same.

wider = MatrixLayout(D; rowperm=L.y.perm, colperm=L.x.perm,
    rowgroups=r .< 0, colgroups=:negative, rowgap=0.8, colgap=0.8)
updatedata!(p => D; layout=wider)
@assert only(rg.centers[]) ≈ 6.4 && only(cg.centers[]) ≈ 7.9
@assert length(y.centers[]) == 8 && length(x.centers[]) == 10
@assert averages[] ≈ s[x.perm[]]
save("marginals-gaps.png", fig); # hide
for (panel, dim) in ((top, 1), (side, 2)) # hide
    for edge in (minimum, maximum) # hide
        @assert edge(panel.scene.viewport[])[dim] == edge(ax.scene.viewport[])[dim] # hide
    end # hide
    pt = Point2d(only(cg.centers[]), only(rg.centers[])) # hide
    @assert Makie.project(panel.scene, pt)[dim] ≈ Makie.project(ax.scene, pt)[dim] # hide
end # hide

# ![两条间隙加宽后，点线仍穿过间隙中心并延伸到上方和右侧边图](marginals-gaps.png)
#en ![Dotted lines still run through the wider gaps into the upper and right margins.](../../../../generated/guide/axes/marginals-gaps.png)
#
# ## 更新数据与联动缩放
#en ## Update data and zoom linked axes
#
# 将 S1 的 F10 从 `-0.92` 改成 `0.92`。F10 的均值从 `-0.19` 升到 `0.04`，折线第三个点越过零线，S1 的密度曲线也随之改变。排序与分组只在建图时计算一次，所以该点仍在原位置，点色仍表示初始分组。
#en Change F10 in S1 from `-0.92` to `0.92`. The F10 mean rises from `-0.19` to `0.04`. The third point crosses zero and the density for S1 changes too. The order and groups were computed once, so the point stays in its original column and retains its initial group color.

@assert averages[][3] ≈ -0.19
A[1, 10] = 0.92
notifydata!(p, :value)
@assert averages[][3] ≈ 0.04
@assert samples[][3][10] == 0.92

corner = matrixblocks(p)[1, 1]
xlims!(ax, corner.colblock.lo, corner.colblock.hi)
ylims!(ax, corner.rowblock.lo, corner.rowblock.hi)
@assert only(cg.centers[]) > corner.colblock.hi && only(rg.centers[]) < corner.rowblock.lo
fig
save("marginals_zoom.png", fig); # hide
@assert maximum(top.finallimits[])[1] == maximum(ax.finallimits[])[1] == x.hi[][5] # hide
@assert minimum(side.finallimits[])[2] ≈ minimum(ax.finallimits[])[2] && minimum(ax.finallimits[])[2] ≈ y.lo[][4] # hide

# ![左上块放大后，第三列 F10 的均值刚超过零线，第三行 S1 的密度曲线与气泡对齐](marginals_zoom.png)
#en ![After zooming into the top left block, the F10 mean is just above zero and the S1 density aligns with the third row.](../../../../generated/guide/axes/marginals_zoom.png)
#
# 放大左上块后，上方只显示 5 个点，右侧只显示 4 条曲线。每个均值仍用全列 8 个数，每条曲线仍用全行 10 个数。若行数改变，需要相应增减循环创建的密度图。
#en Zooming into the top left block leaves 5 markers and 4 curves in view. Each mean still uses 8 entries and each density still uses 10. If the row count changes, adjust the number of density plots created by the loop.
#
# 建立边轴时，共享方向使用线性坐标，初始范围和反向设置由主轴决定。把 `aspect` 等比例设置放在主轴上。链接建立后，从任一侧调整共享方向的范围都会联动。删除整组矩阵会解除链接，外部 Makie 图仍保留最后的值。
#en At creation, the shared direction uses a linear scale and follows the main axis limits and reversal. Set `aspect` on the main axis. Once linked, changes to the shared limits propagate in either direction. Removing the matrix releases the links and external Makie plots retain their last values.
#
# `axisvars` 按行或列给出位置。用 [`gapvars`](gaps.md) 对齐边图的分隔线。链接示例的七个行块对应六个间隙中心，包括零宽边界。
#en `axisvars` supplies cell positions. Use [`gapvars`](gaps.md) to align separators in a marginal plot. In that example seven row blocks give six gap centers, including zero-width boundaries.
#
# API 速查　[`axisvars`](@ref) · [`gapvars`](@ref) · [`axismeta`](@ref) · [`axisstat`](@ref) · [`marginalaxis`](@ref)
#en API reference　[`axisvars`](@ref) · [`gapvars`](@ref) · [`axismeta`](@ref) · [`axisstat`](@ref) · [`marginalaxis`](@ref)
