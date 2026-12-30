# # 选择与放置图例
#en # Choosing and placing legends
#
# 一张气泡图里，大圆、深色和红圈可以回答三个不同的问题。先决定每个图例解释哪一层、哪一个通道，再安排它在图中的位置。
#en A large circle, a deep fill and a red rim can answer three different questions. Identify the layer and channel behind each key before placing it.
#
# ## 建图时把图例放在右侧
#en ## Add legends on the right when creating the plot
#
# 用 8 个流量来源、12 个月的模拟 A/B 测试汇总表比较两个页面的转化表现。每格的 `n` 是两版访客总数，`value` 是 B 相对 A 的对数优势比 `log₂(OR)`。每版的转化胜算等于转化人数除以未转化人数。对数优势比为零表示两版胜算相同，正值偏向 B，负值偏向 A。`q` 模拟上游分析给出的多重检验校正结果，下面只用它标出需要关注的格子。
#en Compare two landing pages across 8 traffic sources and 12 months of simulated A/B summaries. Each cell contains the combined visitor count `n`, the log odds ratio `value` for B relative to A, and a simulated adjusted value `q` supplied by an upstream analysis. Odds are the number of conversions divided by the number of nonconversions. A zero log odds ratio means both versions have the same odds. Positive values favor B and negative values favor A.
#
# 为了能在图中核对读数，给 Email 的四月留一个已知样本。下面的数值都是为绘图构造的，代码不做统计检验。
#en Assign a known result to Email in April so we can check it in the plot. All numbers are illustrative. The example performs no statistical tests.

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
save("automatic.png", fig); # hide

# ![按月比较八个流量来源，默认填色条和访客数气泡图例依次排在矩阵右侧](automatic.png)
#en ![Eight traffic sources by month, with an automatic fill colorbar and a visitor count legend on the right.](../../../../generated/guide/legends/automatic.png)
#
# `matrixplot` 默认不加图例。这里 `legend` 元组的两项都解释气泡层 `p`。`Makie.automatic` 在 `fig[1, 2]` 放一条填色条，`counts` 在 `fig[1, 3]` 放五个气泡。只想保留气泡图例时，写 `legend=counts` 即可。
#en By default, `matrixplot` adds no legend. Both entries in the `legend` tuple describe layer `p`. `Makie.automatic` puts a fill colorbar in `fig[1, 2]` and `counts` puts five bubbles in `fig[1, 3]`. Use `legend=counts` for the bubble key alone.
#
# 在 `legend` 配置中，同时给出 `source=:n` 和 `values`、省略 `channel` 和 `preset`，就会把访客数送入整层映射。`fixed=(value=0,)` 把另一项输入固定在色板中点，五个气泡就只有大小不同。
#en In a `legend` configuration, supplying `source=:n` and `values` without a `channel` or `preset` runs each count through the full layer mapping. `fixed=(value=0,)` holds the other input at the palette midpoint, so only size varies.
#
# ## 把大小、填色和红圈分开解释
#en ## Separate size, fill and red outlines
#
# 复用同一个 `Layer`，把每格设为 52 × 52 个逻辑像素。主层 `base` 画气泡，叠加层 `rings` 只给 `q < 0.01` 的格子加红圈。两层的直径使用同一条换算规则，圆心和外圈才能对齐。
#en Reuse the same `Layer` with 52 × 52 logical pixels per cell. The base layer draws the bubbles. The `rings` overlay adds red rims only where `q < 0.01`. Both layers use the same diameter rule to keep the outlines on the bubbles.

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
@assert count(<(0.01), q) == 3 # hide
@assert first(bar.ticks[]) ≈ 0:0.25:1 # hide
@assert sizes.entries[4].params.size ≈ only(outline.entries).params.size # hide
fig2
save("comparison.png", fig2); # hide

