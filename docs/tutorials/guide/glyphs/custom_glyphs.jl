# # 图元 · 从 Makie 到 Pen
#en # Glyphs from Makie to Pen
#
# 先画一个水滴，确定尖端朝向和轮廓。然后给它三个可调参数，让每个格子都能改变水滴的高度、填色和描边宽度。只需选现成形状时，可以直接看[图元图鉴](../../builtin_glyphs.md)。
#en Draw a drop and check its outline and orientation. Then give it three parameters so each cell can set the height, fill and stroke width. For ready-made shapes, see [Choosing a glyph](../../builtin_glyphs.md).
#
# ## 在普通坐标轴上试画
#en ## Sketch on a regular axis
#
# 从三种常见的素材开始。第一幅用 Makie 的线和点标出一个区间及其中点。第二幅手写水滴的贝塞尔路径。`MoveTo` 设起点，`CurveTo` 的三对坐标分别给出两个控制点和终点，`ClosePath` 闭合轮廓。
#en Try three ways to build a shape. The first panel uses a line and a point to mark an interval and its midpoint. The second uses a hand-written Bézier path. `MoveTo` sets the start. The three coordinate pairs in `CurveTo` specify two control points and the endpoint. `ClosePath` closes the contour.

using CairoMakie

preview = Figure(size=(780, 210))
axes3 = [Axis(preview[1, k]; title, limits=(-1, 1, -1, 1), aspect=AxisAspect(1))
         for (k, title) in enumerate(("Makie", "BezierPath", "SVG"))]
hidedecorations!.(axes3)
Makie.lines!(axes3[1], [(-0.7, 0), (0.7, 0)]; color=:steelblue4, linewidth=4)
Makie.scatter!(axes3[1], 0, 0; color=:teal, markersize=24)

drop = Makie.BezierPath([
    Makie.MoveTo(0, 0.5),
    Makie.CurveTo(-0.08, 0.26, -0.38, 0.10, -0.38, -0.15),
    Makie.CurveTo(-0.38, -0.61, 0.38, -0.61, 0.38, -0.15),
    Makie.CurveTo(0.38, 0.10, 0.08, 0.26, 0, 0.5),
    Makie.ClosePath()
])
Makie.scatter!(axes3[2], 0, 0; marker=drop, markersize=112, color=:teal);

# 第三幅从 SVG 导入同一形状。打开 SVG 源文件，找到 `<path d="…"/>`，只复制 `d` 引号内的路径指令。`BezierPath` 接收这段字符串。文件名、整个 XML 文档和外层的样式或变换不会自动解析。若有组变换，先在绘图软件里把变换应用到路径。
#en The third panel imports the shape from SVG. Open the SVG source, find `<path d="…"/>` and copy just the commands inside the quotes of `d`. `BezierPath` reads these commands. It does not load a filename, an XML document or surrounding styles and transforms. Apply group transforms to the path in your drawing tool first.

d = "M 50 0 C 42 24 12 40 12 65 C 12 111 88 111 88 65 C 88 40 58 24 50 0 Z"
shape = Makie.BezierPath(d; fit=true, flipy=true)
Makie.scatter!(axes3[3], 0, 0; marker=shape, markersize=112, color=:teal)
@assert first(shape.commands).p[2] ≈ 0.5 # hide
preview
save("shape_sources.png", preview); # hide

