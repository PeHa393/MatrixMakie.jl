# # 多通道与自定义图元图例
#en # Multichannel and custom glyph legends
#
# 一个圆点既有位置、颜色，又有大小。用一次 `matrixlegend` 就能让样本保留这三种信息。根据手头的数据，选择下面一种输入方式。
#en A dot can vary in position, color and size. One call to `matrixlegend` can show all three. Choose one of these inputs based on the data you have.
#
# | 要回答的问题 | 图例输入 | 如何产生样本 |
# |:---|:---|:---|
# | 只改一个变量，图元怎样变化？ | 第三个位置参数、`values` 和 `fixed` | 组合原始字段，再走一遍本层映射 |
# | 某个格子实际画了什么？ | `cells` | 在当前布局和数据里找到格子，读取它的上下文 |
# | 想直接指定一套示意符号？ | `samples` | 把最终通道参数交给图元 |
#en | Question | Inputs | How samples are built |
#en |:---|:---|:---|
#en | What if one variable changes? | Third positional argument, `values` and `fixed` | Combine raw fields and run this layer’s mapping |
#en | What does a particular cell represent? | `cells` | Look up the cell context in the current layout and data |
#en | How do I specify a symbol directly? | `samples` | Supply final channel parameters to the glyph |
#
# ## 同一个图元，两组原值样本
#en ## One glyph with two sets of raw samples
#
# 模拟 8 条公交线路的月度候车记录。`value` 是平均候车时间相对去年同月的变化，单位为分钟。`trips` 是当月的观测次数。预留一月、六月和十二月的几条记录，稍后用来核对排序。
#en Simulate monthly observations for eight bus routes. `value` is the change in mean waiting time in minutes from the same month last year. `trips` counts observations. Set a few readings for January, June and December to check reordering later.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(548)
routes = string.("R", 1:8)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
delta = round.(clamp.(2.5 .* randn(rng, 8, 12), -6, 6); digits=1)
trips = rand(rng, 100:900, 8, 12)
cols = [1, 6, 12]
delta[1, cols] = [-5, -2, -4]
delta[8, cols] = [3, 1, 5]
D = MatrixData((value=delta, trips=trips); rownames=routes, colnames=months);

# [自定义图元](../glyphs/custom_glyphs.md)用短竖线标零。点在左边表示候车时间缩短，在右边表示延长。蓝绿和橙色分别标出缩短至少 1 分钟和延长至少 1 分钟的记录。圆面积表示观测次数。
#en The [custom glyph](../glyphs/custom_glyphs.md) marks zero with a short vertical tick. Dots to the left mean shorter waits and dots to the right mean longer waits. Teal and orange highlight decreases and increases of at least one minute. Area represents observation count.

function waitdot!(pen; shift, diameter, color)
    Makie.lines!(pen, [(-0.4cw, 0), (0.4cw, 0)]; color=:gray80, linewidth=1.5px)
    Makie.lines!(pen, [(0, -0.13ch), (0, 0.13ch)]; color=:gray60)
    Makie.scatter!(pen, shift * cw, 0; markersize=diameter * cs, color)
end

direction(x) = x <= -1 ? :teal : x >= 1 ? :darkorange3 : :gray50
fig, ax, p = matrixplot(D; glyph=waitdot!,
    encode=(shift=:value => Scale(domain=(-6, 6), range=(-0.32, 0.32)),
            color=c -> direction(c.value),
            diameter=:trips => Scale(sqrt; domain=(0, 900), range=(0, 0.30))),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(990, 480),));

# 左边一组固定观测次数，只改变分钟数，圆点的位置和颜色一起变。右边一组固定为延长 3 分钟，只改变观测次数。这样可以分别读出两个变量，避免把小圆误读成变化小。
#en Hold the count fixed in the first key and vary minutes. Position and color change together. Hold the change at +3 minutes in the second key and vary only count. A small dot means few observations, even if the change is large.

