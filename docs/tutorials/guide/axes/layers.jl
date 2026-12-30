# # 建图与叠层
#en # Creating plots and adding layers
#
# 在气泡上标出两类极端偏差。白星表示偏差至少为 `0.90`，菱形表示另一张表中标记的复核项。两种标记的位置都跟着同一份行列排序变化。
#en Mark two kinds of extreme deviations on the bubbles. White stars flag values of at least `0.90`. Diamonds mark entries from a separate review table. Both sets of markers follow the same row and column order.
#
# ## 新建图和坐标轴
#en ## Create a figure and axis
#
# `matrixplot` 一次创建画布 `fig`、原生 Makie 坐标轴 `ax` 和一个 [`MatrixPlot` 图层](../contexts/objects.md) `dots`。`figure` 和 `axis` 分别设置画布和坐标轴。这里按均值升序排好行列，负均值与非负均值之间留出间隙。
#en `matrixplot` creates a figure `fig`, a native Makie axis `ax` and a [`MatrixPlot` layer](../contexts/objects.md) called `dots`. Use `figure` and `axis` to configure the figure and axis. Sort rows and columns by increasing mean, leaving gaps between negative and nonnegative means.

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
D = MatrixData(A; rownames=string.("S", 1:8), colnames=string.("F", 1:10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)

bubbles = Layer(Bubble(); colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))))
fig, ax, dots = matrixplot(D, bubbles; layout=L,
    figure=(size=(740, 550),), axis=(xaxisposition=:top,),
    legend=(values=-1:0.5:1, title="Value"),
    gridvisible=true, gridcolor=:gray85, gridwidth=1)
@assert dots isa MatrixPlot # hide

# `Layer` 保存可复用的图元、筛选条件和映射，不绑定数据。`bubbles` 用绝对值的平方根控制直径，同样大小的格子中，绝对值翻倍，面积也翻倍。颜色按原值映射，负值偏红，正值偏蓝。
#en A `Layer` stores a reusable glyph, mask and encoding without binding data. In `bubbles`, diameter scales with the square root of the magnitude. Doubling the magnitude doubles the area in equal-sized cells. Color uses the signed value, with red for negative and blue for positive.
#
# 这里把 `legend` 写在 `matrixplot` 里，右侧颜色条只解释 `dots` 的填色。下文在另一张图里复用 `bubbles` 时，可以单独决定是否添加图例。
#en The `legend` option on this call to `matrixplot` adds a colorbar for the fill of `dots`. When you reuse `bubbles` in another figure below, you can choose its legends independently.
#
# ## 在已有图层上叠加标记
#en ## Add markers to an existing layer
#
# 把 `dots` 和配置一起传给 `matrixplot!`，`stars` 就和气泡共享数据和布局。`Where` 里的 [`c.value`](../contexts/metadata.md#从-c-读取数据) 是带符号的偏差。
#en Pass `dots` and a configuration to `matrixplot!` so `stars` shares the bubble data and layout. In `Where`, [`c.value`](../contexts/metadata.md#Read-data-from-c) is the signed deviation.

high = Layer(Marker(:star5);
    mask=Where(c -> c.value >= 0.90),
    encode=(size=0.40cs, color=:white))
stars = matrixplot!(dots, high);

# 用偏差不高于 `-0.90` 的位置初始化复核表 `R`，再显式传入它。`review` 拥有独立的数据绑定，之后可以单独修改。三个图层共用位置、标签和网格，后画的标记盖在气泡上。
#en Initialize a review matrix `R` with entries at or below `-0.90`. Pass it explicitly to give `review` a separate binding that can be edited independently. The layers share positions, labels and a grid. Markers drawn later appear on top of bubbles.

R = Int.(A .<= -0.90)
review = matrixplot!(dots, R;
    glyph=Marker(:diamond), mask=Nonzero(:value),
    encode=(size=0.32cs, color=:gold, strokecolor=:white, strokewidth=1))
fig
save("layers.png", fig); # hide
@assert matrixlayout(dots) === matrixlayout(stars) === matrixlayout(review) # hide

