# # 映射 · 读懂 encode
#en # Mappings with encode
#
# 从 `encode=(size=:value => Scale(),)` 读起。对 `Bubble()` 来说，这句话的意思是“读取主矩阵中的数，用连续尺度换算成气泡直径”。把它拆开看，再加一个颜色通道。
#en Start with `encode=(size=:value => Scale(),)`. For a `Bubble()` this reads “take the number in the main matrix and use a continuous scale to set the diameter.” Read it from the outside in, then add a color channel.
#
# | 写法 | 左边 | 右边 |
# |---|---|---|
# | `encode=(…, )` | 绘图函数的关键字参数 | 一组带名字的规则，叫作命名元组。只有一项也要留逗号，如 `(color=:teal,)` |
# | `size=…` | 图元的一个参数，称为通道 | 给该通道的值或取值规则。这里的 `=` 给字段指定值，判断相等用 `==` |
# | `:value => Scale()` | 数据源。`:value` 是 [`Source(:value)`](../contexts/sources.md#三种-Source-写法) 的简写 | 尺度。Julia 的 `=>` 把两边组成一个 `Pair`，在这里表示数据源与尺度配对 |
# | `c -> c.value` | 匿名函数的形参 `c`，在通道里接收[当前单元格](../contexts/metadata.md#从-c-读取数据) | 函数体，直接算出该格的参数值 |
#en | Expression | Left | Right |
#en |---|---|---|
#en | `encode=(…, )` | A keyword of the plotting function | A named tuple of rules. Keep the comma for a single field, as in `(color=:teal,)` |
#en | `size=…` | A glyph parameter, called a channel | Its value or a rule for computing it. Here `=` sets a field. Use `==` to test equality |
#en | `:value => Scale()` | A source. Here `:value` stands for [`Source(:value)`](../contexts/sources.md#Three-ways-to-write-a-Source) | A scale. Julia's `=>` creates a `Pair` that couples the source to the scale |
#en | `c -> c.value` | An anonymous function’s argument. In a channel, `c` receives the [current cell](../contexts/metadata.md#Read-data-from-c) | The body returns a value for this cell |
#
# 在 `=>` 右边可以[选用内置尺度](scales.md)，也可以[写自定义尺度](custom_scales.md)。下面用[快速上手](../../bubbles.md)的订单表，直径由计数的平方根决定，颜色由单元格函数决定。
#en On the right of `=>`, [choose a built-in scale](scales.md) or [write a custom scale](custom_scales.md). Using the [quick start counts](../../bubbles.md), let the square root of the count determine diameter and a cell function choose the fill.

using CairoMakie, MatrixMakie

A = [2 0 6; 1 4 3]
diameter = Scale(sqrt; domain=(0, 6), range=(0, 0.85))
fig0, ax0, orders = matrixplot(A; glyph=Bubble(),
    encode=(size=:value => diameter, color=c -> c.value >= 5 ? :orange : :teal),
    gridvisible=true, gridcolor=:gray85, figure=(size=(510, 300),))
@assert orders.encoded[].sizes[6] ≈ 0.85 * sqrt(3/6) # hide
fig0
save("order_channels.png", fig0); # hide