left = matrixlegend(fig[1, 2], p, :value;
    values=[-6, -3, 0, 3, 6], fixed=(trips=900,),
    labels=["−6", "−3", "0", "+3", "+6"], title="Δ min", cellsize=56)
right = matrixlegend(fig[1, 3], p, :trips;
    values=[100, 400, 900], fixed=(value=3,), title="Trips", cellsize=56)
@assert [e.params.shift for e in left.entries] ≈ [-0.32, -0.16, 0, 0.16, 0.32] # hide
@assert [e.params.diameter for e in right.entries] ≈ [0.1, 0.2, 0.3] # hide
fig
save("shifts.png", fig); # hide

# ![左侧矩阵按线路和月份显示候车变化，右侧两组图例分别改变分钟数和观测次数](shifts.png)
#en ![Monthly waiting time changes by route with separate keys for minutes and counts.](../../../../generated/guide/legends/shifts.png)
#
# 第三个位置参数指定变化的原始字段。左图例中，`:value` 同时决定 `shift` 和 `color`。若只想看一个可取样的通道，就用 [`channel`](channels.md)。独立调用里的关键字 `source` 只核对该通道的来源。
#en The third positional argument names the raw field to vary. In the left key, `:value` controls both `shift` and `color`. Use [`channel`](channels.md) to sample one mapping alone. The `source` keyword in a separate call to `matrixlegend` only checks that channel’s input.
#
# `fixed` 提供其余通道需要的原始矩阵字段。第一组若省去 `trips`，就无法计算点径。原值样本没有行列号、名称或元数据。映射依赖这些信息时用 `cells`。分组尺度还需要 `group`，例如按行准备的尺度用 `group=1` 选择原始第一行。
#en `fixed` supplies the remaining raw matrix fields. Omitting `trips` from the first key leaves the diameter undefined. Raw samples have no row or column indices, names or metadata. Use `cells` when the mapping needs them. Grouped scales also require `group`. For a row scale, `group=1` selects original row one.
#
# ## 真实单元格跟随显示位置还是原始索引
#en ## Follow a position or an original index
#
# 新建图例可以直接写 `matrixlegend(pos, p; cells=[(1, 1)])`。这里要保留已有的 `left` 和 `right`，用 `GlyphLegend` 配置新样本，再把配置传给 `Makie.update!` 的 `spec`。
#en To create a key, call `matrixlegend(pos, p; cells=[(1, 1)])` directly. Here we keep `left` and `right` and pass new `GlyphLegend` configurations to `Makie.update!` through `spec`.
#
# 在原来的两个图例位置上更换样本。两组都选第 1 行的一月、六月和十二月。第一组用默认的 `index=:display`，第二组用 `index=:original`。把线路顺序倒过来后，两组会指向不同的行。
#en Replace both keys in place. Select January, June and December in row one. The first key uses the default `index=:display` and the second uses `index=:original`. Reversing route order makes them refer to different rows.

positions = [(1, j) for j in cols]
toprow = GlyphLegend(; cells=positions, labels=months[cols], title="Top row")
route1 = GlyphLegend(; cells=positions, index=:original, labels=months[cols], title="R1")
Makie.update!(left; spec=toprow, cellsize=60)
Makie.update!(right; spec=route1, cellsize=60)
order = reverse(1:8)
L = MatrixLayout(D; rowperm=order)
updatedata!(p => D; layout=L)
@assert cellat(p, cellcenter(p, 1, 1)).rowname == "R8"
@assert all(e -> e.params.shift > 0, left.entries) # hide
@assert all(e -> e.params.shift < 0, right.entries) # hide
fig
save("indices.png", fig); # hide

