---
---



# 选择与放置图例 {#选择与放置图例}

一张气泡图里，大圆、深色和红圈可以回答三个不同的问题。先决定每个图例解释哪一层、哪一个通道，再安排它在图中的位置。

## 建图时把图例放在右侧 {#建图时把图例放在右侧}

用 8 个流量来源、12 个月的模拟 A/B 测试汇总表比较两个页面的转化表现。每格的 `n` 是两版访客总数，`value` 是 B 相对 A 的对数优势比 `log₂(OR)`。每版的转化胜算等于转化人数除以未转化人数。对数优势比为零表示两版胜算相同，正值偏向 B，负值偏向 A。`q` 模拟上游分析给出的多重检验校正结果，下面只用它标出需要关注的格子。

为了能在图中核对读数，给 Email 的四月留一个已知样本。下面的数值都是为绘图构造的，代码不做统计检验。

```julia
using CairoMakie, MatrixMakie, Random

rng = Xoshiro(317)
sources = split("Search Email Social Direct Ads Referral Video Partners")
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
n = rand(rng, 50:1000, 8, 12)
effect = round.(clamp.(0.7 .* randn(rng, 8, 12), -2, 2); digits=2)
q = rand(rng, 0.010:0.001:0.85, 8, 12)
n[2, 4], effect[2, 4], q[2, 4] = 500, 1.0, 0.006
n[5, 9], effect[5, 9], q[5, 9] = 850, -1.6, 0.002
n[7, 2], effect[7, 2], q[7, 2] = 720, 1.7, 0.004
D = MatrixData((value=effect, n=n, q=q); rownames=sources, colnames=months)
diameter = :n => Scale(sqrt; domain=(0, 1000), range=(0, 0.82))
bubbles = Layer(Bubble();
    encode=(size=diameter, color=:value => Scale(domain=(-2, 2))),
    style=(glyph=(color=:lightblue, strokecolor=:gray20, strokewidth=1.2px),),
    colormap=["#65589B", "#F7F7F8", "#338BB6"])
counts = (source=:n, values=[50, 100, 250, 500, 1000],
          fixed=(value=0,), title="Visitors")
fig, ax, p = matrixplot(D, bubbles; legend=(Makie.automatic, counts),
    axis=(xaxisposition=:top,), figure=(size=(890, 470),))
fig
```



![按月比较八个流量来源，默认填色条和访客数气泡图例依次排在矩阵右侧](automatic.png)


`matrixplot` 默认不加图例。这里 `legend` 元组的两项都解释气泡层 `p`。`Makie.automatic` 在 `fig[1, 2]` 放一条填色条，`counts` 在 `fig[1, 3]` 放五个气泡。只想保留气泡图例时，写 `legend=counts` 即可。

在 `legend` 配置中，同时给出 `source=:n` 和 `values`、省略 `channel` 和 `preset`，就会把访客数送入整层映射。`fixed=(value=0,)` 把另一项输入固定在色板中点，五个气泡就只有大小不同。

## 把大小、填色和红圈分开解释 {#把大小、填色和红圈分开解释}

复用同一个 `Layer`，把每格设为 52 × 52 个逻辑像素。主层 `base` 画气泡，叠加层 `rings` 只给 `q < 0.01` 的格子加红圈。两层的直径使用同一条换算规则，圆心和外圈才能对齐。

```julia
side = 52
fig2, ax2, base = matrixplot(D, bubbles;
    gridvisible=true, gridcolor=:gray92,
    axis=(width=12side, height=8side, xaxisposition=:top,))
overlay = Layer(Bubble(); mask=Where(c -> c.data.q < 0.01),
    encode=(size=diameter, color=:transparent, strokecolor=:firebrick3, strokewidth=3px))
rings = matrixplot!(base, overlay)

sizes = matrixlegend(fig2[1, 2], base; channel=:size, source=:n,
    values=[50, 100, 250, 500, 1000], labels=["50", "100", "250", "500", "1,000"],
    title="Visitors", cellsize=side)
bar = matrixlegend(fig2[2, 1], base; channel=:color, source=:value,
    vertical=false, values=-2:2, title="A higher   ←   log₂(OR)   →   B higher")
outline = matrixlegend(fig2[2, 2], rings, :n;
    values=[500], labels=["q < 0.01"], cellsize=side)
resize_to_layout!(fig2)
fig2
```