# ![六笔订单对应最大的橙色气泡，三笔订单对应右下角的青色气泡。零订单的直径为零](order_channels.png)
#en ![Six orders produce the largest orange bubble. Three orders give a teal bubble at bottom right. Zero orders give zero diameter.](../../../../generated/guide/glyphs/order_channels.png)
#
# 第 2 行第 3 列的计数是 3，直径占短边的 `0.85 × √(3/6) ≈ 0.601`。因为 3 小于 5，函数返回 `:teal`。把整条颜色规则换成 `color=:teal`，最大的气泡也会变青。这里的零值通过了掩膜，直径为零使它看起来是空的。
#en Row 2, column 3 holds 3. Its diameter spans `0.85 × √(3/6) ≈ 0.601` of the short side. Since 3 is below 5, the function returns `:teal`. Replace the color rule with `color=:teal` to make the largest bubble teal too. The zero passes the mask but has zero diameter.
#
# ## 右边能写什么
#en ## What goes on the right
#
# - **常量**　`color=:teal` 把符号当颜色使用。单独写 `:value` 也只是符号，读取矩阵要把它放在 `=>` 左边或写成 `c.value`。
# - **单通道函数**　`size=c -> c.value / 8` 直接返回直径比例。若颜色函数直接返回数值，另设 [`colorrange`](styles.md)。
# - **源与尺度**　`:value => sqrt` 展开是 `Source(:value) => Scale(sqrt)`。`Source(:value, f)` 先把原始单值传给 `f`，`Source(c -> …)` 可以组合多张矩阵和行列属性，`Scale(f)` 则对观测与输入域端点一起做变换。
#en - **Constant**　`color=:teal` uses the symbol as a color. A bare `:value` is also just a symbol. To read the matrix, put it to the left of `=>` or use `c.value`.
#en - **Channel function**　`size=c -> c.value / 8` returns the diameter fraction directly. A numeric color function also needs [`colorrange`](styles.md).
#en - **Source and scale**　`:value => sqrt` expands to `Source(:value) => Scale(sqrt)`. `Source(:value, f)` feeds a raw value to `f`, while `Source(c -> …)` can combine matrices and metadata. `Scale(f)` transforms observations and domain endpoints together.
#
# 整组 `encode` 还接受一个返回命名元组的函数，或一个输出整组参数的“源与尺度”配对。下面的公交例演示这两种用法。更新 `encode` 时要把想保留的规则一起传入。
#en For the whole `encode` argument you can also supply a function returning a named tuple or a source–scale pair that produces all fields together. The bus example below covers both forms. Include every rule you want to keep when updating `encode`.
#
# ## 左边能写哪些通道
#en ## Available channels by glyph
#
# 每行列出一个内置图元允许的全部字段。比如 `Bubble()` 固定画圆，想改变形状就用 `Marker(:diamond)`。`glyph`、[`mask`](masks.md) 和 `colormap` 与 `encode` 同级，`domain` 和 `range` 写在 `Scale` 里。
#en Each row lists all accepted fields for one built-in glyph. A `Bubble()` is circular. Choose `Marker(:diamond)` to change the shape. `glyph`, [`mask`](masks.md) and `colormap` sit alongside `encode`. Pass `domain` and `range` to `Scale`.
#
# | 图元 | `encode` 接受的通道名 |
# |---|---|
# | [`Tile`](tiles.md) | `color` |
# | [`NumberGlyph`](tiles.md) | `text`、`fontsize`、`align`、`color` |
# | [`Bubble`](markers.md) | `size`、`color`、`strokecolor`、`strokewidth` |
# | [`Marker`](markers.md) | `size`、`color`、`strokecolor`、`strokewidth`、`marker`、`rotation` |
# | [`Sector`](sectors.md) | `fraction`、`radius`、`startangle`、`clockwise`、`color`、`strokecolor`、`strokewidth` |
# | [`Bar`](bars.md) | `direction`、`height`、`width`、`color`、`strokecolor`、`strokewidth`、`baselinecolor`、`baselinewidth`、`baselinelength`、`baselinestyle` |
# | [`Lollipop`](bars.md) | `direction`、`height`、`dotsize`、`marker`、`color`、`linecolor`、`linewidth`、`strokecolor`、`strokewidth`、`baselinecolor`、`baselinewidth`、`baselinelength`、`baselinestyle` |
# | [`Dial`](sectors.md) | `angle`、`radius`、`startangle`、`endangle`、`arccolor`、`arcwidth`、`needleratio`、`color`、`linewidth`、`dotsize` |
#en | Glyph | Channels accepted by `encode` |
#en |---|---|
#en | [`Tile`](tiles.md) | `color` |
#en | [`NumberGlyph`](tiles.md) | `text`, `fontsize`, `align`, `color` |
#en | [`Bubble`](markers.md) | `size`, `color`, `strokecolor`, `strokewidth` |
#en | [`Marker`](markers.md) | `size`, `color`, `strokecolor`, `strokewidth`, `marker`, `rotation` |
#en | [`Sector`](sectors.md) | `fraction`, `radius`, `startangle`, `clockwise`, `color`, `strokecolor`, `strokewidth` |
#en | [`Bar`](bars.md) | `direction`, `height`, `width`, `color`, `strokecolor`, `strokewidth`, `baselinecolor`, `baselinewidth`, `baselinelength`, `baselinestyle` |
#en | [`Lollipop`](bars.md) | `direction`, `height`, `dotsize`, `marker`, `color`, `linecolor`, `linewidth`, `strokecolor`, `strokewidth`, `baselinecolor`, `baselinewidth`, `baselinelength`, `baselinestyle` |
#en | [`Dial`](sectors.md) | `angle`, `radius`, `startangle`, `endangle`, `arccolor`, `arcwidth`, `needleratio`, `color`, `linewidth`, `dotsize` |
#
# 自定义图元使用函数分号后的关键字。例如[水滴 `stamp!`](custom_glyphs.md) 接受 `height`、`color` 和 `outline`。还可以用[一个函数算出三个角度](../../cases/custom/mappings.md)。
#en Custom glyphs use the keywords after the semicolon in the function signature. The [`stamp!` drop](custom_glyphs.md) takes `height`, `color` and `outline`. You can also [compute three angles in one function](../../cases/custom/mappings.md).
#
# ## 掩膜与统计范围
#en ## Masks and statistical scope
#
# 给气泡固定直径，只让计数控制填色。先隐藏零订单，再从统计样本中排除零。观察计数 3 的色板位置。
#en Fix the diameter and map only the fill. Hide zero orders first, then exclude zeros from the statistical sample. Watch the palette position of the count 3.