# ![倒序后第一行是 R8，Top row 的三个圆都在零线右侧，R1 图例的三个圆仍在左侧](indices.png)
#en ![After reversing routes, Top row follows R8 with three dots on the right. R1 keeps its three dots on the left.](../../../../generated/guide/legends/indices.png)
#
# 真实样本会按当前数据、行列元数据和映射重新计算。`cells` 直接指定格子，普通 `mask` 不参与筛选。图例里的格子有自己的 `cellsize`，会按这个尺寸重画图元。手写标签不会随排序改名，所以位置图例用 “Top row” 更准确。
#en Real cells use current data, metadata and mappings. `cells` selects entries directly, independently of the ordinary layer mask. Each glyph is redrawn in a legend cell of its own `cellsize`. Custom labels stay literal across sorts, which is why the position key says “Top row”.
#
# ## 最终参数样本与数据更新
#en ## Final parameters and data updates
#
# 第一组换成三个手工指定的图元。`shift` 是相对格宽的偏移，`diameter` 是相对短边的直径。这里已经是 `waitdot!` 接收的参数，不能再填入分钟数或观测次数。然后把 R1 一月的记录从缩短 5 分钟修正为延长 2 分钟。
#en Replace the first key with three explicit glyphs. `shift` is a fraction of the width and `diameter` a fraction of the shorter side. These are arguments to `waitdot!`, so supply final parameters instead of minutes or counts. Then correct R1 in January from a five-minute decrease to a two-minute increase.

examples = GlyphLegend(; samples=[
    (shift=-0.24, diameter=0.24, color=:teal),
    (shift=0.0, diameter=0.24, color=:gray50),
    (shift=0.24, diameter=0.24, color=:darkorange3)],
    labels=["Less", "Same", "More"], title="Guide")
Makie.update!(left; spec=examples)
corrected = copy(delta)
corrected[1, 1] = 2
updatedata!(p; value=corrected)
@assert first(left.entries).params.shift == -0.24 # hide
@assert first(right.entries).params.shift ≈ 0.32 / 3 # hide
fig
save("corrected.png", fig); # hide

# ![手工给出的 Guide 保持固定，R1 一月的真实样本与矩阵最后一行第一格一起变成橙色](corrected.png)
#en ![Guide stays fixed. The R1 January sample and the first cell in the bottom row both turn orange.](../../../../generated/guide/legends/corrected.png)
#
# 新建时也可以直接写 `matrixlegend(pos, p; samples=[(shift=0, diameter=0.24, color=:gray50)], labels=["Same"])`。`samples` 跳过 `encode`，仍使用图层的样式和图元函数。`labels` 与输入项一一对应。映射返回 `nothing` 时，样本和对应标签一起跳过。
#en For a new key, you can call `matrixlegend(pos, p; samples=[(shift=0, diameter=0.24, color=:gray50)], labels=["Same"])`. The `samples` option skips `encode` and uses the layer’s style and glyph function. Supply one label per input. A mapping that returns `nothing` skips that entry and its label together.
#
# 单个 `label="Same"` 相当于给一个空参数样本配上文字。这里 `waitdot!` 必须收到 `shift`、`diameter` 和 `color`，只传 `label` 会报缺参错误。可以像上面那样补齐参数，也可以用原值或真实格子生成样本。
#en A single `label="Same"` labels one sample with an empty parameter tuple. Since `waitdot!` requires `shift`, `diameter` and `color`, a label alone raises a missing argument error. Supply the parameters as above or use raw values or real cells.
#
# ## 把同一组样本横向排开
#en ## Arrange the same samples in a row
#
# 只需要横排时，把 `vertical=false` 传给图例。这里让内置排版负责测量标签和留白，图元仍是我们写的 `waitdot!`。
#en For a simple row, pass `vertical=false`. The built-in layout measures the labels and spacing while our own `waitdot!` still draws each glyph.

autofig = Figure(size=(420, 155))
autokey = matrixlegend(autofig[1, 1], p, examples;
    vertical=false, labelposition=:bottom, cellsize=80, gap=20)
