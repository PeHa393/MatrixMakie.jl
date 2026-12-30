# # 气泡与标记
#en # Bubbles and markers
#
# ## 固定直径，再换形状
#en ## Set a diameter and change the shape
#
# `Bubble()` 的 `size` 控制直径，`Marker` 还可以换形状和旋转。纯数值大小按格子短边的比例解释，旋转角用弧度。把 `:diamond` 换成[从 SVG 得到的路径](custom_glyphs.md)就能使用自己的轮廓。
#en `size` controls the diameter of a `Bubble()`. A `Marker` also accepts a shape and rotation. Numeric sizes are fractions of the shorter cell side and angles are in radians. Replace `:diamond` with a [path imported from SVG](custom_glyphs.md) to draw your own outline.

using CairoMakie, MatrixMakie

pair = Figure(size=(460, 190))
left = Axis(pair[1, 1]; title="Bubble", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
right = Axis(pair[1, 2]; title="Marker", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
hidedecorations!.((left, right))
matrixplot!(left, [3;;]; glyph=Bubble(), encode=(size=0.6, color=:teal))
matrixplot!(right, [3;;]; glyph=Marker(:diamond), encode=(size=0.6, color=:teal))
pair
save("markers_pair.png", pair); # hide

# ![同样大小参数下的圆和菱形](markers_pair.png)
#en ![A circle and a diamond with the same size setting](../../../../generated/guide/glyphs/markers_pair.png)
#
# [查看各图元接受的全部参数](encoding.md)。下面把常量换成逐格取值的规则。
#en [See all parameters by glyph](encoding.md). Next, replace the constants with rules that read each cell.
#
# 同一批风速观测有两种读法。用气泡比较大风小时数，用三角标记表示气流去向和平均风速。两张图使用同一套站点和月份，便于对照。
#en Read the same wind observations in two ways. Compare hours of strong wind with bubbles, then show the direction of travel and mean speed with triangles. Both views share the same stations and months.
#
# ## 用面积比较小时数
#en ## Compare hours by area
#
# 模拟 8 个风站 12 个月的摘要。`hours` 是风速达到 10 m/s 的小时数，`speed` 是月平均风速，`bearing` 是气流吹向的方位角，从正北开始顺时针计量。
#en Simulate summaries for 8 stations over 12 months. `hours` counts hours at or above 10 m/s. `speed` is mean speed in m/s. `bearing` is the direction the air moves **toward**, measured clockwise from north.

using Random

rng = Xoshiro(91)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
season = cospi.((0:11) ./ 6)
speed = clamp.((3:10) .+ 1.6 .* season' .+ randn(rng, 8, 12), 1, 14)
hours = round.(Int, 650 ./ (1 .+ exp.((10 .- speed) ./ 1.4)))
bearing = mod.(25 .* (1:8) .+ 95 .* season' .+ 20 .* randn(rng, 8, 12), 360)
D = MatrixData((value=hours, speed=speed, bearing=bearing);
    rownames=string.("W", 1:8), colnames=months)

diameter = :value => Scale(sqrt; domain=(0, 650), range=(0, 0.84))
fig, ax, p = matrixplot(D; glyph=Bubble(), mask=Nonzero(:value),
    encode=(size=diameter, color=:steelblue, strokecolor=:midnightblue, strokewidth=0.7),
    legend=(channel=:size, values=[25, 100, 400], title="Hours", cellsize=52),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(875, 470),))
fig
save("bubbles.png", fig); # hide

# ![大风小时数越多气泡面积越大，右侧给出二十五、一百和四百小时的参照](bubbles.png)
#en ![Area grows with windy hours. Samples show 25, 100 and 400 hours.](../../../../generated/guide/glyphs/bubbles.png)
#
# `Bubble.size` 控制直径，纯数值按格子显示短边 `cs` 换算。100 小时是 25 小时的 4 倍，所以上图直径为 2 倍。若要让直径本身与小时数成正比，去掉 `sqrt`。只有格子显示短边一致时才能直接跨格比较面积。
#en The `size` of a `Bubble` sets its diameter. A number is relative to the short side `cs`. At 100 hours the count is four times 25, so the diameter doubles. Omit `sqrt` for diameter proportional to hours. Compare absolute areas directly only when cells have equal short sides.
#
# ## 用形状、宽高和旋转表示风向
#en ## Show direction with shape, dimensions and rotation
#
# `Marker(:utriangle)` 初始朝上。对这个标记，朝北是 `0`，朝东要顺时针转四分之一圈，所以旋转角用负的弧度。若原始数据记录风的来向，要先将方位角加 180° 再表示去向。
#en `Marker(:utriangle)` initially points up. North requires zero rotation and east a clockwise quarter-turn. Convert the bearing to negative radians. If the input describes where wind comes from, add 180° before showing where it travels.

turn(degrees) = -deg2rad(degrees)
@assert turn(90) ≈ -π/2
fig2, ax2, wind = matrixplot(D; glyph=Marker(:utriangle),
    encode=(size=(0.46cs, 0.72cs), rotation=c -> turn(c.data.bearing),
            color=:speed => Scale(domain=(0, 14)),
            strokecolor=:midnightblue, strokewidth=0.8px),
    colormap=[:lightcyan, :teal, :midnightblue], gridvisible=true,
    legend=(channel=:color, source=:speed, values=0:2:14, title="m/s"),
    axis=(xaxisposition=:top,), figure=(size=(875, 470),))
fig2
save("wind.png", fig2); # hide

# ![每个细长三角的尖端表示气流去向，颜色越深表示平均风速越高](wind.png)
#en ![Triangle tips show direction of travel. Darker triangles indicate higher mean speeds.](../../../../generated/guide/glyphs/wind.png)
#
# 标量 `size` 同时给出两个方向的尺寸。二元组按旋转前的宽、高排列。写成 `(0.46cw, 0.72ch)` 会随格子宽高分别伸缩，使用两个 `cs` 则保持形状比例。描边也占显示空间，旋转后要为尖端和轮廓留白。
#en A scalar `size` supplies both dimensions. A pair sets width and height before rotation. `(0.46cw, 0.72ch)` follows each cell dimension independently. Using `cs` for both preserves the proportions. Leave room for the rotated tips and outlines.
#
# `Marker` 也接受字符和其他 Makie 标记，如 `Marker('*')`、`Marker(:diamond)`。如果每格形状由类别决定，用 `encode.marker` 覆盖构造时的形状，见[分类尺度](scales.md)。`Bubble` 始终为圆形。
#en `Marker` also accepts characters and other Makie markers, such as `Marker('*')` and `Marker(:diamond)`. To vary shape by category, override the initial shape through `encode.marker` as in [categorical scales](scales.md). `Bubble` always draws a circle.
#
# API 速查　[`Bubble`](@ref) · [`Marker`](@ref) · [`cs`](@ref) · [`cw`](@ref) · [`ch`](@ref)
#en API reference　[`Bubble`](@ref) · [`Marker`](@ref) · [`cs`](@ref) · [`cw`](@ref) · [`ch`](@ref)
