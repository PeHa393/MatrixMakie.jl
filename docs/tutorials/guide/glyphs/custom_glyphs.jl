# # 自定义图元
#en # Custom glyphs
#
# 一个格子里既要看月降水量的中位数，又要看年际波动，可以把区间、圆点和文字组合成一个图元。再画一张水滴图，只比较典型降水量。
#en Combine an interval, dot and label in one cell to compare median monthly rainfall and year-to-year variation. Then use a drop shape to compare typical rainfall alone.
#
# ## 准备每格的统计量
#en ## Summarize each cell
#
# 模拟 8 个雨量站、12 个月、20 年的降水量，单位为毫米。沿第三维求四分位数，得到三张同尺寸的矩阵。`value` 放中位数，`low` 和 `high` 放第 25、75 百分位数。
#en Simulate 20 years of monthly precipitation in millimeters for 8 gauges. Compute quartiles along the third dimension to obtain three matrices of the same size. `value` holds medians, `low` and `high` the 25th and 75th percentiles.

using CairoMakie, MatrixMakie, Random, Statistics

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
# 先定义一个以格心为原点的轮廓。`MoveTo` 定起点，`CurveTo` 给出两个控制点和终点，填充用的路径要以 `ClosePath` 闭合。每条路径只支持单个不自交、无孔的轮廓。把路径留在函数外，各格只改变比例和颜色。
#en Define one contour around the cell center. `MoveTo` sets the start. `CurveTo` takes two control points and an endpoint. A filled path must end with `ClosePath`. Each path supports a single non-self-intersecting contour without holes. Reuse it across cells and vary only scale and color.

drop = Makie.BezierPath([
    Makie.MoveTo(0, 0.5),
    Makie.CurveTo(-0.08, 0.26, -0.38, 0.10, -0.38, -0.15),
    Makie.CurveTo(-0.38, -0.61, 0.38, -0.61, 0.38, -0.15),
    Makie.CurveTo(0.38, 0.10, 0.08, 0.26, 0, 0.5),
    Makie.ClosePath()
])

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
# API 速查　[`MatrixMakie.resolve`](@ref) · [`cw`](@ref) · [`ch`](@ref) · [`cs`](@ref) · [`px`](@ref)
#en API reference　[`MatrixMakie.resolve`](@ref) · [`cw`](@ref) · [`ch`](@ref) · [`cs`](@ref) · [`px`](@ref)