@assert last(autokey.axis.xticks[]) == ["Less", "Same", "More"] # hide
autofig
save("wait_auto.png", autofig); # hide

# ![自动横排的三个候车时间样本，各自的标签位于下方](wait_auto.png)
#en ![An automatic row of three waiting time samples, each with its label below.](../../../../generated/guide/legends/wait_auto.png)
#
# ## 自己指定局部位置
#en ## Choose local positions yourself
#
# 复用刚才的 `examples` 配置，在单独的画布上横排三个样本。每个样本的零线放在标签正上方，圆点仍按候车时间的变化向左或向右偏移。
#en Reuse the `examples` configuration to draw the three samples in a row on a separate figure. Center each zero tick over its label and let the dot move left or right with the change in waiting time.
#
# 回调负责文字和位置，因此省略 `vertical`、`labelmode`、`labelposition`、`gap`、`labelgap` 和 `preset`。只想调整内置图元的标签侧别时，见[内置图元预设图鉴](../legend_presets/gallery.md)。
#en The callback controls text and position, so omit `vertical`, `labelmode`, `labelposition`, `gap`, `labelgap` and `preset`. For label placement on built-in glyphs, see [Built-in glyph legend presets](../legend_presets/gallery.md).

function row!(ax, items, place!)
    for (i, item) in enumerate(items)
        x = (i - 2) * 140
        place!(item, x, 12)
        text!(ax, x, -16; text=item.label,
            align=(:center, :center))
    end
end

keyfig = Figure(size=(460, 130))
horizontal = (layout=row!, size=(420, 64), cellsize=80)
rowkey = matrixlegend(keyfig[1, 1], p, examples; horizontal...)
@assert [e.label for e in rowkey.entries] == ["Less", "Same", "More"] # hide
keyfig
save("wait_row.png", keyfig); # hide

# ![横排三个候车时间样本，蓝绿色点在零线左侧，灰点居中，橙点在右侧，标签位于各自零线下方](wait_row.png)
#en ![Three waiting time samples in a row, with a teal dot left of zero, a gray dot at zero and an orange dot to the right. Each label sits below its zero tick.](../../../../generated/guide/legends/wait_row.png)
#
# `size=(420, 64)` 是图例绘图区的宽和高，单位为逻辑像素。原点在中心，向右、向上为正。`place!(item, x, 12)` 把图元的局部原点放在指定位置。`cellsize=80` 决定样本格的边长，所以第一个圆点在零线左侧 `0.24 × 80 = 19.2` 像素处。
#en The legend drawing area is `size=(420, 64)` in logical pixels. The origin is at its center, with positive x to the right and positive y upward. `place!(item, x, 12)` positions the glyph’s local origin. With a sample cell of `cellsize=80`, the first dot sits `0.24 × 80 = 19.2` pixels left of its zero tick.
#
# `horizontal...` 把排版函数和尺寸一起传给 `matrixlegend`，下节还会复用。只用一次时，也可以省略 `layout=row!`，把函数体写在 `matrixlegend(...)` 后面的 `do ax, items, place!` 块里。`items` 按输入顺序给出有效项，`item.params` 是图元参数，`item.label` 是标签文字。自定义布局要自己画标签。更新时回调可能再次执行，`place!` 只在本次回调内使用。
#en The `horizontal...` keywords pass the layout function and dimensions together. We’ll reuse them below. For a one-off layout, omit `layout=row!` and put the function body in a `do ax, items, place!` block after `matrixlegend(...)`. The valid `items` arrive in input order. Read the glyph parameters from `item.params` and draw any labels yourself using `item.label`. Updates can run the callback again. Use `place!` only within the current call.
#
# ## 缩小矩阵前处理越界样本
#en ## Handle out-of-bounds samples before shrinking the matrix
#
# 先移除矩阵右侧的两列图例，用 `trim!` 收起空列。在矩阵下方并排放置两组横向图例，左边的 Guide 复用手工样本，右边的 R1 仍取一月、六月和十二月的真实格子。
#en Remove the two vertical keys and use `trim!` to drop their empty columns. Place two horizontal keys side by side below the matrix. Guide on the left reuses the explicit samples. R1 on the right still shows real cells for January, June and December.

