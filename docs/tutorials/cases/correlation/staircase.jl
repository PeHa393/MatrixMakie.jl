# # 阶梯网格上的气泡叠字与相关椭圆
#en # Labeled bubbles and correlation ellipses on stepped grids
#
# 在[上一张图](../../triangles.md)里，要隔着对角线找气泡对应的数字。这次把数字移到气泡中心，只画下三角。再用同一份汽车数据画上三角椭圆，看看怎样把弱相关也保留下来。
#en In the [previous plot](../../triangles.md), reading a bubble’s value meant looking across the diagonal. Move the numbers inside the bubbles and keep just the lower triangle. Then draw the same vehicle data as upper-triangle ellipses to bring weak correlations back into view.
#
# ## 给下三角留出阶梯边界
#en ## Outline the lower triangle
#
# 继续用同一个排列调整两轴。`gridmask=Lower` 给 55 个格子画边框。`mask` 在此基础上加一道筛选，只画绝对值至少为 0.35 的气泡。这个阈值是为了给数字留空间。
#en Apply the same permutation to both axes. Set `gridmask=Lower` to outline 55 cells. Add a condition to the layer’s `mask` so bubbles appear only for magnitudes of at least 0.35. This cutoff leaves room for the numbers.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
order = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=order, colperm=order)
vars = labels[order]
n = length(vars)

shown = Lower & Where(c -> abs(c.value) >= 0.35)
diameter = Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.92))
tint = :value => Scale(domain=(-1, 1))
fig, ax, bubbles = matrixplot(D; layout=L, glyph=Bubble(), mask=shown,
    encode=(size=diameter, color=tint), colormap=:RdBu,
    gridvisible=true, gridmask=Lower, gridcolor=:gray80, gridwidth=1,
    axis=(aspect=DataAspect(), limits=(-1, n - 1 + 0.02, -0.02, n)),
    figure=(size=(700, 750), figure_padding=20))
hidedecorations!(ax)
hidespines!(ax)
nothing # hide

# 去掉对角线后，第一行和最后一列都没有格子。第 `i` 行的左端是 `(i, 1)`，第 `j` 列的第一个格子是 `(j + 1, j)`。用 `cellanchor` 取左边和上边的中点，再把文字往外挪几个像素。轴范围给左边和上边各空出一格。
#en Without the diagonal, the first row and last column are empty. Row `i` starts at `(i, 1)` and column `j` starts at `(j + 1, j)`. Use `cellanchor` to find the midpoint of each left or top edge and offset the labels by a few pixels. The axis limits leave a cell of space on the left and above.

left = [cellanchor(bubbles, i, 1, :left) for i in 2:n]
tops = [cellanchor(bubbles, j + 1, j, :top) for j in 1:n-1]
text!(ax, left; text=vars[2:end], align=(:right, :center), offset=(-6, 0),
      color=:firebrick, fontsize=17)
text!(ax, tops; text=vars[1:end-1], align=(:center, :bottom), offset=(0, 4),
      color=:firebrick, fontsize=17)
matrixlegend(fig[2, 1], bubbles; vertical=false, title="r", values=-1:0.25:1)
fig
save("lower.png", fig); # hide

# ![变量名沿左边和每级台阶的上沿排列，下三角的 55 格中有 11 格只留边框](lower.png)
#en ![Variables label the left edge and the top of each step. Eleven of the 55 lower cells have only a border.](../../../../generated/cases/correlation/lower.png)
#
# `hp` 行、`am` 列只有格线。这个格子里仍有数据，按显示位置查得到 **−0.24**。换成 `carb` 行、`disp` 列，**0.39** 刚好能留下一个小气泡。
#en Row `hp`, column `am` has only a border. Its value is still available by display position, **−0.24**. At row `carb`, column `disp`, the value **0.39** clears the cutoff and produces a small bubble.

@assert cellat(bubbles, cellcenter(bubbles, 10, 2)).value == -0.24
@assert cellat(bubbles, cellcenter(bubbles, 11, 8)).value == 0.39

# ## 让数字和气泡一起出现
#en ## Give bubbles and labels the same filter
#
# 追加 `NumberGlyph()` 时再传一次 `shown`。两层共享数据和布局，各有自己的掩膜。深色气泡上用白字，浅色气泡上用黑字。
#en Pass `shown` again when adding `NumberGlyph()`. The layers share data and layout, but each has its own mask. Use white text on dark bubbles and black text on light ones.

numbers = matrixplot!(bubbles; glyph=NumberGlyph(), mask=shown,
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=14,
            color=c -> abs(c.value) >= 0.65 ? :white : :black))
fig
save("lower_values.png", fig); # hide
@assert bubbles.index_map[] == numbers.index_map[] # hide
@assert length(numbers.index_map[]) == 44 # hide

