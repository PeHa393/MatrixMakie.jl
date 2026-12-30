---
---



# 气泡与标记 {#气泡与标记}

同一批风速观测有两种读法。用气泡比较大风小时数，用三角标记表示气流去向和平均风速。两张图使用同一套站点和月份，便于对照。

## 用面积比较小时数 {#用面积比较小时数}

模拟 8 个风站 12 个月的摘要。`hours` 是风速达到 10 m/s 的小时数，`speed` 是月平均风速，`bearing` 是气流吹向的方位角，从正北开始顺时针计量。

```julia
using CairoMakie, MatrixMakie, Random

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
```



![大风小时数越多气泡面积越大，右侧给出二十五、一百和四百小时的参照](bubbles.png)


`Bubble.size` 控制直径，纯数值按格子显示短边 `cs` 换算。100 小时是 25 小时的 4 倍，所以上图直径为 2 倍。若要让直径本身与小时数成正比，去掉 `sqrt`。只有格子显示短边一致时才能直接跨格比较面积。

## 用形状、宽高和旋转表示风向 {#用形状、宽高和旋转表示风向}

`Marker(:utriangle)` 初始朝上。对这个标记，朝北是 `0`，朝东要顺时针转四分之一圈，所以旋转角用负的弧度。若原始数据记录风的来向，要先将方位角加 180° 再表示去向。

```julia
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
```



![每个细长三角的尖端表示气流去向，颜色越深表示平均风速越高](wind.png)


标量 `size` 同时给出两个方向的尺寸。二元组按旋转前的宽、高排列。写成 `(0.46cw, 0.72ch)` 会随格子宽高分别伸缩，使用两个 `cs` 则保持形状比例。描边也占显示空间，旋转后要为尖端和轮廓留白。

`Marker` 也接受字符和其他 Makie 标记，如 `Marker('*')`、`Marker(:diamond)`。如果每格形状由类别决定，用 `encode.marker` 覆盖构造时的形状，见[分类尺度](scales.md)。`Bubble` 始终为圆形。

API 速查　[`Bubble`](/api#MatrixMakie.Bubble) · [`Marker`](/api#MatrixMakie.Marker) · [`cs`](/api#MatrixMakie.cs) · [`cw`](/api#MatrixMakie.cw) · [`ch`](/api#MatrixMakie.ch)
