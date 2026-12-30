---
---



# 扇形与仪表盘 {#扇形与仪表盘}

比较 8 个共享单车站在 12 个时点的在架比例。扇形直接展示还有多少车，仪表盘则便于判断读数靠近空站还是满站。两图都固定 0 到 1 的尺度。

## 让扇形面积表示比例 {#让扇形面积表示比例}

模拟四个住宅区站点和四个办公区站点。早高峰时两组车流方向相反。第一站前四个时点刻意放入满站、半满、四分之一和空站，便于核对方向。

```julia
using CairoMakie, MatrixMakie, Random

rng = Xoshiro(18)
cap = [32, 28, 40, 36, 24, 48, 32, 40]
home = [0.89, 0.76, 0.54, 0.21, 0.14, 0.29, 0.3, 0.35, 0.31, 0.4, 0.55, 0.7]
profile = [repeat(home', 4, 1); repeat((1 .- home)', 4, 1)]
bikes = round.(Int, cap .* clamp.(profile .+ 0.09 .* randn(rng, 8, 12), 0, 1))
bikes[1, 1:4] = [32, 16, 8, 0]
area = repeat(["Home", "Work"], inner=4)
D = MatrixData(bikes; rowdata=(capacity=cap,),
    rownames=area .* string.(repeat(1:4, 2)), colnames=string.(6:17, ":00"))
L = MatrixLayout(D; rowgroups=area, rowgap=0.3)
stock = Source(c -> c.value / c.rowdata.capacity)
status = stock => Bins([0.2, 0.8], [:darkorange3, :teal, :steelblue4])
fig, ax, p = matrixplot(D; layout=L, glyph=Sector(),
    encode=(fraction=stock => Scale(domain=(0, 1)), color=status,
            radius=0.38cs, startangle=π/2, clockwise=true),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(890, 475),))
@assert [stock(cellat(p, cellcenter(p, 1, j))) for j in 1:4] == [1, 0.5, 0.25, 0]
fig
```



![从十二点方向顺时针填充，第一站依次出现满圆、半圆、四分之一圆和空圈](sectors.png)


`fraction` 必须在 `[0, 1]` 内。默认从十二点方向顺时针填充，`0` 只画轮廓，`1` 画满圆。轮廓默认跟随填色，设 `strokewidth=0` 可隐藏。橙色表示不足 20%，深蓝色表示至少 80%。保持半径相同，才适合用面积比较比例。

把起点改到正右方，逆时针填充。此时四分之一圆位于右上角。更新 `encode` 时要带上仍在使用的通道。

```julia
Makie.update!(p; encode=(fraction=stock => Scale(domain=(0, 1)), color=status,
    radius=0.38cs, startangle=0, clockwise=false, strokecolor=:slategray))
fig
```



![改为从三点方向逆时针填充，第一行第三格的四分之一圆指向右上](sector_turn.png)


## 分开设置圆弧和指针 {#分开设置圆弧和指针}

角度以弧度表示，从正 x 轴逆时针增加。`Dial` 的 `startangle` 和 `endangle` 决定圆弧，`angle` 单独决定指针方向。把 `[0, 1]` 映射到 `(π, 0)`，空站指左，半满朝上，满站指右。

```julia
angle_rule = stock => Scale(domain=(0, 1), range=(π, 0))
fig2, ax2, q = matrixplot(D; layout=L, glyph=Dial(),
    encode=(angle=angle_rule, color=status),
    style=(glyph=(startangle=0, endangle=π, radius=0.4cs, needleratio=0.9,
                  arccolor=:gray70, arcwidth=2, linewidth=2.5, dotsize=0.10cs),),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(890, 475),))
fig2
```



![仪表盘以左端表示空站，右端表示满站，住宅区与办公区的早高峰趋势相反](dials.png)


指针长度是 `radius × needleratio`。`color` 同时控制指针和中心点，`arccolor` 单独控制圆弧。把 `arcwidth`、`linewidth` 或 `dotsize` 设为零，可以分别隐藏圆弧、指针或中心点。改变弧长后，记得同步调整指针的输出范围。

API 速查　[`Sector`](/api#MatrixMakie.Sector) · [`Dial`](/api#MatrixMakie.Dial) · [`Bins`](/api#MatrixMakie.Bins) · [`Scale`](/api#MatrixMakie.Scale)