# ![普通坐标轴上的区间和中点、手写贝塞尔水滴与从 SVG 路径得到的水滴。两个尖端均朝上](shape_sources.png)
#en ![An interval with its midpoint, a hand-written drop and an SVG path. Both tips point up.](../../../../generated/guide/glyphs/shape_sources.png)
#
# `fit=true` 把路径居中放入边长为 1 的正方形，默认保持比例。SVG 通常向下为正，试着去掉 `flipy=true`，水滴尖端就会朝下。单个标记可以直接用 `glyph=Marker(shape)`。要独立控制填充、描边或组合几个图形，可以写一个图元函数。
#en `fit=true` centers the path in a unit square and preserves its aspect ratio by default. SVG usually measures y downward. Remove `flipy=true` to see the tip point down. Use `glyph=Marker(shape)` for a single marker. Write a glyph function to control fill and stroke separately or combine several marks.
#
# ## Pen 提供什么
#en ## What Pen provides
#
# 映射函数从[单元格 `c`](../contexts/metadata.md#从-c-读取数据) 取数据。图元函数接收 `Pen`，它是一个格子或图例样本的局部绘图上下文。MatrixMakie 调用图元函数时把它放在第一个位置。把 `Makie.scatter!(ax, …)` 的画布换成 `Makie.scatter!(pen, …)`，此时 `(0, 0)` 就在格心。包负责定位、换算长度、记录命令，并把各格兼容的命令合批绘制。
#en A Mapping functions read the [cell `c`](../contexts/metadata.md#Read-data-from-c). A glyph function receives a `Pen`, the local drawing context for one cell or legend sample. MatrixMakie passes it as the first argument to your glyph function. In `Makie.scatter!(pen, …)` the origin is the cell center. MatrixMakie positions the mark, converts lengths, records the command and batches compatible commands across cells.
#
# 先把左图的线和点搬进一格。两端分别离格心 35% 的格宽，点径占短边的 16%，线宽始终是 3 个逻辑像素。
#en Move the line and dot from the first panel into one cell. The ends sit 35% of the cell width from the center, the dot spans 16% of the short side and the line stays three logical pixels wide.

using MatrixMakie

function midpoint!(pen; color=:teal)
    Makie.lines!(pen, [(-0.35cw, 0), (0.35cw, 0)]; color=:steelblue4, linewidth=3px)
    Makie.scatter!(pen, 0, 0; markersize=0.16cs, color)
end
_, _, midplot = matrixplot([3;;]; glyph=midpoint!, figure=(size=(240, 180),));
#md deletematrix!(midplot); # hide

# | 局部命令 | 输入与常用参数 |
# |---|---|
# | `scatter!(pen, x, y; …)` | 点或标记。给出 `markersize`、`color`，可选 `marker`、`rotation`、`strokecolor`、`strokewidth` |
# | `lines!(pen, points; …)` | 顺次连点，设置 `color` 和 `linewidth`。也接受一条路径 |
# | `linesegments!(pen, points; …)` | 每两个端点画一段，设置 `color`、`linewidth`、`linestyle`（`:solid` 或 `:dash`） |
# | `poly!(pen, shape; color)` | 填充简单多边形、矩形或闭合路径 |
# | `text!(pen, x, y; …)` | 给出 `text` 和 `color`，可调 `fontsize`、`align` |
#en | Local command | Inputs and common keywords |
#en |---|---|
#en | `scatter!(pen, x, y; …)` | Draw a point with `markersize` and `color`. Options include `marker`, `rotation`, `strokecolor` and `strokewidth` |
#en | `lines!(pen, points; …)` | Connect points in order with `color` and `linewidth`. Also accepts a path |
#en | `linesegments!(pen, points; …)` | Draw each pair of endpoints with `color`, `linewidth` and `linestyle` (`:solid` or `:dash`) |
#en | `poly!(pen, shape; color)` | Fill a simple polygon, rectangle or closed path |
#en | `text!(pen, x, y; …)` | Place `text` with `color` and optional `fontsize` and `align` |
#
# **Pen 内部有哪些信息？** 下表对照当前实现。写图元时直接接收 `pen`，使用上面的局部命令和[长度单位](units.md)即可。缩放或更新会触发重绘，避免缓存或修改 `pen`。
#en **What does a Pen hold?** The table describes the current implementation. For your glyph, accept `pen` and use the commands above with [local units](units.md). Zooming and updates can redraw the glyph, so avoid storing or modifying the pen.
#
# | 内部字段 | 用途 |
# |---|---|
# | `center`、`cw`、`ch`、`cs`、`px` | 格心、投影后的宽、高、短边和逻辑像素基准 |
# | `scale`、`pathmode` | 坐标投影换算和路径绘制模式。数据值的换算另由 `Scale` 处理 |
# | `index`、`batches`、`stage` | 记录原矩阵线性索引、绘图批次和命令顺序，供拾取和合批使用 |
#en | Internal fields | Purpose |
#en |---|---|
#en | `center`, `cw`, `ch`, `cs`, `px` | Center, projected width, height, short side and logical pixel unit |
#en | `scale`, `pathmode` | Coordinate projection and path rendering mode. `Scale` handles data values separately |
#en | `index`, `batches`, `stage` | Original linear index, drawing batches and command order for picking and batching |
#
# ## 把水滴变成可调的图元
#en ## Give the drop adjustable parameters
#
# 路径只需建一次。函数分号后列出三个可调参数。`height` 是高度，`color` 是填色，`outline` 是描边宽度。`poly!` 与 `lines!` 共用同一条无孔、不自交的单轮廓路径，填充时必须显式闭合。
#en Construct the path once. The keywords after the semicolon set height, fill and stroke width. `poly!` and `lines!` use the same single contour with no holes or self-intersections. A fill requires an explicit close command.

