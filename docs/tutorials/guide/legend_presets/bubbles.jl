# # 气泡尺寸与端点标签
#en # Bubble sizes and endpoint labels
#
# 同一班车有多满，车厢有多热？用圆的直径表示载客率，用颜色表示车内温度与目标温度的差。下面是五条线路从 8 点到 17 点的模拟记录。
#en How full is each bus and how warm is it inside? Diameter shows occupancy and color shows the difference from the target temperature. Simulate hourly readings from 08:00 to 17:00 on five routes.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(37)
load = rand(rng, 25:5:100, 5, 10)
delta = rand(rng, -1:0.1:1, 5, 10)
load[1, 1], delta[1, 1] = 100, 1
D = MatrixData((value=delta, occupancy=load);
    rownames=string.("R", 1:5), colnames=string.(8:17))
side = 48
fig, ax, p = matrixplot(D; glyph=Bubble(),
    encode=(color=:value => Scale(domain=(-1, 1)),
            size=:occupancy => Scale(domain=(0, 100), range=(0, 0.9))),
    colormap=["#286599", "#8fc4d8", "#dfe9df", "#f3ae64", "#bd4335"],
    gridvisible=true, gridcolor=:gray92,
    axis=(width=10side, height=5side, xaxisposition=:top,));

# ## 把两种读法并排放在图下
#en ## Place both keys below the matrix
#
# 两次调用传入同一个 `p`。左边用原生颜色条标出 −1 和 +1 °C 对应的 Min 和 Max。右边用 `:size_range` 只取尺寸。给它与矩阵相同的格子边长，图中 R1 在 8 点的红圆就和最右边的黑圆一样大。
#en Pass the same `p` to both calls. The native bar on the left marks −1 and +1 °C as Min and Max. On the right, `:size_range` selects size alone. With the same cell side in both places, the red circle for R1 at 08:00 matches the rightmost black circle.

keys_below = GridLayout(fig[2, 1]; tellwidth=false)
bar = matrixlegend(keys_below[1, 1], p; channel=:color, vertical=false,
    values=[-1, 1], labels=["Min", "Max"], labelmode=:ends, title="ΔT (°C)")
key = matrixlegend(keys_below[1, 2], p; preset=:size_range,
    values=25:25:100, cellsize=side, title="Occupancy (%)")
resize_to_layout!(fig)
@assert bar isa Colorbar && last(bar.ticks[]) == ["Min", "Max"] # hide
@assert [side * e.params.size for e in key.entries] ≈ [10.8, 21.6, 32.4, 43.2] # hide
@assert all(e -> e.params.color == :black && e.params.strokewidth == 0, key.entries) # hide
fig
save("range.png", fig); # hide

# ![五条线路的温差和载客率。下方左侧色条从蓝色 Min 过渡到红色 Max，右侧四个黑圆只标 25 和 100](range.png)
#en ![Temperature and occupancy for five routes. A blue Min to red Max bar sits beside four black circles labeled only 25 and 100.](../../../../generated/guide/legend_presets/range.png)
#
# 这里直径为 `48 × 0.9 × 载客率 / 100`。四个圆的直径分别为 10.8、21.6、32.4、43.2 个逻辑像素。默认 `gap=5` 量的是圆外缘之间的距离。把尺寸尺度换成同域的 `Scale(sqrt; …)`，25% 对应的直径变为 21.6，面积变为满载时的四分之一。
#en Diameter here is `48 × 0.9 × occupancy / 100`, giving 10.8, 21.6, 32.4 and 43.2 logical pixels. The default `gap=5` measures space between the outer edges. With `Scale(sqrt; …)` on the same domain, 25% would give a diameter of 21.6 and a quarter of the full circle’s area.
#
# ## 画 16 个圆，标几个数？
#en ## How many labels for sixteen circles?
#
# 用 `values=25:5:100` 固定 16 个载客率。`labels` 要写全 16 项，再用 `labelmode` 筛选文字。前四行只改这一项。最后一行用 `Makie.update!` 把两端文字从圆外侧移到下方。
#en Fix sixteen occupancy levels with `values=25:5:100`. Supply all sixteen strings in `labels`, then choose which to show with `labelmode`. Only this option varies in the first four rows. In the last row, use `Makie.update!` to move the two end labels below their circles.

v = 25:5:100
opts = (preset=:size_range, values=v, labels=string.(v, "%"), cellsize=30)
rows = Figure()
for (i, mode) in enumerate((:all, :ends, 3, :none))
    Label(rows[i, 1], string(mode); halign=:right)
    k = matrixlegend(rows[i, 2], p; opts..., labelmode=mode)
    @assert length(k.entries) == 16 # hide
    @assert [e.label for e in k.entries] == opts.labels # hide
    shown = mode === :ends ? first(k.axis.scene.plots).text[] : last(k.axis.xticks[]) # hide
    @assert length(shown) == (16, 2, 6, 0)[i] # hide
    @assert mode != 3 || shown == string.(25:15:100, "%") # hide
