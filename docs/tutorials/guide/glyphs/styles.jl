# # 颜色、样式与缺失值
#en # Colors, styles and missing values
#
# 模拟 8 个监测站逐月记录的温度距平与有效天数。气泡填色表示相对历年同期的温差，描边表示当月有多少天拿到了有效读数。下面对比接近零、超出色域和缺测这三种情况。
#en Simulate monthly temperature anomalies and valid observation days at 8 stations. Fill shows departure from the historical monthly mean. Outlines show how many days had valid readings. Compare near-zero, out-of-range and missing observations.
#
# ## 主题、共享默认值和逐层覆盖
#en ## Theme, shared defaults and layer overrides
#
# `with_theme` 把设置限定在这次建图里。`MatrixPlot.style.glyph` 提供图元默认值，`style.grid` 设置共享格线，Axis 的刻度字号仍由 Makie 管理。
#en `with_theme` scopes the theme to plot creation. `MatrixPlot.style.glyph` provides glyph defaults, `style.grid` configures the shared grid and Makie still manages Axis tick labels.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(83)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
stations = string.("T", 1:8)
anomaly = Matrix{Union{Missing, Float64}}(round.(1.3 .* randn(rng, 8, 12); digits=1))
days = rand(rng, 14:28, 8, 12)
anomaly[1, 1:4] = [0.0, -3.2, 3.4, missing]
anomaly[5, 7] = missing
anomaly[7, 2] = NaN
D = MatrixData((value=anomaly, days=days); rownames=stations, colnames=months)
theme = (glyph=(color=:steelblue, size=0.65cs, strokewidth=1px),
         grid=(visible=true, color=:gray88, linewidth=1))
lowcoverage = Where(c -> c.data.days < 17)
fig, ax, p = with_theme(MatrixPlot=(style=theme,), Axis=(xticklabelsize=14,)) do
    matrixplot(D; glyph=Bubble(), style=(glyph=(size=0.72cs, color=:teal),),
        axis=(xaxisposition=:top,), figure=(size=(880, 465),))
end
flags = matrixplot!(p; glyph=Marker(:diamond), mask=lowcoverage,
    style=(glyph=(size=0.24cs, color=:gold),),
    encode=(color=:white, strokewidth=0))
fig
save("theme.png", fig); # hide

# ![青色气泡采用共享样式，有效天数不足十七天的格子中叠有白色菱形](theme.png)
#en ![Teal disks use shared defaults. White diamonds mark months with fewer than 17 valid days.](../../../../generated/guide/glyphs/theme.png)
#
# 首层把主题的蓝色改为青色，供后续内置图元继承同名默认值。菱形层单独指定较小的尺寸和金色，最后 `encode.color=:white` 让菱形呈白色。优先级从高到低为显式通道、本层样式、建图时的共享样式、主题和图元内置值。此时填色与温差无关，所以即使温差缺测也有气泡。
#en The first layer changes blue to teal for subsequent built-in glyphs with matching channels. The diamond layer specifies a smaller size and gold fill. Explicit `encode.color=:white` makes the diamond white. Explicit channels take priority over layer style, shared defaults set at creation, theme and built-in defaults, in that order. The fill is independent of temperature here, so missing observations still have disks.
#
# ## 分别映射填色和描边
#en ## Map fill and stroke separately
#
# 隐藏菱形，把有效天数改用描边表示。温差在 −2 到 +2 °C 之间时从蓝色过渡到红色。更冷的格子用深紫色，更热的用橙色。有效天数越多，外圈越绿。
#en Hide the diamonds and move coverage to the outlines. Anomalies between −2 and +2 °C run from blue to red. Colder extremes are purple and hotter extremes orange. More valid days give greener rings.

Makie.update!(flags; visible=false)
temperature = :value => Scale(domain=(-2, 2), outside=:extend)
coverage = :days => Scale(domain=(14, 28))
Makie.update!(p;
    encode=(color=temperature, strokecolor=coverage, strokewidth=3px),
    colormap=(color=Reverse(:RdBu), strokecolor=[:lightgray, :seagreen]),
    lowclip=(color=:indigo,), highclip=(color=:darkorange,),
    missingcolor=:gray65)
matrixlegend(fig[1, 2], p; channel=:color, values=-2:1:2, title="Δ °C")
matrixlegend(fig[1, 3], p; channel=:strokecolor, values=14:2:28, title="Days")
fig
save("styles.png", fig); # hide