function stamp!(pen; height=0.7, color=:teal, outline=1px)
    s = MatrixMakie.resolve(height, pen, cs)
    Makie.poly!(pen, shape; scale=s, color)
    Makie.lines!(pen, shape; scale=s, color=:steelblue4, linewidth=outline)
end

one, ax1, p1 = matrixplot([3;;]; glyph=stamp!)
A = [2 0 6; 1 4 3]
six, ax6, p6 = matrixplot(A; glyph=stamp!, encode=(height=0.6, color=:orange),
    figure=(size=(540, 300),), gridvisible=true, gridcolor=:gray85)
@assert unique(p1.index_map[]) == [1] && sort(unique(p6.index_map[])) == 1:6 # hide
six
save("fixed_drops.png", six); # hide
#md deletematrix!(p1); # hide

# ![六个等高的橙色水滴，零订单的格子也画了水滴](fixed_drops.png)
#en ![Six orange drops of equal height, including the cell with zero orders.](../../../../generated/guide/glyphs/fixed_drops.png)
#
# `one` 用默认参数。`six` 把高度和填色改成常量，六个水滴一样大。局部命令的纯数字坐标按逻辑像素解释。这里 `resolve(height, pen, cs)` 让纯数字高度按短边比例解释。试把 `0.6` 换成 `24px` 再缩放，两种写法的描边都保持 `1px`。
#en `one` uses the defaults. `six` overrides height and fill with constants, so all drops look alike. Local commands interpret bare coordinates in logical pixels. Here `resolve(height, pen, cs)` interprets a bare height as a fraction of the short side. Replace `0.6` with `24px` and zoom. The stroke stays `1px` in both cases.
#
# 接着让高度随订单数变化。计数 0 到 6 对应短边的 20% 到 80%，所以 3 对应 50%。`encode` 给出与函数关键字同名的参数，`pen` 由包提供。
#en Now vary height with order count. Counts from 0 to 6 span 20% to 80% of the short side, so 3 maps to 50%. The fields of `encode` match the function keywords. MatrixMakie supplies `pen`.

rule = (height=:value => Scale(domain=(0, 6), range=(0.2, 0.8)), color=:teal)
Makie.update!(p6; encode=rule)
@assert p6.encoded[].params[6].height ≈ 0.5 # hide
six
#md deletematrix!(p6); # hide

# ```@setup custom_glyphs
# let
#     f = Figure(size=(800, 230), fontsize=18)
#     a = Axis(f[1, 1]; title="SVG", limits=(-1, 1, -1, 1), aspect=AxisAspect(1))
#     scatter!(a, 0, 0; marker=shape, markersize=112, color=:teal)
#     b = Axis(f[1, 2]; title="stamp!", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
#     m = Axis(f[1, 3]; title="height", limits=(0, 3, 0, 2), aspect=DataAspect())
#     cell = matrixplot!(b, [3;;]; glyph=stamp!, matrixticks=false)
#     table = matrixplot!(m, A; glyph=stamp!, encode=rule, matrixticks=false, gridvisible=true, gridcolor=:gray80)
#     colsize!(f.layout, 3, Relative(0.42))
#     hidedecorations!.((a,b,m))
#     hidespines!(a)
#     save("stamps.png", f)
#     deletematrix!(cell)
#     deletematrix!(table)
# end
# ```
#
# ![普通坐标轴上的水滴、默认高度的单格水滴、按订单数调整高度的六个水滴](stamps.png)
#en ![A standalone drop, the default one-cell glyph and six drops with height mapped to orders.](../../../../generated/guide/glyphs/stamps.png)
#
# 在[掩膜](masks.md)和[映射](encoding.md)里，`c` 能读取当前格子的数值、索引和行列元数据。到 `stamp!` 绘图时，`height` 和 `color` 已经算好，`pen` 只负责把它们画在这一格。下面的降水例把点、线、面和文字放在一起。
#en In [masks](masks.md) and [mappings](encoding.md), `c` gives you data, indices and row and column metadata. By the time `stamp!` draws, `height` and `color` are ready. The pen places the marks in the cell. The rainfall example combines points, lines, fills and text.
#
# ## 案例 · 降水区间与水滴
#en ## Rainfall intervals and drops
#
# 一个格子里既要看月降水量的中位数，又要看年际波动，可以把区间、圆点和文字组合成一个图元。再画一张水滴图，只比较典型降水量。
#en Combine an interval, dot and label in one cell to compare median monthly rainfall and year-to-year variation. Then use a drop shape to compare typical rainfall alone.
#
# ## 准备每格的统计量
#en ## Summarize each cell
#
# 模拟 8 个雨量站、12 个月、20 年的降水量，单位为毫米。沿第三维求四分位数，得到三张同尺寸的矩阵。`value` 放中位数，`low` 和 `high` 放第 25、75 百分位数。
#en Simulate 20 years of monthly precipitation in millimeters for 8 gauges. Compute quartiles along the third dimension to obtain three matrices of the same size. `value` holds medians, `low` and `high` the 25th and 75th percentiles.