end
Label(rows[5, 1], "ends ↓"; halign=:right)
below = matrixlegend(rows[5, 2], p; opts...)
Makie.update!(below; labelposition=:bottom)
@assert length(below.entries) == 16 && last(below.axis.xticks[]) == ["25%", "100%"] # hide
resize_to_layout!(rows)
rows
save("density.png", rows); # hide

# ```@raw html
# <figure class="legend-detail" tabindex="0">
#   <figcaption>横向滚动查看全图</figcaption>
#   <img src="./density.png" alt="五行各有 16 个圆，分别显示 16、2、6、0、2 个标签。第三行标 25%、40%、55%、70%、85%、100%，末行只在首尾圆下方标注">
# </figure>
# ```
#en ```@raw html
#en <figure class="legend-detail" tabindex="0">
#en   <figcaption>Scroll sideways to see the full plot</figcaption>
#en   <img src="../../../../generated/guide/legend_presets/density.png" alt="Five rows of sixteen circles with 16, 2, 6, 0 and 2 labels. Row three reads 25%, 40%, 55%, 70%, 85%, 100%. The last row places both labels underneath.">
#en </figure>
#en ```
#
# 整数从第 1 项开始计数。`3` 选择第 1、4、7、10、13、16 项，`4` 只选第 1、5、9、13 项，最后标到 85%。`:ends` 取有效项的首尾，只有一项时只标一次。逐项标注时排版会给文字留宽，所以各行长度可能不同。
#en Counting starts at item 1. A stride of `3` labels items 1, 4, 7, 10, 13 and 16. A stride of `4` stops at item 13, or 85%. The `:ends` mode labels the first and last valid samples, labeling a single sample once. Rows can differ in width because each label needs room.
#
# ## 固定原值和跟随数据的等分
#en ## Fixed values and samples that follow the data
#
# 换成乘客人数。下限固定为 25，上限跟随最大值。右侧用随层声明的 `legend` 固定四个人数，下方单独创建图例，对当前输入域含端点等分取四项。先比较两组，再把最高人数从 100 改成 175。
#en Switch to passenger counts. Fix the lower bound at 25 and let the upper bound follow the maximum. Declare a fixed key on the right with `legend`. Create a second key below the matrix with four evenly spaced inputs including both endpoints. Then raise the maximum from 100 to 175.

fixed = (preset=:size_range, values=25:25:100, labelmode=:all, title="Fixed")
trip, _, passengers = matrixplot([25 50 75 100]; glyph=Bubble(),
    encode=(size=:value => Scale(domain=(25, nothing), range=(0.2, 0.9)),),
    legend=fixed, figure=(size=(560, 215),))
auto = matrixlegend(trip[2, 1], passengers; preset=:size_range,
    nsamples=4, labelmode=:all, title="Current range")
@assert parse.(Float64, [e.label for e in auto.entries]) == 25:25:100 # hide
updatedata!(passengers, [25 50 75 175])
@assert parse.(Float64, [e.label for e in auto.entries]) == 25:50:175 # hide
trip
save("resample.png", trip); # hide

# ![最大人数改为 175 后，右侧仍标 25、50、75、100，下方改标 25、75、125、175](resample.png)
#en ![After the maximum rises to 175, the fixed key still reads 25, 50, 75, 100. The lower key reads 25, 75, 125, 175.](../../../../generated/guide/legend_presets/resample.png)
#
# 右侧保留原值，100 人的圆随新尺度缩小。下方保留项数，可以用 `Makie.update!(auto; nsamples=5)` 改成五项。`values` 和 `nsamples` 互斥。前者使用来源变换前的原值，后者在变换后的有限输入域上等分，须为至少 2 的整数。等值域只取一个值。
#en The right key keeps its inputs, so the circle for 100 shrinks on the new scale. The lower key keeps its count. Change it with `Makie.update!(auto; nsamples=5)`. Choose either raw `values` before the source transform or an integer `nsamples` of at least 2 for equal steps across the finite domain after that transform. A constant domain yields one sample.
#
# 两项都省略时，普通连续尺寸图例通常取三项，气泡预设取四项。对数或自定义尺度可提供推荐刻度。若自动项数变化后对不上手写标签，图例暂时隐藏，重新匹配时恢复。更多例子见[连续颜色条](../legends/colorbars.md)和[单通道图元图例](../legends/channels.md)。
#en With both omitted, ordinary continuous size keys usually take three samples and the bubble preset takes four. Logarithmic and custom scales can recommend ticks. If the sample count changes and no longer matches your labels, the key hides until the counts match again. See [Continuous colorbars](../legends/colorbars.md) and [Single-channel glyph legends](../legends/channels.md).
#
# API 速查　[`matrixlegend`](@ref) · [`matrixplot`](@ref) · [`updatedata!`](@ref)
#en API reference　[`matrixlegend`](@ref) · [`matrixplot`](@ref) · [`updatedata!`](@ref)