Makie.update!(orders; encode=(color=:value => Scale(),))
@assert length(orders.encoded[].cells) == 6 && orders.encoded[].colors[end] ≈ 0.5 # hide
Makie.update!(orders; mask=Nonzero(:value))
@assert length(orders.encoded[].cells) == 5 && orders.encoded[].colors[end] ≈ 0.5 # hide
nonzero_counts = Source(:value; scope=:nonzero)
Makie.update!(orders; encode=(color=nonzero_counts => Scale(),))
@assert length(orders.encoded[].cells) == 5 && orders.encoded[].colors[end] ≈ 0.4 # hide
nothing # hide

# | 操作 | 选中格数 | 自动输入域 | 3 的色板位置 |
# |---|---:|---|---|
# | 全表着色 | 6 | 0 到 6 | 0.5 |
# | 只改 `mask` | 5 | 0 到 6 | 0.5 |
# | 再改 `scope` | 5 | 1 到 6 | (3 − 1) / (6 − 1) = 0.4 |
#en | Change | Cells | Automatic domain | Palette position of 3 |
#en |---|---:|---|---|
#en | Color all cells | 6 | 0 to 6 | 0.5 |
#en | Change only `mask` | 5 | 0 to 6 | 0.5 |
#en | Then change `scope` | 5 | 1 to 6 | (3 − 1) / (6 − 1) = 0.4 |
#
# ## 案例 · 班车人数与晚点时间
#en ## Passenger counts and delays
#
# 同一班车可以同时看载客量和晚点时间。用面积表示人数，用颜色表示晚点分钟数，再标出接近满载的班次。每个视觉参数都是一个通道，`encode` 指定这些通道怎样取值。
#en Show passenger counts and delays for the same departures. Map counts to area and minutes late to color, then flag departures near capacity. Each visual parameter is a channel. `encode` specifies where its value comes from.
#
# ## 常量、命名矩阵和单元格函数
#en ## Constants, named matrices and cell functions
#
# 模拟 8 条线路各 12 个整点班次。`:value` 和 `:delay` 每格各有一个数，`capacity` 每条线路只有一个数。`c.value` 是 `c.data.value` 的简写。
#en Simulate 12 hourly departures on each of 8 routes. `:value` and `:delay` have one entry per cell. `capacity` has one entry per route. `c.value` is shorthand for `c.data.value`.

using Random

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
