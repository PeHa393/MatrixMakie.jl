---
---



# 从数据到图元参数 {#从数据到图元参数}

同一班车可以同时看载客量和晚点时间。用面积表示人数，用颜色表示晚点分钟数，再标出接近满载的班次。每个视觉参数都是一个通道，`encode` 指定这些通道怎样取值。

## 常量、命名矩阵和单元格函数 {#常量、命名矩阵和单元格函数}

模拟 8 条线路各 12 个整点班次。`:value` 和 `:delay` 每格各有一个数，`capacity` 每条线路只有一个数。`c.value` 是 `c.data.value` 的简写。

```julia
using CairoMakie, MatrixMakie, Random

rng = Xoshiro(32)
capacity = [55, 80, 65, 90, 55, 70, 80, 65]
load = [0.42, 0.79, 0.94, 0.74, 0.52, 0.46, 0.63, 0.57, 0.48, 0.62, 0.82, 0.96]
ratio = clamp.(load' .+ 0.10 .* randn(rng, 8, 12), 0, 1)
counts = round.(Int, capacity .* ratio)
delay = max.(0, round.(Int, 14 .* ratio .+ 4 .* randn(rng, 8, 12) .- 6))
D = MatrixData((value=counts, delay=delay); rowdata=(capacity=capacity,),
    rownames=string.("R", 1:8), colnames=string.(6:17, ":00"));
```


`size` 从主矩阵读取人数。`color` 从第二张矩阵读取晚点分钟数。`strokecolor` 是常量。`strokewidth` 直接调用函数，达到座位数的 90% 就画一道深色边。

```julia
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
```



![早晚高峰的气泡较大，深色边框表示载客率至少九成，颜色条以分钟为单位](encoding.png)


`:delay => Scale(...)` 等价于 `Source(:delay) => Scale(...)`。单独的 `color=:teal` 是固定颜色。`color=c -> c.data.delay` 直接返回数值时需要指定 `colorrange`，也不会自动获得上面的分钟刻度。

## 先派生观测值，再映射到通道 {#先派生观测值，再映射到通道}

要比较拥挤程度，把人数除以各自的座位数。`Source(occupancy)` 接收整个单元格，计算结果再交给 `Scale`。这次相同面积表示相同载客率。保留颜色通道，继续用原来的颜色条。

```julia
relative = Source(occupancy) => Scale(sqrt; domain=(0, 1), range=(0, 0.84))
Makie.update!(p; encode=(size=relative, color=late))
```


`Source(:delay, f)` 则只把单个原始值传给 `f`。例如 `Source(:delay, x -> x / 60)` 先把分钟换成小时，输入域也要按小时写。`:value => sqrt` 是 `:value => Scale(sqrt)` 的简写，会同时变换观测值和输入域端点。

## 一次返回整组参数 {#一次返回整组参数}

满载或接近满载时才显示百分数。整组函数返回命名元组，用 `nothing` 跳过该格。返回空元组 `(;)` 则沿用图元默认参数。`mask` 先选格子，随后才执行这里的逐格函数。

```julia
function label_load(c)
    occupancy(c) >= 0.90 || return nothing
    ink = c.data.delay >= 6 ? :white : :midnightblue
    return (text=string(round(Int, 100 * occupancy(c)), "%"), fontsize=12, color=ink)
end
matrixplot!(p; glyph=NumberGlyph(), encode=label_load)
fig
```



![面积改为载客率，接近满载的气泡内标有百分数](occupancy.png)


也可以让一个尺度一次给出全部通道，例如 `encode=:delay => Bins([10], [(size=0.2, color=:gray), (size=0.7, color=:red)])`。内置图元会检查通道名。更新 `encode` 会替换整组规则。

## 用 scope 决定统计样本 {#用-scope-决定统计样本}

`scope` 在准备尺度时筛选原始值，随后才做源变换。它不会删掉图元。只想让晚点班次决定自动范围并只画这些班次，需要分别设置数据源和掩膜。

```julia
late_only = Source(:delay; scope=:nonzero)
fig2, ax2, q = matrixplot(D; glyph=Bubble(), mask=Nonzero(:delay),
    encode=(size=relative, color=late_only => Scale()), colormap=:plasma,
    legend=(title="Delay (min)",),
    gridvisible=true, axis=(xaxisposition=:top,), figure=(size=(890, 485),))
@assert minimum(delay) == 0 && maximum(delay) > 0
fig2
```



![准点班次留白，颜色条从实际发生的最短晚点时间开始](late_only.png)


| `scope`    | 参与统计的原始位置                    |
|:---------- |:---------------------------- |
| `:all`     | 默认值。包含稀疏矩阵的隐式零               |
| `:stored`  | 稀疏矩阵只取已存储项，含显式零。普通稠密矩阵仍取全部位置 |
| `:nonzero` | 排除原始零，包括显式存储的零               |


命名矩阵源跳过缺失和非有限值。上下文源 `Source(f)` 只支持 `:all`，函数可能读到缺失字段，需要自己处理。自动范围可能用到未绘制的格子，源函数应能处理全部候选观测。

API 速查　[`Source`](/api#MatrixMakie.Source) · [`Scale`](/api#MatrixMakie.Scale) · [`Bins`](/api#MatrixMakie.Bins) · [`Nonzero`](/api#MatrixMakie.Nonzero)
