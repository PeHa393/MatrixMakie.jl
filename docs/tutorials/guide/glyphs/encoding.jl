# # 从数据到图元参数
#en # Mapping data to glyph parameters
#
# 同一班车可以同时看载客量和晚点时间。用面积表示人数，用颜色表示晚点分钟数，再标出接近满载的班次。每个视觉参数都是一个通道，`encode` 指定这些通道怎样取值。
#en Show passenger counts and delays for the same departures. Map counts to area and minutes late to color, then flag departures near capacity. Each visual parameter is a channel. `encode` specifies where its value comes from.
#
# ## 常量、命名矩阵和单元格函数
#en ## Constants, named matrices and cell functions
#
# 模拟 8 条线路各 12 个整点班次。`:value` 和 `:delay` 每格各有一个数，`capacity` 每条线路只有一个数。`c.value` 是 `c.data.value` 的简写。
#en Simulate 12 hourly departures on each of 8 routes. `:value` and `:delay` have one entry per cell. `capacity` has one entry per route. `c.value` is shorthand for `c.data.value`.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(32)
capacity = [55, 80, 65, 90, 55, 70, 80, 65]
load = [0.42, 0.79, 0.94, 0.74, 0.52, 0.46, 0.63, 0.57, 0.48, 0.62, 0.82, 0.96]
ratio = clamp.(load' .+ 0.10 .* randn(rng, 8, 12), 0, 1)
counts = round.(Int, capacity .* ratio)
delay = max.(0, round.(Int, 14 .* ratio .+ 4 .* randn(rng, 8, 12) .- 6))
D = MatrixData((value=counts, delay=delay); rowdata=(capacity=capacity,),
    rownames=string.("R", 1:8), colnames=string.(6:17, ":00"));

# `size` 从主矩阵读取人数。`color` 从第二张矩阵读取晚点分钟数。`strokecolor` 是常量。`strokewidth` 直接调用函数，达到座位数的 90% 就画一道深色边。
#en `size` reads the main count matrix. `color` reads minutes late from the second matrix. `strokecolor` is constant. A function sets `strokewidth` to add a dark rim at 90% capacity or above.

occupancy(c) = c.value / c.rowdata.capacity
area = :value => Scale(sqrt; domain=(0, 90), range=(0, 0.84))
late = :delay => Scale(domain=(0, 15))
fig, ax, p = matrixplot(D; glyph=Bubble(),
    encode=(size=area, color=late, strokecolor=:midnightblue,
            strokewidth=c -> occupancy(c) >= 0.9 ? 2 : 0),
    gridvisible=true, gridcolor=:gray87, colormap=[:lightblue, :teal, :midnightblue],
    legend=(channel=:color, source=:delay, title="Delay (min)"),
    axis=(xaxisposition=:top,), figure=(size=(890, 485),))
c = cellat(p, cellcenter(p, 1, 3))
@assert occupancy(c) == counts[1, 3] / 55
fig
save("encoding.png", fig); # hide

# ![早晚高峰的气泡较大，深色边框表示载客率至少九成，颜色条以分钟为单位](encoding.png)
#en ![Large bubbles at peak hours. Outlines indicate at least 90% occupancy and color shows minutes late.](../../../../generated/guide/glyphs/encoding.png)
#
# `:delay => Scale(...)` 等价于 `Source(:delay) => Scale(...)`。单独的 `color=:teal` 是固定颜色。`color=c -> c.data.delay` 直接返回数值时需要指定 `colorrange`，也不会自动获得上面的分钟刻度。
#en `:delay => Scale(...)` expands to `Source(:delay) => Scale(...)`. A lone `color=:teal` is a fixed color. A function such as `color=c -> c.data.delay` returns a number directly and needs a `colorrange`. It does not attach the scale used for the minute ticks above.
#
# ## 先派生观测值，再映射到通道
#en ## Derive observations before mapping
#
# 要比较拥挤程度，把人数除以各自的座位数。`Source(occupancy)` 接收整个单元格，计算结果再交给 `Scale`。这次相同面积表示相同载客率。保留颜色通道，继续用原来的颜色条。
#en To compare crowding, divide counts by each route’s capacity. `Source(occupancy)` receives a cell and passes the result to `Scale`. Equal areas now indicate equal occupancy. Keep the delay encoding to retain the colorbar.

relative = Source(occupancy) => Scale(sqrt; domain=(0, 1), range=(0, 0.84))
Makie.update!(p; encode=(size=relative, color=late))
nothing # hide

# `Source(:delay, f)` 则只把单个原始值传给 `f`。例如 `Source(:delay, x -> x / 60)` 先把分钟换成小时，输入域也要按小时写。`:value => sqrt` 是 `:value => Scale(sqrt)` 的简写，会同时变换观测值和输入域端点。
#en `Source(:delay, f)` passes a single raw value to `f`. For example, `Source(:delay, x -> x / 60)` converts minutes to hours before scaling, so specify the domain in hours. `:value => sqrt` is shorthand for `:value => Scale(sqrt)` and transforms both observations and domain endpoints.
#
# ## 一次返回整组参数
#en ## Return a complete set of channels
#
# 满载或接近满载时才显示百分数。整组函数返回命名元组，用 `nothing` 跳过该格。返回空元组 `(;)` 则沿用图元默认参数。`mask` 先选格子，随后才执行这里的逐格函数。
#en Label only departures near capacity. A whole-cell function returns a named tuple. Return `nothing` to skip a cell or `(;)` to use the glyph defaults. The layer mask runs before this per-cell function.

function label_load(c)
    occupancy(c) >= 0.90 || return nothing
    ink = c.data.delay >= 6 ? :white : :midnightblue
    return (text=string(round(Int, 100 * occupancy(c)), "%"), fontsize=12, color=ink)
end
matrixplot!(p; glyph=NumberGlyph(), encode=label_load)
fig
save("occupancy.png", fig); # hide

# ![面积改为载客率，接近满载的气泡内标有百分数](occupancy.png)
#en ![Area now represents occupancy. Labels identify departures near capacity.](../../../../generated/guide/glyphs/occupancy.png)
#
# 也可以让一个尺度一次给出全部通道，例如 `encode=:delay => Bins([10], [(size=0.2, color=:gray), (size=0.7, color=:red)])`。内置图元会检查通道名。更新 `encode` 会替换整组规则。
#en A single scale can also return all channels, as in `encode=:delay => Bins([10], [(size=0.2, color=:gray), (size=0.7, color=:red)])`. Built-in glyphs validate channel names. Updating `encode` replaces all its rules.
#
# ## 用 scope 决定统计样本
#en ## Choose the statistical sample with scope
#
# `scope` 在准备尺度时筛选原始值，随后才做源变换。它不会删掉图元。只想让晚点班次决定自动范围并只画这些班次，需要分别设置数据源和掩膜。
#en `scope` filters raw observations before source transformation when preparing a scale. It does not remove glyphs. To let late departures set the automatic domain and draw only those departures, specify both a source and a mask.

late_only = Source(:delay; scope=:nonzero)
fig2, ax2, q = matrixplot(D; glyph=Bubble(), mask=Nonzero(:delay),
    encode=(size=relative, color=late_only => Scale()), colormap=:plasma,
    legend=(title="Delay (min)",),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(890, 485),))
