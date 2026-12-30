# # 柱形与棒棒糖
#en # Bars and lollipops
#
# 8 个配送中心的月度收支以托盘计。入库多于出库时库存增加，记为正值。两者相等时为零。先画柱形看增减，再用棒棒糖突出端点。
#en Track monthly pallet movements at 8 depots. Positive net flow means more pallets arrived than left. Equal counts give zero. Start with bars for gains and losses, then emphasize endpoints with lollipops.
#
# ## 从格心出发的有符号高度
#en ## Signed heights from the cell center
#
# 模拟入库和出库记录。用最大绝对差作为两侧共同上限，保证 `0` 总是映射到格心。蓝色为净入库，橙色为净出库。
#en Simulate inbound and outbound counts. Use the largest absolute difference for both limits to keep zero at the cell center. Blue indicates net inflow and orange net outflow.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(614)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
inbound = rand(rng, 500:1100, 8, 12)
swing = [90, 65, 15, -25, -55, -105, -70, 15, 80, 130, -45, -100]
outbound = inbound .- swing' .+ rand(rng, -90:90, 8, 12)
outbound[1, 3] = inbound[1, 3]
net = inbound .- outbound
D = MatrixData(net; rownames=string.("Hub ", 1:8), colnames=months)
limit = maximum(abs, net)
height = :value => Scale(domain=(-limit, limit), range=(-0.4, 0.4))
ink = Source(:value, sign) => Levels(-1=>:darkorange3, 0=>:gray50, 1=>:steelblue4)
fig, ax, p = matrixplot(D; glyph=Bar(),
    encode=(height=height, width=0.54, color=ink),
    style=(glyph=(baselinecolor=:gray55, baselinelength=0.78),),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(810, 475),))
@assert cellat(p, cellcenter(p, 1, 3)).value == 0
fig
save("bars.png", fig); # hide

# ![蓝柱从格心向上，橙柱向下，第一行三月只剩零线](bars.png)
#en ![Blue bars rise and orange bars fall. March at Hub 1 shows only a baseline.](../../../../generated/guide/glyphs/bars.png)
#
# `Bar()` 默认 `direction=:y`。上图最大柱长占格高的 40%，柱宽占格宽的 54%。`height` 可以为负，`width` 必须非负。高度或宽度为零时不画柱身，零线仍可见。用 `strokecolor` 和 `strokewidth` 给柱身加边。
#en `Bar()` defaults to `direction=:y`. The longest bar uses 40% of cell height and each bar spans 54% of cell width. `height` can be negative. `width` must be nonnegative. Zero height or width omits the body but can leave a baseline. Use `strokecolor` and `strokewidth` to outline the body.
#
# ## 换向时哪些单位跟着改变
#en ## Units when switching direction
#
# 把 `direction` 设为 `:x`，正值向右。`height` 仍表示从零线到端点的距离，`width` 表示垂直于这个方向的粗细。纯数值随方向换算，显式写出的 `px`、`cw` 和 `ch` 保持各自的含义。
#en Use `direction=:x` to send positive values rightward. `height` still measures the distance from the baseline to the endpoint, and `width` sets thickness across it. Numeric units follow direction. Explicit `px`, `cw` and `ch` keep their meanings.
#
#md # | `direction` | `height` | `width` / `baselinelength` |
#md # |:---|:---|:---|
#md # | `:y` | `ch` | `cw` |
#md # | `:x` | `cw` | `ch` |

Makie.update!(p; style=(glyph=(direction=:x, baselinestyle=:dash),))
fig
save("horizontal.png", fig); # hide

# ![同一批净流量改为水平柱，正值向右，零线改为竖直虚线](horizontal.png)
#en ![The same flows as horizontal bars with positive values to the right of a dashed vertical baseline.](../../../../generated/guide/glyphs/horizontal.png)
#
# ## 区分零线、棒和端点
#en ## Distinguish the baseline, stem and endpoint
#
# `Lollipop` 可以复用高度和颜色规则。棒的 `linecolor` 默认跟随端点颜色。这里固定成灰色，用菱形标净出库，用圆点标其余月份。零值没有棒，仍会在格心画端点。
#en `Lollipop` can reuse the height and color rules. The stem’s `linecolor` follows its endpoint by default. Here stems are gray. Diamonds mark net outflows and circles mark the remaining months. At zero the dot stays at the center without a stem.

fig2, ax2, q = matrixplot(D; glyph=Lollipop(),
    encode=(height=height, color=ink, direction=:x,
            marker=c -> c.value < 0 ? :diamond : :circle, dotsize=0.17cs),
    style=(glyph=(linecolor=:slategray, linewidth=2, baselinecolor=:gray60,
                  baselinelength=0.55, baselinewidth=1, baselinestyle=:dash),),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(810, 475),))
fig2
save("lollipops.png", fig2); # hide

# ![水平实棒连接零线与端点，橙色菱形在左侧，蓝色圆点在右侧](lollipops.png)
#en ![Solid stems connect each baseline to an orange diamond on the left or a blue circle on the right.](../../../../generated/guide/glyphs/lollipops.png)
#
# `baselinestyle` 支持 `:solid` 和 `:dash`，只影响零线。设 `baselinewidth=0` 隐藏零线，设 `linewidth=0` 隐藏棒。端点尺寸默认按短边换算，显式写 `dotsize=8px` 则在缩放时保持直径。
#en `baselinestyle` accepts `:solid` or `:dash` and affects only the baseline. Set `baselinewidth=0` to hide it or `linewidth=0` to hide the stem. Dot size defaults to short-side units. Use `dotsize=8px` to keep the diameter fixed on zoom.
#
# API 速查　[`Bar`](@ref) · [`Lollipop`](@ref) · [`Scale`](@ref) · [`Levels`](@ref)
#en API reference　[`Bar`](@ref) · [`Lollipop`](@ref) · [`Scale`](@ref) · [`Levels`](@ref)