delete!(left)
delete!(right)
trim!(fig.layout)
Makie.resize!(fig, 990, 590)
keys_below = GridLayout(fig[2, 1]; tellwidth=false)
rowsize!(fig.layout, 2, 90)
left = matrixlegend(keys_below[1, 1], p, examples; horizontal...)
right = matrixlegend(keys_below[1, 2], p, route1; horizontal...);

# 现在只保留前十个月。R1 图例仍引用第 12 列，第一次替换会抛出 `BoundsError`。下面捕获预期错误，并确认原来的十二月数据仍可查询。
#en Now keep just ten months. The R1 key still references column 12, so the first replacement raises `BoundsError`. Catch that error and verify December is still available.

shorter = MatrixData((value=corrected[:, 1:10], trips=trips[:, 1:10]);
    rownames=routes, colnames=months[1:10])
L10 = MatrixLayout(shorter; rowperm=order)
blocked = try
    updatedata!(p => shorter; layout=L10)
    false
catch err
    err isa BoundsError || rethrow()
    true
end
@assert blocked && cellat(p, cellcenter(p, 8, 12)).value == corrected[1, 12]

# 把 R1 图例的十二月换成十月，再提交同一份数据和布局。`Makie.update!` 只替换样本，保留横排方式。若不再需要该图例，也可以先用 `delete!(right)` 移除。
#en Replace December with October in the R1 key and submit the same data and layout again. Updating `spec` keeps the horizontal layout. If the key is no longer needed, remove it first with `delete!(right)`.

keep = [1, 6, 10]
Makie.update!(right; spec=GlyphLegend(; cells=[(1, j) for j in keep],
    index=:original, labels=months[keep], title="R1"))
updatedata!(p => shorter; layout=L10)
@assert length(matrixlayout(p).x.centers) == 10
@assert [e.label for e in right.entries] == ["Jan", "Jun", "Oct"] # hide
@assert left.layout === right.layout === row! # hide
fig
save("ten_months.png", fig); # hide

# ![十列矩阵下方并排显示两个横向图例，左边为 Guide 的三个示意符号，右边为 R1 的一月、六月和十月](ten_months.png)
#en ![Two horizontal keys below the ten-column matrix. Guide shows three sample symbols on the left and R1 shows January, June and October on the right.](../../../../generated/guide/legends/ten_months.png)
#
# 尺寸变化会检查同一矩阵上下文中所有仍在使用的真实单元格图例，包括隐藏图层上的图例。独立数据绑定也要一起替换，见[更新、显隐与删除](../axes/updates.md)。用 `delete!(left)` 单独删除图例会保留矩阵。用 `delete!(ax, p)` 删除所属图层会连同它的图例一起清理。
#en Resizing checks all live real-cell legends in the matrix context, including those on hidden layers. Replace independent bindings together as described in [Updates, visibility and removal](../axes/updates.md). `delete!(left)` removes a key while leaving the matrix intact. `delete!(ax, p)` removes the layer and its remaining legends.
#
# ```@setup samples
# delete!(left)
# delete!(ax, p)
# @assert isnothing(right.axis.parent)
# @assert isnothing(rowkey.axis.parent)
# @assert isnothing(autokey.axis.parent)
# ```
#
# API 速查　[`GlyphLegend`](@ref) · [`matrixlegend`](@ref) · [`updatedata!`](@ref) · [`MatrixLayout`](@ref)
#en API reference　[`GlyphLegend`](@ref) · [`matrixlegend`](@ref) · [`updatedata!`](@ref) · [`MatrixLayout`](@ref)