@assert minimum(delay) == 0 && maximum(delay) > 0
@assert MatrixMakie.domain(q.rules[].color.prepared) == extrema(filter(>(0), delay)) # hide
fig2
save("late_only.png", fig2); # hide

# ![准点班次留白，颜色条从实际发生的最短晚点时间开始](late_only.png)
#en ![On-time cells are blank. The colorbar begins at the smallest positive delay.](../../../../generated/guide/glyphs/late_only.png)
#
# | `scope` | 参与统计的原始位置 |
# |:---|:---|
# | `:all` | 默认值。包含稀疏矩阵的隐式零 |
# | `:stored` | 稀疏矩阵只取已存储项，含显式零。普通稠密矩阵仍取全部位置 |
# | `:nonzero` | 排除原始零，包括显式存储的零 |
#en | `scope` | Raw positions used for statistics |
#en |:---|:---|
#en | `:all` | Default. Includes implicit zeros of sparse matrices |
#en | `:stored` | Stored sparse entries including explicit zeros, or all dense entries |
#en | `:nonzero` | Excludes raw zeros, including explicitly stored zeros |
#
# 命名矩阵源跳过缺失和非有限值。上下文源 `Source(f)` 只支持 `:all`，函数可能读到缺失字段，需要自己处理。自动范围可能用到未绘制的格子，源函数应能处理全部候选观测。
#en Named sources skip missing and nonfinite values. A context source `Source(f)` accepts only `:all`. Handle missing fields in the function. Automatic domains may use cells outside the mask, so source functions must handle every candidate observation.
#
# API 速查　[`Source`](@ref) · [`Scale`](@ref) · [`Bins`](@ref) · [`Nonzero`](@ref)
#en API reference　[`Source`](@ref) · [`Scale`](@ref) · [`Bins`](@ref) · [`Nonzero`](@ref)