using Random, Statistics

rng = Xoshiro(71)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
season = [22, 27, 40, 65, 88, 130, 165, 154, 108, 69, 45, 28]
rain = [season[j] * (0.55 + 0.08i) * exp(0.32 * randn(rng))
        for i in 1:8, j in 1:12, year in 1:20]
rainfall(q) = [quantile(rain[i, j, :], q) for i in 1:8, j in 1:12]
lo, mid, hi = rainfall.((0.25, 0.5, 0.75))
@assert all(lo .<= mid .<= hi)
D = MatrixData((value=mid, low=lo, high=hi);
    rownames=string.("G", 1:8), colnames=months);

# ## 用 pen 组合面、线、点和文字
#en ## Combine polygons, lines, markers and text with pen
#
# 图元函数的第一个位置参数是当前格子的 `pen`。`encode` 给出的字段成为关键字参数。把统计和单位换算分开，函数只需把三个已归一化的位置画出来。每个位置都按当前格宽计算。
#en A glyph function receives the current cell’s `pen` as its first argument. The fields supplied by `encode` become keyword arguments. Keep statistics separate from geometry. The glyph draws three normalized positions relative to the current cell width.

function interval!(pen; low, center, high, label, color=:steelblue4)
    w = MatrixMakie.resolve(0.8cw, pen)
    x(t) = (t - 0.5) * w
    a, b, m = x(low), x(high), x(center)
    Makie.poly!(pen, [(a, 0.04ch), (b, 0.04ch), (b, 0.26ch), (a, 0.26ch)];
                color=:lightblue)
    Makie.lines!(pen, [(-w/2, 0.15ch), (w/2, 0.15ch)]; color=:gray75, linewidth=0.018cs)
    Makie.linesegments!(pen, [(a, 0.04ch), (a, 0.26ch), (b, 0.04ch), (b, 0.26ch)];
                        color, linewidth=0.026cs)
    Makie.scatter!(pen, m, 0.15ch; markersize=0.14cs, color)
    Makie.text!(pen, 0, -0.19ch; text=label, fontsize=0.20cs, color)
end
nothing # hide

# 所有端点共用 `0` 到全表最大上四分位数的范围。各自估计范围会让相同毫米数落在不同位置。浅蓝色带覆盖中间 50% 的观测区间，圆点和下方的整数都表示中位数。
#en Give every endpoint the same domain from zero to the largest upper quartile. Separate automatic domains could put equal amounts at different positions. The light blue band spans the middle 50% of readings. The dot and rounded label both report the median.

mm = Scale(domain=(0, maximum(hi)))
fig, ax, p = matrixplot(D; glyph=interval!,
    encode=(low=:low => mm, center=:value => mm, high=:high => mm,
            label=c -> string(round(Int, c.value))),
    gridvisible=true, gridcolor=:gray87, axis=(xaxisposition=:top,),
    figure=(size=(930, 520),))
fig
save("interval.png", fig); # hide