# ![T1 前四个月依次为零温差、低端越界、高端越界与缺测，外圈独立表示有效天数](styles.png)
#en ![T1 starts with zero, a cold extreme, a hot extreme and a missing observation. Outlines show valid days independently.](../../../../generated/guide/glyphs/styles.png)
#
# 这里先更新映射，再给同一层 `p` 加两条颜色条。`channel=:color` 读温差，`channel=:strokecolor` 读有效天数。
#en After updating the mappings, add two colorbars to the same layer `p`. Use `channel=:color` for temperature anomalies and `channel=:strokecolor` for valid days.
#
# `colormap`、`colorrange`、`lowclip`、`highclip` 都能按 `color` 和 `strokecolor` 分别指定。`Scale` 已声明输出范围，默认是 `(0, 1)`，颜色条刻度则用输入单位。若同时写 `colorrange`，必须等于输出端点按升序组成的范围。直接返回数字颜色的函数需要显式设置该范围。
#en Set `colormap`, `colorrange`, `lowclip` and `highclip` separately for `color` and `strokecolor` if needed. `Scale` declares its output range, by default `(0, 1)`, while colorbar ticks use input units. An explicit `colorrange` must match the sorted output endpoints. A function returning numeric colors directly needs an explicit range.
#
# 默认 `outside=:clamp` 会把越界值压到端点。要让 `lowclip` 和 `highclip` 生效，需要让映射结果越过颜色范围，这里使用 `:extend`。柱形零线的 `baselinecolor`、棒棒糖的 `linecolor` 与表盘的 `arccolor` 应直接给具体颜色。
#en The default `outside=:clamp` holds values at endpoints. To use `lowclip` and `highclip`, let mapped values cross the color limits with `:extend`. Supply concrete colors for `baselinecolor`, `linecolor` and `arccolor` on bars, lollipops and dials.
#
# ## 缺失色能替换什么
#en ## What a missing color can replace
#
# 映射结果为 `missing`、`NaN` 或无穷时，默认跳过该格。`missingcolor=:gray65` 为缺失的颜色通道提供具体颜色，原始数据仍保留。若尺寸、角度等其他通道也无效，或整组 `encode` 返回 `nothing`，仍会跳过。下面恢复默认行为，比较 T1 四月的空格和一月的零温差。
#en A channel returning `missing`, `NaN` or infinity normally skips the cell. `missingcolor=:gray65` supplies a concrete replacement for invalid color channels while preserving the raw data. An invalid size or angle still skips the cell, as does a whole-cell encoding that returns `nothing`. Restore the default and compare T1 in April with zero in January.

Makie.update!(p; missingcolor=nothing)
@assert ismissing(cellat(p, cellcenter(p, 1, 4)).value)
@assert cellat(p, cellcenter(p, 1, 1)).value == 0
@assert length(p.index_map[]) == length(anomaly) - 3 # hide
fig
save("missing.png", fig); # hide

# ![取消缺失色后，三处缺测位置留白，零温差保留浅色气泡和描边](missing.png)
#en ![With no replacement color three cells are blank. Zero retains its pale fill and outline.](../../../../generated/guide/glyphs/missing.png)
#
# 更新本层 `style` 不会重写建图时其他层继承的默认值。共享格线与块边框用 [`matrixgrid!`](../axes/grid.md) 修改。
#en Changing a layer’s `style` leaves the original shared defaults intact. Use [`matrixgrid!`](../axes/grid.md) to edit shared grid lines and block outlines.
#
# 图元描边跟随本层图元。共享块框用 [`matrixgrid!`](@ref) 统一设置 `blockcolor` 和 `blockwidth`。例如 `matrixgrid!(p; blockvisible=true, blockmask=Diag, blockcolor=:navy, blockwidth=2)` 只给[对角块](../axes/blocks.md)加深蓝框。
#en Glyph strokes belong to a layer. Set one `blockcolor` and `blockwidth` for shared outlines with [`matrixgrid!`](@ref). For example, `matrixgrid!(p; blockvisible=true, blockmask=Diag, blockcolor=:navy, blockwidth=2)` outlines only the [diagonal blocks](../axes/blocks.md) in navy.
#
# API 速查　[`matrixplot`](@ref) · [`Layer`](@ref) · [`Scale`](@ref) · [`matrixgrid!`](@ref)
#en API reference　[`matrixplot`](@ref) · [`Layer`](@ref) · [`Scale`](@ref) · [`matrixgrid!`](@ref)