# ![气泡面积表示访客数，底部颜色条左端偏向 A、右端偏向 B，三个红圈标出 q 小于 0.01 的格子](comparison.png)
#en ![Area shows visitors, the bottom scale runs from favoring A to favoring B, and three red rims mark adjusted values below 0.01.](../../../../generated/guide/legends/comparison.png)
#
# | 图例位置 | 所属图层 | 读图方法 |
# |:---|:---|:---|
# | `fig2[1, 2]` | `base` 的 `:size` | 直径与人数的平方根成正比。`cellsize=side` 使同一人数在图例和矩阵中有相同直径 |
# | `fig2[2, 1]` | `base` 的 `:color` | `vertical=false` 把连续颜色条平放，零落在中间 |
# | `fig2[2, 2]` | `rings` 的原值样本 | 用 500 人的大小示范红圈。红圈的判定来自这一层的 `mask`，标签由我们写明 |
#en | Position | Owning layer | How to read it |
#en |:---|:---|:---|
#en | `fig2[1, 2]` | `:size` on `base` | Diameter follows the square root of count. `cellsize=side` makes equal counts equally large in the key and matrix |
#en | `fig2[2, 1]` | `:color` on `base` | `vertical=false` lays the continuous bar horizontally with zero at its midpoint |
#en | `fig2[2, 2]` | Raw sample on `rings` | A count of 500 illustrates a red rim. The layer mask determines which cells get one, and we supply its label |
#
# **读一个格子。** Email 四月的圆和 500 人的样本一样大，蓝色对应 `+1`，即 B 的转化胜算是 A 的两倍。`q = 0.006` 让这一格多了一圈红边。只想改红圈的条件时，也要同步修改手写的标签。
#en **Read one cell.** The April bubble for Email matches the 500-visitor sample. Its blue fill corresponds to `+1`, so the odds of conversion for B are twice those for A. Its `q = 0.006` adds the rim. Update the manual label if you change the threshold.
#
# ```@setup placement
# let
#     detail = Figure(size=(790, 300), figure_padding=0)
#     a = Axis(detail[1, 1]; limits=(3, 3 + 790/300, 6, 7))
#     hidedecorations!(a)
#     hidespines!(a)
#     one = matrixplot!(a, D, bubbles; mask=Where(c -> c.i == 2 && c.j == 4))
#     matrixplot!(one, overlay)
#     x, y = cellcenter(one, 2, 4)
#     radius = sizes.entries[4].params.size / 2
#     bracket!(a, x-radius, y-0.31, x+radius, y-0.31; orientation=:down,
#              text="n = 500", font=:bold, fontsize=23, linewidth=2.5)
#     starts = [Point2f(4.18, y+t) for t in (0.30, 0.0, -0.30)]
#     tips = [Point2f(x+0.245, y+0.18), Point2f(x+0.05, y), Point2f(x+0.75radius, y-0.355)]
#     arrows2d!(a, starts, tips; argmode=:endpoint, shaftwidth=2.5, tipwidth=12,
#               tiplength=15, color=[:firebrick3, :steelblue4, :gray20])
#     text!(a, starts; text=["rings   ·   q = 0.006 < 0.01", "color   ·   log₂(OR) = +1", "size   ·   0.82 × √(500 / 1000) × cs"],
#           align=(:left, :center), offset=(12, 0), font=:bold, fontsize=23,
#           color=[:firebrick3, :steelblue4, :gray20])
#     save("read_bubble.png", detail)
#     deletematrix!(one)
# end
# ```
#
# ![Email 四月的单个气泡。箭头分别指向由 q 决定的红边、表示对数优势比的填色和表示访客数的直径](read_bubble.png)
#en ![Email in April. Arrows link the q threshold to the red rim, log odds ratio to the fill, and visitor count to the diameter.](../../../../generated/guide/legends/read_bubble.png)
#
# ## 选择图层、通道和数据源
#en ## Choose the layer, channel and source
#
# `matrixlegend(position, p; ...)` 的第二个参数指定图层。上面的 `sizes` 和 `bar` 都来自 `base`，`outline` 来自 `rings`。每个图元图例有独立的 Axis，连续颜色用 Makie 的 `Colorbar`。把它们放进 Figure 或嵌套的 `GridLayout`，就能自由组合。
#en The second argument to `matrixlegend(position, p; ...)` selects a layer. Both `sizes` and `bar` belong to `base`, while `outline` belongs to `rings`. Each glyph key has its own Axis. Continuous colors use Makie’s `Colorbar`. Arrange them in a Figure or a nested `GridLayout`.
#
# - `channel` 选择视觉通道。省略时优先检查 `:color`，没有填色规则时还可识别唯一匹配的离散映射。尺寸和描边建议明确写 `:size`、`:strokecolor`。
# - 在独立调用中，关键字 `source=:n` 核对通道的数据来源。`sizes` 只计算 `:size`，填色沿用样式里的浅蓝色。把来源写成 `source=:value` 会报错。
# - 第三个位置参数 `:n` 则让 `matrixlegend` 运行完整映射。这样 `outline` 才能同时得到 500 人对应的直径、透明填色和红色描边。
# - 固定颜色没有连续范围，默认调用可能返回 `nothing`。
#en - `channel` selects a visual channel. If omitted, the package checks `:color` first. Without a fill rule it can also infer a single matching discrete mapping. Specify `:size` or `:strokecolor` for size or stroke.
#en - In a separate call to `matrixlegend`, the keyword `source=:n` checks the channel’s input. The `sizes` key evaluates only `:size` and uses the light blue fill from the style. Specifying `source=:value` here raises an error.
#en - Passing `:n` as the third positional argument runs the full mapping. This gives `outline` the diameter for 500 visitors, a transparent fill and a red stroke.
#en - A constant color has no continuous range, so the default call may return `nothing`.
#
# `fig2[2, 1]` 决定图例放在矩阵下方。`vertical=false` 决定颜色条横放或图元从左向右排列。普通图元默认纵排、文字在右，横排时文字默认在下。[图例预设](../legend_presets.md)默认横排，随层声明仍会放在右侧空列。
#en The position `fig2[2, 1]` puts a legend below the matrix. The option `vertical=false` lays out a colorbar or a row of glyphs from left to right. Ordinary keys default to a column with labels on the right. A row defaults to labels below. [Legend presets](../legend_presets.md) start as rows, even in a column to the right of the matrix.
#
# ## 给已有坐标轴或叠加层指定图例位置
#en ## Place a legend on an existing axis or overlay
#
# 用 `matrixplot!` 在已有 Axis 上绘制或追加图层时，要为图例指定位置。若不需要单独更新 `outline`，可以把上面创建 `rings` 和 `outline` 的两次调用合在一起。返回值仍是红圈图层。
#en When drawing on an existing Axis or adding a layer with `matrixplot!`, specify a position for the legend. If you do not need to update `outline` separately, replace the two calls that create `rings` and `outline` with the call below. It still returns the ring layer.
#
# ```julia
# rings = matrixplot!(base, overlay;
#     legend=(position=fig2[2, 2], source=:n, values=[500],
#             labels=["q < 0.01"], cellsize=side))
# ```
#en ```julia
#en rings = matrixplot!(base, overlay;
#en     legend=(position=fig2[2, 2], source=:n, values=[500],
#en             labels=["q < 0.01"], cellsize=side))
#en ```
#
# 若图元靠默认参数和样式就能画出，`matrixlegend(pos, p; label="Visitors")` 可放一个带文字的符号。随层声明时写 `label="Visitors", legend=pos`，只给 `label` 不占位置。单符号跳过 `encode`，所以这里仍给红圈传入 500 人的原值样本，才能沿用描边和直径映射。
#en If defaults and style suffice to draw a glyph, `matrixlegend(pos, p; label="Visitors")` places a single labeled symbol. At plot creation use `label="Visitors", legend=pos`. A label alone reserves no space. A single symbol skips `encode`, so the red rim above needs the raw count of 500 to reproduce its stroke and diameter.
#
# 要改变样本格尺寸，见[单通道图元图例](channels.md)。要让一个样本同时带上填色、大小和其他参数，见[多通道与自定义图元图例](samples.md)。
#en See [Single-channel glyph legends](channels.md) to change sample cell size and [Multichannel and custom glyph legends](samples.md) to show several parameters in one sample.
#
# API 速查　[`matrixplot`](@ref) · [`matrixplot!`](@ref) · [`matrixlegend`](@ref) · [`GlyphLegend`](@ref)
#en API reference　[`matrixplot`](@ref) · [`matrixplot!`](@ref) · [`matrixlegend`](@ref) · [`GlyphLegend`](@ref)
