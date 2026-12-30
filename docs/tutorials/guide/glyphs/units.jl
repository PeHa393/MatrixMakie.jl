# # 局部坐标与尺寸
#en # Local coordinates and sizes
#
# 8 条产线每班可用的时间不同。每格画一条从左到右的进度线，端点标出有效运行时间占比。把长班次的列加宽，再放大局部，观察哪些尺寸跟着格子变化。
#en Eight production lines run shifts of different lengths. Draw a track in each cell and place a dot at the fraction of the shift spent running. Widen the columns for long shifts and zoom in to compare how sizes respond.
#
# ## 格心和四种长度单位
#en ## Cell center and four length units
#
# 局部坐标原点 `(0, 0)` 在格心。默认坐标轴中，正 x 向右，正 y 向上。矩阵的行号向下增加。局部长度按当前绘图区和轴范围换算。
#en Local coordinates start at the cell center `(0, 0)`. On standard axes, positive x goes right and positive y goes up. Matrix row numbers increase downward. Local lengths depend on the viewport and current limits.
#
# ```@setup units
# using CairoMakie
# let
#     fig = Figure(size=(720, 580), figure_padding=0)
#     ax = Axis(fig[1, 1]; limits=(-320, 400, -290, 290))
#     hidedecorations!(ax)
#     hidespines!(ax)
#     ink, blue, teal, orange = "#23354B", "#275EAA", "#007B76", "#B94B0B"
#     poly!(ax, Rect2f(-200, -200, 400, 400); color="#E1F5F2")
#     linesegments!(ax, [(-200, -200), (-200, 200), (200, -200), (200, 200)];
#                   color=teal, linestyle=:dash, linewidth=1.5)
#     lines!(ax, Rect2f(-300, -200, 600, 400); color=ink, linewidth=3)
#     linesegments!(ax, [(-300, 0), (0, 0), (0, -200), (0, 0)];
#                   color="#9DAFBE", linestyle=:dash, linewidth=2)
#     arrows2d!(ax, [Point2f(0), Point2f(0)], [Vec2f(292, 0), Vec2f(0, 192)];
#               color=ink, shaftwidth=2.5, tipwidth=13, tiplength=16)
#     scatter!(ax, 0, 0; color=ink, markersize=14)
#     text!(ax, [(-50, -27), (260, 24), (30, 166)]; text=["(0, 0)", "+x", "+y"],
#           align=(:center, :center), color=ink, fontsize=24)
#     function measure(x1, y1, x2, y2, text, color; kwargs...)
#         bracket!(ax, x1, y1, x2, y2; text, color, textcolor=color, font=:bold,
#                  fontsize=26, offset=10, width=22, linewidth=3, linecap=:round, kwargs...)
#     end
#     measure(-300, 200, 300, 200, "cw = 600px", ink)
#     measure(300, 200, 300, -200, "ch = 400px", ink; rotation=π/2)
#     measure(0, 0, 0, 200, "0.5ch", blue; rotation=0, textoffset=48)
#     measure(0, 0, 300, 0, "0.5cw", blue; orientation=:down)
#     measure(-200, -200, 200, -200, "cs = 400px", teal; orientation=:down)
#     measure(-290, -135, -210, -135, "80px", orange; style=:square, width=12)
#     save("cell_units.png", fig)
#     @assert Makie.widths(ax.scene.viewport[]) == Makie.widths(ax.finallimits[])
# end
# ```
#
# ![格心为原点，右边界和上边界距格心分别为半格宽和半格高。格宽 600、格高 400，浅色正方形边长 400，橙色标尺长 80 个逻辑像素](cell_units.png)
#en ![The right and top edges are half a cell width and height from the origin. In this 600 by 400 cell the shaded square has side 400 and the orange scale bar spans 80 logical pixels.](../../../../generated/guide/glyphs/cell_units.png)
#
# 图中的格子宽 600、高 400 个逻辑像素。浅色正方形刚好抵住上下两边，所以 `cs = ch`。从格心向右走 `0.5cw` 是 300 个逻辑像素，向上走 `0.5ch` 是 200 个。若在坐标轴中把格子的宽高都放大一倍，正方形的边长也会翻倍，橙色标尺仍长 `80px`。
#en This cell measures 600 by 400 logical pixels. The shaded square touches the top and bottom, so `cs = ch`. From the center, `0.5cw` spans 300 logical pixels to the right and `0.5ch` spans 200 upward. Zooming the axes to double both cell dimensions doubles the side of the square, while the orange scale bar stays `80px` long.
#
# | 单位 | 意义 | 示例 |
# |:---|:---|:---|
# | `cw` | 当前格子的显示宽度 | `-0.5cw` 到左边 |
# | `ch` | 当前格子的显示高度 | `0.5ch` 到上边 |
# | `cs` | 两者较短的一边 | `0.2cs` 给圆点留足空间 |
# | `px` | 逻辑像素 | `2px` 固定线宽 |
#en | Unit | Meaning | Example |
#en |:---|:---|:---|
#en | `cw` | Displayed cell width | `-0.5cw` reaches the left edge |
#en | `ch` | Displayed cell height | `0.5ch` reaches the top edge |
#en | `cs` | Shorter of the two | `0.2cs` leaves room around a dot |
#en | `px` | Logical pixel | `2px` fixes the stroke width |
#
# ## 一条随格宽改变的轨道
#en ## A track that follows cell width
#
# 用 `0.5cw - 5px` 在两端各留 5 个像素。`MatrixMakie.resolve` 在绘制当前格子时把长度换成像素。格子窄到放不下两端留白时跳过。深色圆点表示当前进度，短竖线标出 80% 参考位置。
#en Use `0.5cw - 5px` to leave five pixels at each end. `MatrixMakie.resolve` converts a length to pixels for the current cell. Skip cells too narrow for the margins. The dark dot shows progress. A short tick marks 80%.