![气泡面积表示访客数，底部颜色条左端偏向 A、右端偏向 B，三个红圈标出 q 小于 0.01 的格子](comparison.png)


| 图例位置         | 所属图层              | 读图方法                                           |
|:------------ |:----------------- |:---------------------------------------------- |
| `fig2[1, 2]` | `base` 的 `:size`  | 直径与人数的平方根成正比。`cellsize=side` 使同一人数在图例和矩阵中有相同直径 |
| `fig2[2, 1]` | `base` 的 `:color` | `vertical=false` 把连续颜色条平放，零落在中间                |
| `fig2[2, 2]` | `rings` 的原值样本     | 用 500 人的大小示范红圈。红圈的判定来自这一层的 `mask`，标签由我们写明      |


**读一个格子。** Email 四月的圆和 500 人的样本一样大，蓝色对应 `+1`，即 B 的转化胜算是 A 的两倍。`q = 0.006` 让这一格多了一圈红边。只想改红圈的条件时，也要同步修改手写的标签。


![Email 四月的单个气泡。箭头分别指向由 q 决定的红边、表示对数优势比的填色和表示访客数的直径](read_bubble.png)


## 选择图层、通道和数据源 {#选择图层、通道和数据源}

`matrixlegend(position, p; ...)` 的第二个参数指定图层。上面的 `sizes` 和 `bar` 都来自 `base`，`outline` 来自 `rings`。每个图元图例有独立的 Axis，连续颜色用 Makie 的 `Colorbar`。把它们放进 Figure 或嵌套的 `GridLayout`，就能自由组合。
- `channel` 选择视觉通道。省略时优先检查 `:color`，没有填色规则时还可识别唯一匹配的离散映射。尺寸和描边建议明确写 `:size`、`:strokecolor`。
    
- 在独立调用中，关键字 `source=:n` 核对通道的数据来源。`sizes` 只计算 `:size`，填色沿用样式里的浅蓝色。把来源写成 `source=:value` 会报错。
    
- 第三个位置参数 `:n` 则让 `matrixlegend` 运行完整映射。这样 `outline` 才能同时得到 500 人对应的直径、透明填色和红色描边。
    
- 固定颜色没有连续范围，默认调用可能返回 `nothing`。
    

`fig2[2, 1]` 决定图例放在矩阵下方。`vertical=false` 决定颜色条横放或图元从左向右排列。普通图元默认纵排、文字在右，横排时文字默认在下。[图例预设](../legend_presets.md)默认横排，随层声明仍会放在右侧空列。

## 给已有坐标轴或叠加层指定图例位置 {#给已有坐标轴或叠加层指定图例位置}

用 `matrixplot!` 在已有 Axis 上绘制或追加图层时，要为图例指定位置。若不需要单独更新 `outline`，可以把上面创建 `rings` 和 `outline` 的两次调用合在一起。返回值仍是红圈图层。

```julia
rings = matrixplot!(base, overlay;
    legend=(position=fig2[2, 2], source=:n, values=[500],
            labels=["q < 0.01"], cellsize=side))
```


若图元靠默认参数和样式就能画出，`matrixlegend(pos, p; label="Visitors")` 可放一个带文字的符号。随层声明时写 `label="Visitors", legend=pos`，只给 `label` 不占位置。单符号跳过 `encode`，所以这里仍给红圈传入 500 人的原值样本，才能沿用描边和直径映射。

要改变样本格尺寸，见[单通道图元图例](channels.md)。要让一个样本同时带上填色、大小和其他参数，见[多通道与自定义图元图例](samples.md)。

API 速查　[`matrixplot`](/api#MatrixMakie.matrixplot) · [`matrixplot!`](/api#MatrixMakie.matrixplot!) · [`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}}) · [`GlyphLegend`](/api#MatrixMakie.GlyphLegend)
