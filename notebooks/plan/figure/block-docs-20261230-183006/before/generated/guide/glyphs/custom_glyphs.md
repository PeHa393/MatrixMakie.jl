---
---



# 自定义图元 {#自定义图元}

一个格子里既要看月降水量的中位数，又要看年际波动，可以把区间、圆点和文字组合成一个图元。再画一张水滴图，只比较典型降水量。

## 准备每格的统计量 {#准备每格的统计量}

模拟 8 个雨量站、12 个月、20 年的降水量，单位为毫米。沿第三维求四分位数，得到三张同尺寸的矩阵。`value` 放中位数，`low` 和 `high` 放第 25、75 百分位数。

```julia
using CairoMakie, MatrixMakie, Random, Statistics

rng = Xoshiro(71)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
season = [22, 27, 40, 65, 88, 130, 165, 154, 108, 69, 45, 28]
rain = [season[j] * (0.55 + 0.08i) * exp(0.32 * randn(rng))
        for i in 1:8, j in 1:12, year in 1:20]
rainfall(q) = [quantile(rain[i, j, :], q) for i in 1:8, j in 1:12]
lo, mid, hi = rainfall.((0.25, 0.5, 0.75))
@assert all(lo .<= mid .<= hi)
D = MatrixData((value=mid, low=lo, high=hi);
    rownames=string.("G", 1:8), colnames=months);
```


## 用 pen 组合面、线、点和文字 {#用-pen-组合面、线、点和文字}

图元函数的第一个位置参数是当前格子的 `pen`。`encode` 给出的字段成为关键字参数。把统计和单位换算分开，函数只需把三个已归一化的位置画出来。每个位置都按当前格宽计算。

```julia
function interval!(pen; low, center, high, label, color=:steelblue4)
    w = MatrixMakie.resolve(0.8cw, pen)
    x(t) = (t - 0.5) * w
    a, b, m = x(low), x(high), x(center)
    Makie.poly!(pen, [(a, 0.04ch), (b, 0.04ch), (b, 0.26ch), (a, 0.26ch)];
                color=:lightblue)
    Makie.lines!(pen, [(-w/2, 0.15ch), (w/2, 0.15ch)]; color=:gray75, linewidth=0.018cs)
    Makie.linesegments!(pen, [(a, 0.04ch), (a, 0.26ch), (b, 0.04ch), (b, 0.26ch)];
                        color, linewidth=0.026cs)
    Makie.scatter!(pen, m, 0.15ch; markersize=0.14cs, color)
    Makie.text!(pen, 0, -0.19ch; text=label, fontsize=0.20cs, color)
end
```


所有端点共用 `0` 到全表最大上四分位数的范围。各自估计范围会让相同毫米数落在不同位置。浅蓝色带覆盖中间 50% 的观测区间，圆点和下方的整数都表示中位数。

```julia
mm = Scale(domain=(0, maximum(hi)))
fig, ax, p = matrixplot(D; glyph=interval!,
    encode=(low=:low => mm, center=:value => mm, high=:high => mm,
            label=c -> string(round(Int, c.value))),
    gridvisible=true, gridcolor=:gray87, axis=(xaxisposition=:top,),
    figure=(size=(930, 520),))
fig
```



![每格的短横线共用毫米范围，蓝带表示四分位区间，点和数字表示中位数](interval.png)


### 放大一个格子看映射 {#放大一个格子看映射}

用 `limits!(ax, cellrect(p, 6, 6))` 放大全览图第 6 行、第 6 列，看看 G6 站六月的降水量。箭头旁的第一行是绘图命令，第二行标出它用到的参数。线宽、点径和字号都用 `cs` 表示，放大时会随格子的短边一起变大。


![G6 站六月的单格放大图。灰线标出全表量程，浅蓝带和两条竖线标出四分位区间，蓝点和下方的 138 分别表示中位数的位置和取整读数](interval_detail.png)


灰线长 `w = 0.8cw`，左端是 0，右端是全表最大的上四分位数，约 250.2 mm。`mm` 把每个读数换成它在灰线上的位置比例 `t`。`x(t) = (t - 0.5) * w` 再把这个比例换成相对于格心的水平偏移。