# ![每格的短横线共用毫米范围，蓝带表示四分位区间，点和数字表示中位数](interval.png)
#en ![Each track shares a millimeter scale. Bands show interquartile ranges and dots and labels show medians.](../../../../generated/guide/glyphs/interval.png)
#
# ### 放大一个格子看映射
#en ### Trace the mapping in one cell
#
# 用 `limits!(ax, cellrect(p, 6, 6))` 放大全览图第 6 行、第 6 列，看看 G6 站六月的降水量。箭头旁的第一行是绘图命令，第二行标出它用到的参数。线宽、点径和字号都用 `cs` 表示，放大时会随格子的短边一起变大。
#en Use `limits!(ax, cellrect(p, 6, 6))` to zoom in on row 6, column 6 for June at gauge G6. Each arrow pairs a drawing command with its inputs. Line widths, marker diameter and font size use `cs`, so they grow with the shorter side of the cell.
#
# ```@setup custom_glyphs
# limits!(ax, cellrect(p, 6, 6))
# matrixgrid!(p; gridvisible=false)
# hidedecorations!(ax)
# hidespines!(ax)
# let
#     at(u, v) = cellanchor(p, 6, 6, (u, v))
#     scale = MatrixMakie.prepare(mm, mid)
#     a, m, b = 0.1 .+ 0.8 .* scale.((lo[6, 6], mid[6, 6], hi[6, 6]))
#     @assert a < m < b
#     top = [0.15, 0.46, 0.80]
#     bottom = [0.18, 0.50, 0.82]
#     starts = [at.(top, 0.83); at.(bottom, 0.165)]
#     tips = [at(0.22, 0.675), at(m, 0.735), at((m+b)/2, 0.745),
#             at(a, 0.525), at(0.50, 0.22), at(b, 0.525)]
#     arrows2d!(ax, starts, tips; argmode=:endpoint, color=:gray20,
#               shaftwidth=3, tipwidth=15, tiplength=18)
#     text!(ax, [at.(top, 0.95); at.(bottom, 0.105)];
#           text=["lines!", "scatter!", "poly!", "linesegments!", "text!", "linesegments!"],
#           align=(:center, :center), font=:bold, fontsize=29, color=:gray15)
#     text!(ax, [at.(top, 0.88); at.(bottom, 0.035)];
#           text=["w = 0.8cw", ":value → center", "low … high", ":low → low", "c.value → label", ":high → high"],
#           align=(:center, :center), fontsize=25, color=:steelblue4)
# end
# save("interval_detail.png", fig)
# deletematrix!(p)
# ```
#
# ![G6 站六月的单格放大图。灰线标出全表量程，浅蓝带和两条竖线标出四分位区间，蓝点和下方的 138 分别表示中位数的位置和取整读数](interval_detail.png)
#en ![June at G6. The gray track spans the shared scale. The band and end caps mark the interquartile range. The dot locates the median and 138 gives its rounded value.](../../../../generated/guide/glyphs/interval_detail.png)
#
# 灰线长 `w = 0.8cw`，左端是 0，右端是全表最大的上四分位数，约 250.2 mm。`mm` 把每个读数换成它在灰线上的位置比例 `t`。`x(t) = (t - 0.5) * w` 再把这个比例换成相对于格心的水平偏移。
#en The gray track spans `w = 0.8cw`, from zero to the largest upper quartile, about 250.2 mm. The `mm` scale maps each reading to a fraction `t` along the track. Then `x(t) = (t - 0.5) * w` converts that fraction to a horizontal offset from the cell center.
#
# | 数据源 | `encode` 传给图元的参数 | `pen` 在格内画什么 |
# |:---|:---|:---|
# | `:low` 和 `:high`，约 103.2 和 206.7 mm | `low ≈ 0.412`、`high ≈ 0.826` | `poly!` 填充 `a` 到 `b` 之间的区域，`linesegments!` 在两端各画一条竖线 |
# | `:value`，约 137.8 mm | `center ≈ 0.551` | `scatter!` 在 `m ≈ 0.051w` 处画圆点，略偏格心右侧 |
# | 同一个 `c.value` | `label = "138"` | `text!` 将原始读数取整后的字符串画在下方，水平位置固定为 `0` |
#en | Data source | Arguments from `encode` | What the pen draws |
#en |:---|:---|:---|
#en | `:low` and `:high`, about 103.2 and 206.7 mm | `low ≈ 0.412`, `high ≈ 0.826` | `poly!` fills the band from `a` to `b`. `linesegments!` draws one vertical cap at each end |
#en | `:value`, about 137.8 mm | `center ≈ 0.551` | `scatter!` places the dot at `m ≈ 0.051w`, just right of the cell center |
#en | The same `c.value` | `label = "138"` | `text!` prints the rounded raw reading below the track at a fixed horizontal offset of `0` |
#
# `pen` 接收的是单格局部命令，MatrixMakie 会把兼容的命令合批绘制。用 `lines!` 连续连点，`linesegments!` 每两个端点画一段。直接传入的坐标数字按逻辑像素解释，混合单位见[局部坐标与尺寸](units.md)。图元可能在缩放时重新调用，避免在里面改数据或新建 Axis。
#en The pen records local commands and MatrixMakie batches compatible work. `lines!` connects consecutive points. `linesegments!` takes pairs of endpoints. Plain coordinates use logical pixels. See [Local coordinates and sizes](units.md) for mixed units. A glyph may run again on zoom, so avoid mutating data or creating an Axis in it.
#
# ## 用贝塞尔路径画水滴
#en ## Draw a droplet with a Bézier path
#
# 复用开头手写的 `drop`。和 `stamp!` 一样，先填色再描边。这次高度随中位降水量的平方根变化，水滴面积与降水量成正比。
#en Reuse the hand-drawn `drop` from the opening example. Fill it and then stroke it as in `stamp!`. Scaling height with the square root of median rainfall makes the area proportional to rainfall.

