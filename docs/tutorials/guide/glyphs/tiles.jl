# # 色块与文字
#en # Tiles and text
#
# ## 用一个色块托住数字
#en ## Put a label on a tile
#
# `[3;;]` 是只有一个格子的矩阵。`Tile()` 铺满整格，`NumberGlyph()` 默认把文字放在格心。`fontsize` 按逻辑像素计，`text` 直接接收要显示的字符串。
#en `[3;;]` is a one-cell matrix. `Tile()` fills the cell and `NumberGlyph()` centers the label by default. Set `fontsize` in logical pixels and pass the display string to `text`.

using CairoMakie, MatrixMakie

pair = Figure(size=(460, 190))
left = Axis(pair[1, 1]; title="Tile", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
right = Axis(pair[1, 2]; title="Tile + NumberGlyph", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
hidedecorations!.((left, right))
matrixplot!(left, [3;;]; glyph=Tile(), encode=(color=:teal,))
right_plot = matrixplot!(right, [3;;]; glyph=Tile(), encode=(color=:teal,))
matrixplot!(right_plot; glyph=NumberGlyph(), encode=(text="3", fontsize=30, color=:white))
pair
save("tiles_pair.png", pair); # hide

# ![青色方格，右边一格加上白色数字 3](tiles_pair.png)
#en ![Teal tiles with a white 3 added on the right](../../../../generated/guide/glyphs/tiles_pair.png)
#
# [查看各图元接受的全部参数](encoding.md)。下面把常量换成逐格取值的规则。
#en [See all parameters by glyph](encoding.md). Next, replace the constants with rules that read each cell.
#
# 比较 8 个站点的月均温。先用默认热图看季节变化，再固定温度范围，叠加保留一位小数的温度。这里用模拟数据，列从一月排到十二月。
#en Compare monthly mean temperatures at 8 stations. First inspect seasonality on a default heatmap, then fix the temperature range and overlay readings to one decimal place. The simulated data run from January to December.
#
# ## 默认热图
#en ## Default heatmap

using Random, Printf

rng = Xoshiro(80)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
baseline = [3, 5, 8, 11, 13, 16, 19, 22]
cycle = -11 .* cospi.((0:11) ./ 6)
T = round.(baseline .+ cycle' .+ 1.4 .* randn(rng, 8, 12); digits=1)
T[iszero.(T)] .= 0.0
D = MatrixData(T; rownames=string.("Site ", 1:8), colnames=months)
fig, ax, p = matrixplot(D; legend=(title="°C",),
    axis=(xaxisposition=:top,), figure=(size=(820, 445),))
fig
save("heatmap.png", fig); # hide

# ![默认热图呈现年中升温、年末降温的季节模式](heatmap.png)
#en ![The default heatmap shows warmer temperatures around midyear.](../../../../generated/guide/glyphs/heatmap.png)
#
# 同时省略 `glyph` 和 `encode` 时，数值矩阵默认按 `color=:value => identity` 给整格上色，颜色范围由数据决定。显式写 `glyph=Tile()` 而省略映射，会使用统一默认色。画分类矩阵时，可以把分类值交给 [`Levels`](scales.md)。
#en Omitting both `glyph` and `encode` maps numeric data to full-cell fills with `color=:value => identity` and infers the domain. Specifying `glyph=Tile()` without an encoding gives a uniform default fill. Use [`Levels`](scales.md) for categorical entries.
#
# ## 固定色域，标注温度
#en ## Fix the color domain and label readings
#
# 冷暖色的分界设在 12 °C，输入范围两端距它各 24 °C。`Tile` 覆盖整个格子，跟随非等宽布局和分块。用白色格线分隔相邻读数。再把同一个图层传给 `matrixplot!`，让数字和底色读取同一份温度。
#en Put the midpoint at 12 °C by setting bounds 24 °C on either side. `Tile` covers the cell, including in layouts with variable sizes and block gaps. Use white borders between readings. Pass the layer to `matrixplot!` so the numbers share the same temperature matrix.

fig2, ax2, heat = matrixplot(D; glyph=Tile(),
    encode=(color=:value => Scale(domain=(-12, 36)),),
    colormap=Reverse(:RdBu), gridvisible=true, gridcolor=:white, gridwidth=1.5,
    legend=(values=-12:6:36, title="°C"),
    axis=(xaxisposition=:top,), figure=(size=(880, 465),))
numbers = matrixplot!(heat; glyph=NumberGlyph(),
    encode=(text=c -> @sprintf("%.1f", c.value),
            color=c -> abs(c.value - 12) > 14 ? :white : :midnightblue,
            fontsize=15, align=(:center, :center)))
@assert cellat(numbers, cellcenter(heat, 4, 7)).value == T[4, 7]
fig2
save("tiles.png", fig2); # hide

# ![各站月均温按一位小数标在格心，深色底上用白字，浅色底上用深色字](tiles.png)
#en ![Monthly means at cell centers with white labels on dark fills and dark labels on pale fills.](../../../../generated/guide/glyphs/tiles.png)
#
# `NumberGlyph()` 的 `text` 默认是空字符串。可传数字，也可用 `@sprintf` 保留末尾的零。`fontsize=15` 按逻辑像素解释。`align` 决定文字的哪个位置对准格心，比如 `(:left, :center)` 会把文字左边缘对准格心。标签太长时可调小字号、筛选位置，或用[局部绘图命令](custom_glyphs.md)改变锚点。
#en `NumberGlyph()` defaults to empty text. Pass numbers directly or use `@sprintf` to preserve trailing zeros. `fontsize=15` uses logical pixels. `align` determines which part of the label sits at the cell center. For example, `(:left, :center)` puts the left edge there. For long labels, reduce the font, filter cells or move the anchor with [local drawing commands](custom_glyphs.md).
#
# ## 只标出每站的极值
#en ## Label only station extremes
#
# 只改文字层的掩膜，底色仍覆盖全年。并列极值都会标出。如果换入新温度，需要一起重算函数引用的行统计量。
#en Change the text mask alone to retain full-year fills. Tied extremes all get labels. When replacing temperatures, recompute the row statistics used by the predicate.

bounds = extrema.(eachrow(T))
Makie.update!(numbers; mask=Where(c -> c.value in bounds[c.i]))
fig2
save("extremes.png", fig2); # hide

# ![每个站点只在最冷和最热的月份标注温度](extremes.png)
#en ![Only the coldest and warmest months of each station retain labels.](../../../../generated/guide/glyphs/extremes.png)
#
# API 速查　[`Tile`](@ref) · [`NumberGlyph`](@ref) · [`Where`](@ref) · [`Scale`](@ref)
#en API reference　[`Tile`](@ref) · [`NumberGlyph`](@ref) · [`Where`](@ref) · [`Scale`](@ref)