| 数据源                                 | `encode` 传给图元的参数             | `pen` 在格内画什么                                         |
|:----------------------------------- |:---------------------------- |:---------------------------------------------------- |
| `:low` 和 `:high`，约 103.2 和 206.7 mm | `low ≈ 0.412`、`high ≈ 0.826` | `poly!` 填充 `a` 到 `b` 之间的区域，`linesegments!` 在两端各画一条竖线 |
| `:value`，约 137.8 mm                 | `center ≈ 0.551`             | `scatter!` 在 `m ≈ 0.051w` 处画圆点，略偏格心右侧                |
| 同一个 `c.value`                       | `label = "138"`              | `text!` 将原始读数取整后的字符串画在下方，水平位置固定为 `0`                 |


`pen` 接收的是单格局部命令，MatrixMakie 会把兼容的命令合批绘制。用 `lines!` 连续连点，`linesegments!` 每两个端点画一段。直接传入的坐标数字按逻辑像素解释，混合单位见[局部坐标与尺寸](units.md)。图元可能在缩放时重新调用，避免在里面改数据或新建 Axis。

## 用贝塞尔路径画水滴 {#用贝塞尔路径画水滴}

先定义一个以格心为原点的轮廓。`MoveTo` 定起点，`CurveTo` 给出两个控制点和终点，填充用的路径要以 `ClosePath` 闭合。每条路径只支持单个不自交、无孔的轮廓。把路径留在函数外，各格只改变比例和颜色。

```julia
drop = Makie.BezierPath([
    Makie.MoveTo(0, 0.5),
    Makie.CurveTo(-0.08, 0.26, -0.38, 0.10, -0.38, -0.15),
    Makie.CurveTo(-0.38, -0.61, 0.38, -0.61, 0.38, -0.15),
    Makie.CurveTo(0.38, 0.10, 0.08, 0.26, 0, 0.5),
    Makie.ClosePath()
])

function droplet!(pen; height, color)
    scale = height * cs
    Makie.poly!(pen, drop; scale, color)
    Makie.lines!(pen, drop; scale, color=:steelblue4, linewidth=0.8px)
end

ceiling_mm = 50 * ceil(Int, maximum(mid) / 50)
fig2, ax2, q = matrixplot(D; glyph=droplet!, pathmode=:auto,
    encode=(height=:value => Scale(sqrt; domain=(0, ceiling_mm), range=(0, 0.84)),
            color=:value => Scale(domain=(0, ceiling_mm))),
    colormap=[:lightcyan, :deepskyblue3, :midnightblue],
    legend=(values=0:50:ceiling_mm, title="mm"),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(880, 490),))
fig2
```


## 选择路径模式并导出矢量图 {#选择路径模式并导出矢量图}

| `pathmode` | 何时使用                                   |
|:---------- |:-------------------------------------- |
| `:auto`    | 默认。Cairo 保留原始曲线，GL 按路径和后端能力选择标记或几何近似   |
| `:flatten` | 需要折线近似时，按当前显示尺寸细分曲线                    |
| `:path`    | 要求后端支持原生路径。GL 不支持原生路径描边，此时用 CairoMakie |


局部 `poly!` 或 `lines!` 上的 `pathmode` 优先于图层设置。这里用 CairoMakie 保留水滴轮廓，保存到当前目录。放大 SVG 可以检查边缘。

```julia
Makie.update!(q; pathmode=:path)
save("rainfall.svg", fig2)
```



![导出的 SVG 中，水滴面积与中位降水量成正比，雨季水滴更大、颜色更深](rainfall.svg)


API 速查　[`MatrixMakie.resolve`](/api#MatrixMakie.resolve-Tuple{MatrixMakie.LocalLength,%20Any}) · [`cw`](/api#MatrixMakie.cw) · [`ch`](/api#MatrixMakie.ch) · [`cs`](/api#MatrixMakie.cs) · [`px`](/api#MatrixMakie.px)