# ![大的蓝色气泡中有白星，大的红色气泡中有金色菱形，右侧颜色条从负一到正一](layers.png)
#en ![White stars on large blue bubbles and gold diamonds on large red bubbles, with a colorbar from minus one to one.](../../../../generated/guide/axes/layers.png)
#
# 显示位置 `(3, 3)` 对应 S1 的 F10。即使这里没有星号，也能从星号层查到原值 `-0.92`。复核层在同一个位置读到的是 `1`。
#en Display position `(3, 3)` is F10 for S1. Even without a star there, the star layer still returns the original value `-0.92`. The review layer returns `1` at that position.

xy = cellcenter(dots, 3, 3)
@assert cellat(dots, xy).value == cellat(stars, xy).value == -0.92
@assert cellat(review, xy).value == 1

# 首层设置布局、刻度和共享网格。追加层只给自己的 `mask`，无需重复这些设置。要只框对角块，可从任一有效层调用 `matrixgrid!(review; blockvisible=true, blockmask=Diag)`。三层都沿用同一套[网格](grid.md)。
#en Set layout, ticks and the shared grid on the first layer. Each added layer supplies its own `mask`. Call `matrixgrid!(review; blockvisible=true, blockmask=Diag)` from any live layer to outline diagonal blocks on the [shared grid](grid.md).
#
# ## 在已有 Axis 上复用配置
#en ## Reuse a configuration on an existing Axis
#
# 已经用 Makie 排好版时，将 `Axis` 传给 `matrixplot!`，返回值就是新图层。第二张图复用 `bubbles` 和 `high`，只把星号阈值提高到 `0.98`。调用处同名关键字优先，第一张图仍用 `0.90`。
#en If you already have a Makie layout, pass its `Axis` to `matrixplot!` to get a new layer. Reuse `bubbles` and `high` in a second figure with a higher star threshold of `0.98`. Call-site keywords take precedence, so the first figure keeps its threshold of `0.90`.

fig2 = Figure(size=(680, 570))
ax2 = Axis(fig2[1, 1]; title="Value ≥ 0.98")
p = matrixplot!(ax2, D, bubbles; layout=L, matrixticks=true, gridvisible=true)
matrixplot!(p, high; mask=Where(c -> c.value >= 0.98))
tightlimits!(ax2)
fig2
save("reuse.png", fig2); # hide

# ![提高阈值后，只有右下角 S4 的 F8 气泡保留白星](reuse.png)
#en ![Only F8 in S4 at the bottom right retains a star at the higher threshold.](../../../../generated/guide/axes/reuse.png)
#
# ## 选用哪种调用
#en ## Choose a calling form
#
# | 调用 | 新图层使用的数据 | 布局 |
# |:---|:---|:---|
# | `matrixplot(D)` | `D` | 新建图、轴和矩阵布局 |
# | `matrixplot!(ax, D)` | `D` | 在已有轴上新建一组矩阵图层 |
# | `matrixplot!(p)` | 与 `p` 共用同一绑定 | 沿用 `p` 的布局 |
# | `matrixplot!(p, R)` | 独立绑定 `R` | 沿用 `p` 的布局 |
#en | Call | Data for the new layer | Layout |
#en |:---|:---|:---|
#en | `matrixplot(D)` | `D` | New figure, axis and matrix layout |
#en | `matrixplot!(ax, D)` | `D` | New matrix on the existing axis |
#en | `matrixplot!(p)` | Same binding as `p` | Shared with `p` |
#en | `matrixplot!(p, R)` | Independent binding to `R` | Shared with `p` |
#
# 四种写法都能把 `Layer` 放在最后一个位置参数。追加图层时，独立矩阵须与原矩阵同尺寸，显式提供的行列元数据须与现有设置一致。布局和刻度在建图时确定，之后通过[共享网格](grid.md)和[更新接口](updates.md)调整。
#en All four forms accept a `Layer` as the last positional argument. An independent matrix must match the original dimensions. Any row or column metadata you supply must agree with the shared settings. Configure layout and ticks when creating the matrix, then use the [grid](grid.md) and [update](updates.md) APIs to make changes.
#
# API 速查　[`matrixplot`](@ref) · [`matrixplot!`](@ref) · [`MatrixPlot`](@ref) · [`Layer`](@ref)
#en API reference　[`matrixplot`](@ref) · [`matrixplot!`](@ref) · [`MatrixPlot`](@ref) · [`Layer`](@ref)