function droplet!(pen; height, color)
    scale = height * cs
    Makie.poly!(pen, drop; scale, color)
    Makie.lines!(pen, drop; scale, color=:steelblue4, linewidth=0.8px)
end

ceiling_mm = 50 * ceil(Int, maximum(mid) / 50)
fig2, ax2, q = matrixplot(D; glyph=droplet!, pathmode=:auto,
    encode=(height=:value => Scale(sqrt; domain=(0, ceiling_mm), range=(0, 0.84)),
            color=:value => Scale(domain=(0, ceiling_mm))),
    colormap=[:lightcyan, :deepskyblue3, :midnightblue],
    legend=(values=0:50:ceiling_mm, title="mm"),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(880, 490),))
fig2
save("drops.png", fig2); # hide

# ## 选择路径模式并导出矢量图
#en ## Choose a path mode and export vectors
#
# | `pathmode` | 何时使用 |
# |:---|:---|
# | `:auto` | 默认。Cairo 保留原始曲线，GL 按路径和后端能力选择标记或几何近似 |
# | `:flatten` | 需要折线近似时，按当前显示尺寸细分曲线 |
# | `:path` | 要求后端支持原生路径。GL 不支持原生路径描边，此时用 CairoMakie |
#en | `pathmode` | When to use it |
#en |:---|:---|
#en | `:auto` | Default. Cairo keeps curves. GL selects markers or approximated geometry based on the path and backend |
#en | `:flatten` | Approximate curves with segments at the current display size |
#en | `:path` | Require native support. GL cannot stroke native paths, so use CairoMakie for those outlines |
#
# 局部 `poly!` 或 `lines!` 上的 `pathmode` 优先于图层设置。这里用 CairoMakie 保留水滴轮廓，保存到当前目录。放大 SVG 可以检查边缘。
#en The `pathmode` of a local `poly!` or `lines!` command overrides the layer setting. Here CairoMakie keeps the droplet curves in an SVG saved in the current directory. Zoom in to inspect the edges.

Makie.update!(q; pathmode=:path)
save("rainfall.svg", fig2)
@assert filesize("rainfall.svg") > 0 # hide
#md deletematrix!(q); # hide

# ![导出的 SVG 中，水滴面积与中位降水量成正比，雨季水滴更大、颜色更深](rainfall.svg)
#en ![In the exported SVG, drop area follows median rainfall. The wet season has larger, darker drops.](../../../../generated/guide/glyphs/rainfall.svg)
#
# 想把几条弧画在同一个格子里，可以接着看[双弧表盘](../../cases/custom/glyphs.md)。需要选择绘制位置或计算高度，见[掩膜](masks.md)、[映射](encoding.md)和[内置尺度](scales.md)。
#en For multiple arcs in one cell, try the [double-arc dial](../../cases/custom/glyphs.md). To choose cells or calculate heights, see [masks](masks.md), [mappings](encoding.md) and [built-in scales](scales.md).
#
# API 速查　[`MatrixMakie.resolve`](@ref) · [`cw`](@ref) · [`ch`](@ref) · [`cs`](@ref) · [`px`](@ref)
#en API reference　[`MatrixMakie.resolve`](@ref) · [`cw`](@ref) · [`ch`](@ref) · [`cs`](@ref) · [`px`](@ref)