# ![44 个气泡都叠加了两位小数，wt 行 mpg 列的深红气泡中央写着白色的负 0.87](lower_values.png)
#en ![All 44 bubbles contain numbers. The dark red bubble at wt and mpg reads −0.87 in white.](../../../../generated/cases/correlation/lower_values.png)
#
# 现在 `wt` 行、`mpg` 列的 **−0.87** 可以直接读出。若只给数字层传 `mask=Lower`，另外 11 个空格也会显示数字。若改变了排序或权重，请重新计算上面的文字锚点。
#en Read **−0.87** directly at row `wt`, column `mpg`. Setting just the text layer’s mask to `Lower` would also label the 11 empty cells. Recompute the text anchors above if you change the order or weights.
#
# ## 让弱相关也有形状
#en ## Keep weak correlations visible
#
# 沿用本页第一个代码块中的数据、布局和颜色映射，把同一批变量放到上三角，去掉 0.35 的筛选。气泡在零附近会缩成一个点。改用 `Marker(Makie.Circle)`，按相关系数的绝对值设置两个直径，再按正负号旋转 +45° 或 −45°。接近零的系数会画成近似圆形。
#en Reuse the data, layout and color mapping from the first code block on this page. Move the pairs to the upper triangle and drop the 0.35 cutoff. Bubbles shrink to a point near zero. Use the magnitude of the correlation to set the two diameters of `Marker(Makie.Circle)` and its sign to rotate it by +45° or −45°. Small correlations look almost circular.
#
# 旋转前，宽和高分别取 `0.88√(1+abs(r))` 和 `0.88√(1−abs(r))`，单位是格子短边。两个直径的平方和固定，旋转后水平和竖直跨度都占格宽的 88%。正相关向右上倾斜，负相关向右下倾斜，绝对值越大越细长。
#en Before rotation, use `0.88√(1+abs(r))` for width and `0.88√(1−abs(r))` for height in units of the cell’s short side. The sum of their squares is constant. After rotation, both spans cover 88% of a square cell. Positive correlations slope up to the right, negative ones slope down, and larger magnitudes give narrower ellipses.

diameters(r) = (0.88 * sqrt(1 + abs(r)), 0.88 * sqrt(1 - abs(r)))
fig2, ax2, ellipses = matrixplot(D; layout=L, glyph=Marker(Makie.Circle), mask=Upper,
    encode=(size=c -> diameters(c.value), rotation=c -> sign(c.value) * π/4, color=tint), colormap=:RdBu,
    gridvisible=true, gridmask=Upper | Diag, gridcolor=:gray80, gridwidth=1,
    axis=(aspect=DataAspect(), limits=(-1, n + 0.02, -0.02, n + 0.02),
          xaxisposition=:top, xticklabelcolor=:firebrick, xticksvisible=false,
          yticklabelsvisible=false, yticksvisible=false),
    figure=(size=(800, 680), figure_padding=22))
hidespines!(ax2)
steps = [cellanchor(ellipses, i, i, :left) for i in 1:n]
text!(ax2, steps; text=vars, align=(:right, :center), offset=(-6, 0),
      color=:firebrick, fontsize=17)
matrixlegend(fig2[1, 2], ellipses; title="r", values=-1:0.25:1)
@assert all(r -> sum(abs2, diameters(r)) ≈ 2 * 0.88^2, R) # hide
nothing # hide

# ## 用斜线补上对角线
#en ## Finish the diagonal with line segments
#
# `gridmask=Upper | Diag` 提前留好了对角格。`r = 1` 时第二个直径为零，直接在格内画一条从左下到右上的线。端点相对格心各偏移 `0.44cs`，与椭圆的跨度一致。
#en The grid already includes the diagonal through `gridmask=Upper | Diag`. At `r = 1` the second diameter vanishes. Draw a line from bottom left to top right with endpoints offset by `0.44cs` from the center on each axis, matching the span of the ellipses.

function diagonal!(pen; color)
    linesegments!(pen, [(-0.44cs, -0.44cs), (0.44cs, 0.44cs)]; color, linewidth=2)
end

diagonal = matrixplot!(ellipses; glyph=diagonal!, mask=Diag,
    encode=(color=tint,), colormap=:RdBu)
fig2
save("upper_ellipses.png", fig2); # hide
@assert length(ellipses.index_map[]) == 55 && length(diagonal.index_map[]) == n # hide

# ![上三角的蓝色椭圆向右上倾斜，红色椭圆向右下倾斜，沿对角线有 11 条蓝色斜线](upper_ellipses.png)
#en ![Blue ellipses slope up to the right, red ones down to the right. Eleven blue lines mark the diagonal.](../../../../generated/cases/correlation/upper_ellipses.png)
#
# 现在 `am` 与 `hp` 的 −0.24 是浅红色椭圆，`mpg` 与 `wt` 的 −0.87 则细得多。下一篇把[相关强度和 p 值](significance.md)分别放在对角线两侧。
#en The −0.24 for `am` and `hp` now appears as a pale red ellipse. The −0.87 for `mpg` and `wt` is much narrower. Next, put [correlation strength and p-values](significance.md) on opposite sides of the diagonal.
#
# API 速查　[`Where`](@ref) · [`matrixgrid!`](@ref) · [`cellanchor`](@ref) · [`Marker`](@ref) · [`cs`](@ref) · [`matrixlegend`](@ref)
#en API reference　[`Where`](@ref) · [`matrixgrid!`](@ref) · [`cellanchor`](@ref) · [`Marker`](@ref) · [`cs`](@ref) · [`matrixlegend`](@ref)
