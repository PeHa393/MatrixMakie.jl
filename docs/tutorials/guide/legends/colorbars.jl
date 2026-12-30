# # 连续颜色条
#en # Continuous colorbars
#
# 8 个港口每月各有两个读数，货运量和船舶平均等待时间。货运量相差几十倍，等待时间主要集中在一天以内。先让填色和描边各用一条颜色条，再比较统一量程与逐港口量程。
#en Each of eight ports reports monthly cargo volume and mean vessel waiting time. Volumes span nearly two orders of magnitude, while most waits are under a day. Give fill and stroke their own colorbars, then compare a common range with per-port ranges.
#
# ## 填色用横条，描边用竖条
#en ## Horizontal fill bar and vertical stroke bar
#
# 用模拟的月度吨数作为主矩阵，等待小时数放在 `:wait`。`Source` 先把吨换成千吨，`Scale(log10)` 再按倍数分配颜色。描边使用线性尺度，超过 12 小时的格子用红边标出。
#en Use simulated monthly tonnes as the main matrix and store hours in `:wait`. `Source` converts tonnes to thousands of tonnes. `Scale(log10)` then gives equal color spans to equal ratios. The stroke scale is linear, with red for waits above 12 hours.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(420)
ports = split("Creek Inlet Bay Wharf Cape Delta Strait Harbor")
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
base = [2400, 3800, 6200, 9200, 15500, 28000, 44000, 71000]
season = [0.76, 0.62, 0.85, 0.94, 1.03, 1.17, 1.04, 0.81, 1.05, 1.21, 1.24, 0.95]
tonnes = round.(Int, base .* season' .* (0.90 .+ 0.20 .* rand(rng, 8, 12)))
hours = round.(max.(0, 6 .+ 3 .* randn(rng, 8, 12)); digits=1)
hours[3, 9] = 16.5
D = MatrixData((value=tonnes, wait=hours); rownames=ports, colnames=months)
cargo = Source(:value, t -> t / 1000)
waittime = :wait => Scale(domain=(0, 12), outside=:extend)
fig, ax, p = matrixplot(D; glyph=Marker(:rect),
    encode=(color=cargo => Scale(log10; domain=(1, 100)),
            strokecolor=waittime, strokewidth=3px, size=(0.78cw, 0.72ch)),
    colormap=(color=[:aliceblue, :skyblue3, :midnightblue],
              strokecolor=[:gray85, :goldenrod2, :darkorange3]),
    highclip=(strokecolor=:firebrick3,), axis=(xaxisposition=:top,),
    figure=(size=(900, 540),))
ticks = [1000, 2500, 5000, 10000, 25000, 50000, 100000]
fillbar = matrixlegend(fig[2, 1], p; channel=:color, source=:value,
    vertical=false, title="Cargo (kt)", values=ticks,
    labels=["1", "2.5", "5", "10", "25", "50", "100"])
rimbar = matrixlegend(fig[1, 2], p; channel=:strokecolor, source=:wait,
    title="Wait (h)", values=0:3:12)
@assert first(fillbar.ticks[]) ≈ log10.(ticks ./ 1000) ./ 2 # hide
@assert last(rimbar.ticks[]) == string.(0:3:12) # hide
fig
save("ports.png", fig); # hide

# ![蓝色矩形内部对应下方的货运量对数颜色条。描边对应右侧的等待时间，Bay 港九月等待超过 12 小时](ports.png)
#en ![Blue interiors use the logarithmic cargo bar below. Outlines use the wait time bar on the right. Bay exceeds 12 hours in September.](../../../../generated/guide/legends/ports.png)
#
# 两次调用都传入图层 `p`。`channel` 分别选择填色和描边，`source` 核对各自的数据来源，`values` 指定刻度。如果把 `:value` 写在第三个位置，`matrixlegend` 就会尝试画完整的矩形样本，还需要用 `fixed` 提供等待时间。
#en Both calls use layer `p`. The `channel` selects fill or stroke, `source` checks its input and `values` sets the ticks. Passing `:value` as the third positional argument would request complete rectangle samples, which also need a wait time in `fixed`.
#
# 同一图层可以分别设置 `colormap`、`colorrange`、`lowclip` 和 `highclip`。这里用 `outside=:extend` 让超过上界的数值进入截断色。默认的 `:clamp` 会把它们压到端点色。见[颜色、样式与缺失值](../glyphs/styles.md)。
#en A layer can set `colormap`, `colorrange`, `lowclip` and `highclip` separately for each channel. Here `outside=:extend` lets high values reach the clip color. The default `:clamp` would keep them at the endpoint color. See [Colors, styles and missing values](../glyphs/styles.md).
#
# ## 从原值追到颜色条上的位置
#en ## Trace a raw value to its tick position
#
# 显式 `values` 接收源变换**之前**的数值。`labels` 与它一一对应，单位由你决定。省略 `values` 时，默认刻度根据准备好的尺度生成，此时用的是源变换**之后**的单位。这里自动刻度以千吨计。
#en Explicit `values` are observations **before** the source transform. Supply one label per value in your preferred units. With `values` omitted, automatic ticks come from the prepared scale **after** the source transform. Here the automatic unit is a thousand tonnes.
#
# | `values` 中的吨数 | 经 `cargo` 换成千吨 | `log10` 的结果 | 在横条上的位置 |
# |---:|---:|---:|---:|
# | 1,000 | 1 | 0 | 左端 |
# | 10,000 | 10 | 1 | 正中 |
# | 100,000 | 100 | 2 | 右端 |
#en | Tonnes in `values` | Thousands of tonnes after `cargo` | Result of `log10` | Position |
#en |---:|---:|---:|---:|
#en | 1,000 | 1 | 0 | Left |
#en | 10,000 | 10 | 1 | Center |
#en | 100,000 | 100 | 2 | Right |
#
# `Scale` 的 `domain=(1, 100)` 采用千吨，输出 `range` 默认是 `(0, 1)`。因此 10,000 吨对应的颜色位置是 `0.5`。如果源是读取整个单元格的 `Source(f)`，单个原值不足以还原上下文，使用自动刻度或[真实单元格图例](samples.md)。
#en The scale domain `(1, 100)` uses thousands of tonnes and the default output range is `(0, 1)`. The color position for 10,000 tonnes is therefore `0.5`. A context source `Source(f)` cannot reconstruct a cell from one raw value. Use automatic ticks or a [real-cell legend](samples.md).
#
# ## 反转输出范围
#en ## Reverse the output range
#
# 只反转填色的 `range`。颜色条按新位置排列刻度，标签跟着对应的原值移动。右侧的等待时间仍然向上增加。
#en Reverse only the fill range. The bar sorts ticks by their new positions, keeping each label with its input value. Wait times on the right still increase upward.

reversed = Scale(log10; domain=(1, 100), range=(1, 0))
Makie.update!(p; encode=(color=cargo => reversed, strokecolor=waittime,
                         strokewidth=3px, size=(0.78cw, 0.72ch)))
@assert first(last(fillbar.ticks[])) == "100"
@assert last(last(fillbar.ticks[])) == "1"
fig
save("reversed.png", fig); # hide

# ![反转后横条从左侧的 100 千吨降到右侧的 1 千吨，等待时间的颜色和刻度保持原样](reversed.png)
#en ![The horizontal bar now decreases from 100 to 1 thousand tonnes. Stroke colors and wait time ticks stay unchanged.](../../../../generated/guide/legends/reversed.png)
#
# 颜色条沿用图层的颜色范围和色板。只想交换深浅、仍让数字从左到右增大，可以保持 `range=(0, 1)`，换用反向色板。使用自动输入域时，如果整层都没有有效观测，颜色条会暂时隐藏，有数据后再显示。
#en The bar follows the layer’s color range and palette. To swap light and dark while keeping values increasing to the right, leave `range=(0, 1)` and reverse the palette. With an automatic domain, the bar hides while there are no valid observations and returns when data becomes available.
#
# ## 保留刻度，减少文字
#en ## Keep the ticks and show fewer labels
#
# 对刚才反向的货运量尺度用 `nsamples=4`，在 1 到 100 千吨之间取 1、34、67、100。四个数先经过对数变换，再按位置从左到右排序。上条只标两端，下条隐藏所有刻度文字，两条都保留四根刻度线。
#en Request `nsamples=4` on the reversed cargo scale. The inputs are 1, 34, 67 and 100 thousand tonnes. The logarithm sets their positions, then the bar sorts them left to right. The first bar labels the ends and the second hides every tick label. Both keep all four ticks.

bars = Figure(size=(560, 155))
ends = matrixlegend(bars[1, 1], p; vertical=false, nsamples=4,
    labels=["1 kt", "34 kt", "67 kt", "100 kt"], labelmode=:ends)
bare = matrixlegend(bars[2, 1], p; vertical=false, nsamples=4,
    labelmode=:none, labelposition=:bottom)
@assert last(ends.ticks[]) == ["100 kt", "", "", "1 kt"]
@assert first(ends.ticks[]) ≈ 1 .- log10.([100, 67, 34, 1]) ./ 2 # hide
@assert first(bare.ticks[]) == first(ends.ticks[]) && !bare.ticklabelsvisible[] # hide
bars
save("cargo_ticks.png", bars); # hide

# ![两条反向对数色条，四根刻度线的位置相同，上条左标 100 千吨、右标 1 千吨，下条无文字](cargo_ticks.png)
#en ![Two reversed logarithmic bars share four tick positions. The upper one reads 100 kt at left and 1 kt at right. The lower one has no labels.](../../../../generated/guide/legends/cargo_ticks.png)
#
# 横条可选 `:top` 或 `:bottom`，竖条可选 `:left` 或 `:right`。省略 `labelposition` 且首尾刻度覆盖完整色域时，`:ends` 把文字放在条外两端。只选内部刻度时，文字留在原位。更换取样方式时重新创建颜色条。另见[同层并排放置颜色条与尺寸图例](../legend_presets/bubbles.md)。
#en Choose `:top` or `:bottom` for a horizontal bar and `:left` or `:right` for a vertical bar. With `labelposition` omitted, `:ends` places labels outside the bar when the ticks span its full range. Interior ticks keep their labels in place. Create a new colorbar to change the sampling method. See [a colorbar beside a size key for the same layer](../legend_presets/bubbles.md).
#
# ## 组内相对刻度和指定组的原值
#en ## Relative ticks and raw ticks for one group
#
# 现在只看货运量，把各港的月度峰值当作自己的上限。`by=:row` 使用原始行号分组。右侧标出每一行的相对进度，下面两条分别给出 Creek 和 Harbor 对应的实际吨数。
#en Focus on cargo and use each port’s peak month as its upper bound. `by=:row` groups by original row number. The bar on the right shows relative positions. The two below read out tonnes for Creek and Harbor.

perport = Scale(by=:row, domain=(0, nothing))
fig2, ax2, localplot = matrixplot(D; encode=(color=:value => perport,),
    colormap=[:ivory, :mediumaquamarine, :darkslategray],
    gridvisible=true, gridcolor=:white, axis=(xaxisposition=:top,),
    figure=(size=(860, 575),))
relative = matrixlegend(fig2[1, 2], localplot; title="Share of peak")
for (row, port) in enumerate((1, 8))
    peak = maximum(tonnes[port, :])
    raw = matrixlegend(fig2[row+1, 1], localplot; group=port, vertical=false,
        values=[0, peak / 2, peak], title="$(ports[port]) (t)")
    @assert first(raw.ticks[]) ≈ [0, 0.5, 1] # hide
end
@assert last(relative.ticks[]) == ["0%", "50%", "100%"]
fig2
save("port_groups.png", fig2); # hide

# ![各港按自己的峰值着色。两条横向颜色条中点的吨数不同，右侧相对刻度均为 50%](port_groups.png)
#en ![Ports use their own peaks. The two horizontal midpoints represent different tonnages but both match 50% on the vertical bar.](../../../../generated/guide/legends/port_groups.png)
#
# - 不传 `group` 时，三个相对刻度表示输出范围的起点、中点和终点。这里下限固定为零且采用线性变换，所以中点恰好是峰值的一半。对数尺度的中点含义不同。
# - 要在分组尺度上指定 `values`，先用 `group` 选定一组。`:row`、`:col` 接收原始索引，`:rowgroup`、`:colgroup` 接收分组键。选中的组消失时颜色条隐藏。
# - 比较不同港口的绝对吞吐量时，使用第一张图那样的统一输入域。同一种组内颜色可以对应相差很大的吨数。
#en - Without `group` the three relative ticks mark the start, midpoint and end of the output range. Zero and a linear scale make the midpoint half the peak here. A logarithmic midpoint has a different meaning.
#en - Select a `group` before supplying `values` on a grouped scale. Use original indices for `:row` and `:col`, or group keys for `:rowgroup` and `:colgroup`. The bar hides if the selected group disappears.
#en - Compare absolute volumes across ports using a common domain as in the first plot. Equal within-group colors can denote very different tonnages.
#
# API 速查　[`matrixlegend`](@ref) · [`Source`](@ref) · [`Scale`](@ref)
#en API reference　[`matrixlegend`](@ref) · [`Source`](@ref) · [`Scale`](@ref)
