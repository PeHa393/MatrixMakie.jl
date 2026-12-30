# # 扇形与仪表盘
#en # Sectors and dials
#
# ## 画半圆和竖直指针
#en ## Draw a semicircle and an upright needle
#
# `fraction=0.5` 填满半个圆。`Dial` 的 `angle` 从正 x 轴逆时针量，单位是弧度，`π/2` 指向正上方。两种图元的纯数值半径都按格子短边换算。
#en `fraction=0.5` fills half a disk. A dial measures `angle` counterclockwise from the positive x-axis in radians, so `π/2` points straight up. Both glyphs measure numeric radii against the short side.

using CairoMakie, MatrixMakie

pair = Figure(size=(460, 190))
left = Axis(pair[1, 1]; title="Sector", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
right = Axis(pair[1, 2]; title="Dial", limits=(0, 1, 0, 1), aspect=AxisAspect(1))
hidedecorations!.((left, right))
matrixplot!(left, [3;;]; glyph=Sector(), encode=(fraction=0.5, radius=0.36, color=:teal))
matrixplot!(right, [3;;]; glyph=Dial(), encode=(angle=π/2, radius=0.36, color=:teal))
pair
save("sectors_pair.png", pair); # hide

# ![半个圆与指向正上方的仪表盘指针](sectors_pair.png)
#en ![A half disk and an upright dial needle](../../../../generated/guide/glyphs/sectors_pair.png)
#
# [查看各图元接受的全部参数](encoding.md)。下面把常量换成逐格取值的规则。
#en [See all parameters by glyph](encoding.md). Next, replace the constants with rules that read each cell.
#
# 比较 8 个共享单车站在 12 个时点的在架比例。扇形直接展示还有多少车，仪表盘则便于判断读数靠近空站还是满站。两图都固定 0 到 1 的尺度。
#en Compare the fraction of occupied docks at 8 bike stations over 12 observations. Sectors show how many bikes remain relative to capacity. Dials emphasize whether a station is close to empty or full. Both use a fixed 0 to 1 scale.
#
# ## 让扇形面积表示比例
#en ## Show fractions by sector area
#
# 模拟四个住宅区站点和四个办公区站点。早高峰时两组车流方向相反。第一站前四个时点刻意放入满站、半满、四分之一和空站，便于核对方向。
#en Simulate four residential and four office stations with opposite morning flows. The first four readings at the first station are set to full, half full, one quarter and empty to check orientation.

using Random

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
save("sectors.png", fig); # hide

# ![从十二点方向顺时针填充，第一站依次出现满圆、半圆、四分之一圆和空圈](sectors.png)
#en ![Clockwise fills from twelve o’clock. The first station starts full, half full, quarter full and empty.](../../../../generated/guide/glyphs/sectors.png)
#
# `fraction` 必须在 `[0, 1]` 内。默认从十二点方向顺时针填充，`0` 只画轮廓，`1` 画满圆。轮廓默认跟随填色，设 `strokewidth=0` 可隐藏。橙色表示不足 20%，深蓝色表示至少 80%。保持半径相同，才适合用面积比较比例。
#en `fraction` must lie in `[0, 1]`. By default, fill proceeds clockwise from twelve o’clock. Zero leaves an outline and one fills the disk. The outline follows the fill unless overridden. Set `strokewidth=0` to hide it. Orange means under 20% and dark blue means at least 80%. Hold radius constant when comparing proportions by area.
#
# 把起点改到正右方，逆时针填充。此时四分之一圆位于右上角。更新 `encode` 时要带上仍在使用的通道。
#en Start on the right and fill counterclockwise. A quarter disk now occupies the upper right. Include all channels you want to keep when updating `encode`.

Makie.update!(p; encode=(fraction=stock => Scale(domain=(0, 1)), color=status,
    radius=0.38cs, startangle=0, clockwise=false, strokecolor=:slategray))
fig
save("sector_turn.png", fig); # hide

# ![改为从三点方向逆时针填充，第一行第三格的四分之一圆指向右上](sector_turn.png)
#en ![Counterclockwise fills start at three o’clock. The quarter disk in row one points up and right.](../../../../generated/guide/glyphs/sector_turn.png)
#
# ## 分开设置圆弧和指针
#en ## Configure the arc and needle separately
#
# 角度以弧度表示，从正 x 轴逆时针增加。`Dial` 的 `startangle` 和 `endangle` 决定圆弧，`angle` 单独决定指针方向。把 `[0, 1]` 映射到 `(π, 0)`，空站指左，半满朝上，满站指右。
#en Angles increase counterclockwise from positive x in radians. A `Dial` uses `startangle` and `endangle` for its arc and `angle` independently for the needle. Mapping `[0, 1]` to `(π, 0)` points left at empty, up at half full and right at full.

angle_rule = stock => Scale(domain=(0, 1), range=(π, 0))
fig2, ax2, q = matrixplot(D; layout=L, glyph=Dial(),
    encode=(angle=angle_rule, color=status),
    style=(glyph=(startangle=0, endangle=π, radius=0.4cs, needleratio=0.9,
                  arccolor=:gray70, arcwidth=2, linewidth=2.5, dotsize=0.10cs),),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(890, 475),))
fig2
save("dials.png", fig2); # hide

# ![仪表盘以左端表示空站，右端表示满站，住宅区与办公区的早高峰趋势相反](dials.png)
#en ![Dials run from empty on the left to full on the right. Residential and office stations move in opposite directions.](../../../../generated/guide/glyphs/dials.png)
#
# 指针长度是 `radius × needleratio`。`color` 同时控制指针和中心点，`arccolor` 单独控制圆弧。把 `arcwidth`、`linewidth` 或 `dotsize` 设为零，可以分别隐藏圆弧、指针或中心点。改变弧长后，记得同步调整指针的输出范围。
#en Needle length is `radius × needleratio`. `color` controls the needle and pivot, and `arccolor` controls the arc. Set `arcwidth`, `linewidth` or `dotsize` to zero to hide the arc, needle or pivot respectively. When changing the sweep, adjust the needle’s output range as well.
#
# API 速查　[`Sector`](@ref) · [`Dial`](@ref) · [`Bins`](@ref) · [`Scale`](@ref)
#en API reference　[`Sector`](@ref) · [`Dial`](@ref) · [`Bins`](@ref) · [`Scale`](@ref)