using CairoMakie, MatrixMakie, Random

function track!(pen; fraction, color)
    half = MatrixMakie.resolve(0.5cw - 5px, pen)
    half > 0 || return
    x = (2 * fraction - 1) * half
    tick = 0.6 * half
    Makie.lines!(pen, [(-half, 0), (half, 0)]; color=:gray85, linewidth=3px)
    Makie.lines!(pen, [(-half, 0), (x, 0)]; color, linewidth=3px)
    Makie.linesegments!(pen, [(tick, -0.13ch), (tick, 0.13ch)];
                        color=:slategray, linewidth=1px)
    Makie.scatter!(pen, x, 0; markersize=0.15cs + 2px, color)
end
nothing # hide

# `fraction=0` 对应左端，`0.5` 对应格心，`1` 对应右端。内置 `Bubble` 的纯数值直径默认按 `cs`，而 `pen` 的局部命令把纯数值坐标、字号和线宽按像素解释。`resolve(x, pen, cs)` 可以让自定义参数中的纯数值也按短边解释。
#en Fractions 0, 0.5 and 1 place the dot at the left end, center and right end. A bare number for a built-in `Bubble` diameter uses `cs`. Local `pen` commands interpret plain coordinates, font sizes and stroke widths in pixels. Use `resolve(x, pen, cs)` to interpret a bare custom parameter relative to the short side.
#
# ## 非等宽列与缩放
#en ## Unequal columns and zoom
#
# 模拟四天的早、中、晚班，时长分别为 8、10、6 小时。`colweights` 按工时分配列宽。同一列里端点越靠右，运行时间越长。跨列比较占比时看端点相对短竖线的位置。
#en Simulate four days with shifts of 8, 10 and 6 hours. `colweights` allocates width by shift duration. Within a column, a dot farther right means more runtime. Compare fractions across columns by looking at the dot relative to its reference tick.

rng = Xoshiro(17)
hours = repeat([8, 10, 6], 4)
days = repeat(1:4, inner=3)
labels = string.("D", days, repeat(["a", "b", "c"], 4))
uptime = round.(hours' .* (0.38 .+ 0.62 .* rand(rng, 8, 12)); digits=2)
D = MatrixData(uptime; rownames=string.("Line ", 1:8), colnames=labels,
    coldata=(hours=hours,), colweights=:hours)
L = MatrixLayout(D; colgroups=days, colgap=2)
ratio = Source(c -> c.value / c.coldata.hours)
fig, ax, p = matrixplot(D; layout=L, glyph=track!,
    encode=(fraction=ratio => Scale(domain=(0, 1)),
            color=ratio => Bins([0.8], [:darkorange3, :teal])),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(910, 440),))
@assert L.x.widths[1:3] == [8, 10, 6]
fig
save("units.png", fig); # hide

# ![每天三列宽度随工时变化，橙色端点未达八成，青色端点达到或超过八成](units.png)
#en ![Shift widths follow duration. Orange dots fall short of 80% and teal dots reach it.](../../../../generated/guide/glyphs/units.png)
#
# 放大前两天的前四条产线。轨道变长，参考线变高，点径的 `0.15cs` 部分也变大。两端各 5 像素的留白和 3 像素的线宽保持不变。
#en Zoom to the first four lines on days one and two. Tracks lengthen, ticks grow taller and the `0.15cs` part of each dot grows. Five-pixel margins and three-pixel lines stay fixed.

xlims!(ax, L.x.lo[1], L.x.hi[6])
ylims!(ax, L.y.lo[4], L.y.hi[1])
fig
save("tracks_zoom.png", fig); # hide
#md deletematrix!(p); # hide

# ![放大后的轨道和参考刻度随格子伸展，线宽保持不变](tracks_zoom.png)
#en ![Zoomed tracks and ticks stretch with their cells while strokes keep their width.](../../../../generated/guide/glyphs/tracks_zoom.png)
#
# 长度的加减要在同一表达式中保留单位。`cw`、`ch`、`cs`、`px` 乘标量、相加或相减后仍是局部长度。需要比较大小、限制最小尺寸时，先在 `pen` 中解析。更多局部命令见[自定义图元](custom_glyphs.md)。
#en Adding, subtracting and scaling `cw`, `ch`, `cs` and `px` produces another local length. Resolve it in the glyph before comparing lengths or enforcing a minimum. See [Custom glyphs](custom_glyphs.md) for more drawing commands.
#
# API 速查　[`cw`](@ref) · [`ch`](@ref) · [`cs`](@ref) · [`px`](@ref) · [`MatrixMakie.resolve`](@ref)
#en API reference　[`cw`](@ref) · [`ch`](@ref) · [`cs`](@ref) · [`px`](@ref) · [`MatrixMakie.resolve`](@ref)
