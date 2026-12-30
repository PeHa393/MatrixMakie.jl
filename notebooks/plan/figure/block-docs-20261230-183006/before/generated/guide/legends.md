---
---



# 图例与颜色条 {#图例与颜色条}

每个图例都来自一个图层。同一层可以用颜色条解释连续数值，再用图元图例说明大小或形状。想让样本同时展示大小和颜色，可以给出原始数据，让图层按主图的规则画出样本。

下面四张图可以直接点开。每篇都使用模拟数据，能在[快速上手](../start/first_heatmap.md)的环境中独立运行。

已经选好图元？到[图例预设](legend_presets.md)按图元查找简写，或直接看[怎样画 16 个圆只标 6 个数](legend_presets/bubbles.md)。
<div class="start-plots glyph-plots">
  <a href="./legends/placement.html"><img src="./legends/comparison.png" alt="访客数看面积，版本差异看填色，红圈另作说明">选择与放置图例</a>
  <a href="./legends/colorbars.html"><img src="./legends/ports.png" alt="用横向和纵向颜色条分别解释港口货运量与等待时间">连续颜色条</a>
  <a href="./legends/channels.html"><img src="./legends/modes.png" alt="用形状区分运输方式，用三档尺寸区分包裹量">单通道图元图例</a>
  <a href="./legends/samples.html"><img src="./legends/shifts.png" alt="同时看候车时间的变化和记录数，两组图例各固定一个变量">多通道与自定义图元图例</a>
</div>


## 给第一张图加上单位 {#给第一张图加上单位}

对比 8 个自行车站逐月的骑行量同比变化。表中存的是百分数，`-10` 表示比去年同月少一成。把零放在色板中点，再给颜色条加百分号，读者就能区分增长和下降。

```julia
using CairoMakie, MatrixMakie, Random

rng = Xoshiro(44)
stations = split("Market Library Campus Harbor Central Park Lake Museum")
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
trend = [-12, -8, -4, -2, 3, 7, 9, 12]
change = clamp.(round.(Int, trend .+ 6 .* randn(rng, 8, 12)), -20, 20)
D = MatrixData(change; rownames=stations, colnames=months)
fig, ax, p = matrixplot(D; encode=(color=:value => Scale(domain=(-20, 20)),),
    colormap=[:darkorange3, :ivory, :teal], gridvisible=true, gridcolor=:white,
    legend=(title="Rides vs. last year", values=-20:10:20,
            labels=["−20%", "−10%", "0%", "+10%", "+20%"]),
    axis=(xaxisposition=:top,), figure=(size=(810, 455),))
fig
```



![八个自行车站的月度骑行量同比变化，橙色表示下降，青色表示增长，颜色条以零为中心](rides.png)


`matrixplot` 把 `legend` 声明的颜色条放在图层 `p` 右侧的 `fig[1, 2]`。`values` 给出刻度值，`labels` 只改显示文字。例如，数值 `10` 仍在原来的位置，标签显示为 `+10%`。

想自己选位置，可以省略上面的 `legend`，建图后用 `matrixlegend(fig[2, 1], p; vertical=false)` 在图下方添加横向颜色条。要保留百分号和标题，把同样的 `values`、`labels` 和 `title` 传给它。
