---
---



# 柱形与棒棒糖 {#柱形与棒棒糖}

8 个配送中心的月度收支以托盘计。入库多于出库时库存增加，记为正值。两者相等时为零。先画柱形看增减，再用棒棒糖突出端点。

## 从格心出发的有符号高度 {#从格心出发的有符号高度}

模拟入库和出库记录。用最大绝对差作为两侧共同上限，保证 `0` 总是映射到格心。蓝色为净入库，橙色为净出库。

```julia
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
```



![蓝柱从格心向上，橙柱向下，第一行三月只剩零线](bars.png)


`Bar()` 默认 `direction=:y`。上图最大柱长占格高的 40%，柱宽占格宽的 54%。`height` 可以为负，`width` 必须非负。高度或宽度为零时不画柱身，零线仍可见。用 `strokecolor` 和 `strokewidth` 给柱身加边。

## 换向时哪些单位跟着改变 {#换向时哪些单位跟着改变}

把 `direction` 设为 `:x`，正值向右。`height` 仍表示从零线到端点的距离，`width` 表示垂直于这个方向的粗细。纯数值随方向换算，显式写出的 `px`、`cw` 和 `ch` 保持各自的含义。

| `direction` | `height` | `width` / `baselinelength` |
|:----------- |:-------- |:-------------------------- |
| `:y`        | `ch`     | `cw`                       |
| `:x`        | `cw`     | `ch`                       |


```julia
Makie.update!(p; style=(glyph=(direction=:x, baselinestyle=:dash),))
fig
```



![同一批净流量改为水平柱，正值向右，零线改为竖直虚线](horizontal.png)


## 区分零线、棒和端点 {#区分零线、棒和端点}

`Lollipop` 可以复用高度和颜色规则。棒的 `linecolor` 默认跟随端点颜色。这里固定成灰色，用菱形标净出库，用圆点标其余月份。零值没有棒，仍会在格心画端点。

```julia
fig2, ax2, q = matrixplot(D; glyph=Lollipop(),
    encode=(height=height, color=ink, direction=:x,
            marker=c -> c.value < 0 ? :diamond : :circle, dotsize=0.17cs),
    style=(glyph=(linecolor=:slategray, linewidth=2, baselinecolor=:gray60,
                  baselinelength=0.55, baselinewidth=1, baselinestyle=:dash),),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(810, 475),))
fig2
```



![水平实棒连接零线与端点，橙色菱形在左侧，蓝色圆点在右侧](lollipops.png)


`baselinestyle` 支持 `:solid` 和 `:dash`，只影响零线。设 `baselinewidth=0` 隐藏零线，设 `linewidth=0` 隐藏棒。端点尺寸默认按短边换算，显式写 `dotsize=8px` 则在缩放时保持直径。

API 速查　[`Bar`](/api#MatrixMakie.Bar) · [`Lollipop`](/api#MatrixMakie.Lollipop) · [`Scale`](/api#MatrixMakie.Scale) · [`Levels`](/api#MatrixMakie.Levels)
