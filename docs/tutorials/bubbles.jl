# # 从计数到气泡图
#en # From counts to bubbles
#
# 这次用气泡面积和颜色表示每个地区的季度订单数。零订单的格子留空，达到 5 单的气泡加上星号。最后，修改订单数，看看气泡和星号怎样一起更新。
#en This time, bubble area and color show quarterly order counts by region. Leave cells with no orders empty and mark counts of 5 or more with an asterisk. Then change the counts and watch both layers update.
#
# 沿用[安装与第一张热图](start/first_heatmap.md)中的 Julia 环境，按顺序执行本页代码。在终端里可以随时用 `save("bubbles.png", fig)` 保存当前画面。
#en Use the Julia environment from [Installation and your first heatmap](start/first_heatmap.md) and run this page in order. In a terminal, use `save("bubbles.png", fig)` to capture the figure at any step.
#
# ## 准备矩阵和行列标签
#en ## Prepare the matrix and its labels

using CairoMakie
using MatrixMakie

A = [2 0 6
     1 4 3]

D = MatrixData(A;
    rownames=["North", "South"],
    colnames=["Q1", "Q2", "Q3"],
);

# 每行和每列各有一个标签。例如，第二行第三列的 `A[2, 3]` 表示 South 在 Q3 收到的 3 笔订单。下面用这一格跟踪气泡是怎样画出来的。
#en Supply one label per row and one per column. For example, the entry `A[2, 3]` tells us that South received 3 orders in Q3. We’ll follow this cell through each mapping.
#
# [`MatrixData(A; ...)`](guide/contexts/metadata.md) 给这份矩阵取了默认名称 `:value`。后面看到的 [`Source(:value)`](guide/contexts/sources.md) 表示从这份矩阵读取当前格子的值。`rownames` 和 `colnames` 用作刻度标签。
#en [`MatrixData(A; ...)`](guide/contexts/metadata.md) gives the matrix the default name `:value`. When we write [`Source(:value)`](guide/contexts/sources.md), we’re asking for the entry in this matrix at the current cell. `rownames` and `colnames` supply the tick labels.
#
# ## 分别创建画布和坐标轴
#en ## Create the figure and axis

fig = Figure(size=(620, 400), figure_padding=24)

ax = Axis(fig[1, 1];
    xautolimitmargin=(0, 0),
    yautolimitmargin=(0, 0),
);

# 上一篇的 `matrixplot(A)` 自动创建了画布和坐标轴。这里先建好 `fig` 和 `ax`，稍后用 `matrixplot!` 把气泡画到 `ax` 上。`figure_padding` 设置画布四周的留白，两个 `autolimitmargin` 参数让坐标轴的自动范围贴合矩阵边界。
#en In the heatmap tutorial, `matrixplot(A)` created both the figure and the axis. Here we create `fig` and `ax` first, then draw on `ax` with `matrixplot!`. The `figure_padding` option leaves space around the figure. The two margin settings fit the axis limits to the matrix edges.
#
# `fig[1, 1]` 指画布中放置整张矩阵图的位置，`A[1, 1]` 才是矩阵左上角的计数。稍后我们会把颜色条放在 `fig[1, 2]`。
#en `fig[1, 1]` holds the entire matrix plot. `A[1, 1]` is the count in the top-left cell of the matrix. We’ll put a colorbar in `fig[1, 2]`.
#
# ## 用计数控制气泡面积
#en ## Map counts to bubble area
#
# [`Bubble()`](guide/glyphs/markers.md) 的 `size` 控制直径。要让面积与计数成正比，就要让直径与计数的平方根成正比。先单独写出这条映射规则。
#en The `size` of a [`Bubble()`](guide/glyphs/markers.md) controls its diameter. To make area proportional to count, we need a diameter proportional to the square root of the count. Let’s define this mapping separately.

count_source = Source(:value)
diameter_scale = Scale(sqrt; domain=(0, 6), range=(0, 0.85))
size_rule = count_source => diameter_scale;

# 这条规则用到了[映射语法](guide/glyphs/encoding.md)和[连续尺度](guide/glyphs/scales.md)。
#en This rule combines [mapping syntax](guide/glyphs/encoding.md) with a [continuous scale](guide/glyphs/scales.md).
#
# `=>` 左侧指定从哪里取值，右侧指定怎样换算。`domain=(0, 6)` 给出计数范围，`sqrt` 对计数和范围两端开平方，`range=(0, 0.85)` 把结果换算成直径占格子显示短边的比例。
#en The left side of `=>` selects the data. The right side converts it to a visual value. `domain=(0, 6)` sets the count limits. `sqrt` transforms the count and both limits. `range=(0, 0.85)` gives the diameter as a fraction of the shorter side of the displayed cell.
#
# South 的 Q3 计数是 3，所以直径占短边的 `0.85 * sqrt(3) / sqrt(6) ≈ 0.601`。同一行的 Q1 和 Q2 分别是 1 和 4，后者的直径是前者的 2 倍，面积是 4 倍。
#en For South in Q3, the diameter is `0.85 * sqrt(3) / sqrt(6) ≈ 0.601` of the shorter side. In the same row, Q1 and Q2 have counts of 1 and 4. The Q2 bubble has twice the diameter and four times the area of the Q1 bubble.
#
# ## 在坐标轴上画单色气泡
#en ## Draw bubbles with a single fill color

bubble_colors = [:lightblue, :teal, :midnightblue]

p = matrixplot!(ax, D;
    matrixticks=true,
    glyph=Bubble(),
    mask=Nonzero(:value),
    encode=(size=size_rule, color=:teal),
    colormap=bubble_colors,
)

matrixgrid!(p; gridvisible=true, gridcolor=:gray85)
fig
save("bubble_area.png", fig); # hide

# ![五个青绿色气泡只有大小不同，North 的 Q2 只显示网格](bubble_area.png)
#en ![Five teal bubbles differ only in size. North in Q2 shows an empty grid cell.](../../generated/bubble_area.png)
#
# `matrixplot!(ax, D; ...)` 把图层画在已有的 `ax` 上，返回的 `p` 代表这个气泡图层。
#en `matrixplot!(ax, D; ...)` draws on the existing axis. The returned object `p` represents this bubble layer.
#
# - 在已有的 `ax` 上，`matrixplot!` 默认保留原刻度设置。这里用 `matrixticks=true` 把地区名和季度名放在各行、各列的中心位置。
# - `glyph=Bubble()` 在每个选中的格子中心画一个圆。
# - [`mask=Nonzero(:value)`](guide/glyphs/masks.md) 选择有限且非零的计数。North 的 Q2 为 0，保留格子，跳过气泡。
# - `encode.size` 使用刚才定义的直径规则。`encode.color` 直接指定了颜色 `:teal`，所以五个气泡都呈青绿色。
# - `matrixgrid!` 单独打开网格。`gridcolor` 设置格线颜色，和气泡的填色互相独立。
#en - On an existing axis, `matrixplot!` keeps the tick settings by default. Here `matrixticks=true` centers region and quarter labels on the rows and columns.
#en - `glyph=Bubble()` draws a circle at the center of each selected cell.
#en - [`mask=Nonzero(:value)`](guide/glyphs/masks.md) selects finite, nonzero counts. North in Q2 has a count of 0, so the grid cell stays empty.
#en - `encode.size` uses our diameter rule. `encode.color` specifies the color `:teal` directly, so all five bubbles are teal.
#en - `matrixgrid!` turns on the grid. `gridcolor` controls grid lines independently of the bubble fill.
#
# ## 用色板表示计数
#en ## Map counts to colors
#
# 上一张图的五个气泡都是青绿色，因为 `encode` 中的 `color=:teal` 直接给出了填色。把 `color` 换成数值映射后，`colormap` 就会把不同数值换成色板上的颜色。
#en All five bubbles are teal because `color=:teal` in `encode` sets the fill directly. Once `color` produces numeric values, `colormap` turns those values into colors from the palette.
#
# 现在把固定颜色 `:teal` 换成 `:value => identity`。`Makie.update!` 会替换整组 `encode`，所以我们也把原来的 `size_rule` 一起传回去。色板沿用原来的三种颜色。
#en Replace the fixed fill `:teal` with `:value => identity`. `Makie.update!` replaces the whole `encode` tuple, so we pass the existing `size_rule` again. The three colors in the palette stay the same.

color_rule = :value => identity
Makie.update!(p; encode=(size=size_rule, color=color_rule))

# 在这条映射里，`:value => identity` 是 `Source(:value) => Scale(identity)` 的简写。`identity` 保留计数本身，随后 `Scale` 仍会把它线性换算到默认的 `0` 到 `1` 范围。
#en In this mapping, `:value => identity` is shorthand for `Source(:value) => Scale(identity)`. The `identity` transform leaves the count unchanged. The scale then normalizes it linearly to the default output range from `0` to `1`.
#
# 没有指定 `domain` 时，尺度从整份矩阵取最小值 0 和最大值 6。`Nonzero` 只决定哪些格子画气泡，0 仍参与计算。South 的 Q3 计数为 3，所以传给 Makie 的颜色数值是 `(3 - 0) / (6 - 0) = 0.5`。
#en With no explicit `domain`, the scale finds the minimum of 0 and maximum of 6 across the matrix. `Nonzero` controls which bubbles are drawn, so the zero still counts toward the limits. For South in Q3, the numeric color passed to Makie is `(3 - 0) / (6 - 0) = 0.5`.
#
# MatrixMakie 把尺度的输出范围 `(0, 1)` 作为 Makie 的 `colorrange`。色板中的 `:lightblue`、`:teal`、`:midnightblue` 分别位于起点、中点和终点。Makie 在相邻颜色之间插值，所以三种颜色可以表现连续变化的计数。
#en MatrixMakie uses the output range `(0, 1)` as Makie’s `colorrange`. The palette places `:lightblue`, `:teal` and `:midnightblue` at the start, middle and end. Makie interpolates between neighboring colors to fill in the shades between them.
#
# | 格子 | 计数 | 色板位置 | 气泡填色 |
# |---|---|---|---|
# | North · Q2 | 0 | 0 | 对应浅蓝，掩膜跳过这个气泡 |
# | South · Q1 | 1 | 1/6 | 浅蓝与青绿之间 |
# | South · Q3 | 3 | 1/2 | 正好是中间的青绿色 `:teal` |
# | North · Q3 | 6 | 1 | 最深的蓝色 `:midnightblue` |
#en | Cell | Count | Palette position | Bubble fill |
#en |---|---|---|---|
#en | North · Q2 | 0 | 0 | Light blue, but the mask skips this bubble |
#en | South · Q1 | 1 | 1/6 | Between light blue and teal |
#en | South · Q3 | 3 | 1/2 | The middle color, `:teal` |
#en | North · Q3 | 6 | 1 | The darkest blue, `:midnightblue` |
#
# ## 添加颜色条
#en ## Add a colorbar
#
# 气泡图层 `p` 已经画好，可以用 `matrixlegend` 在右侧的 `fig[1, 2]` 补上颜色条。这里气泡的大小和填色都随计数变化，`matrixlegend` 默认使用填色映射和色板。`values=0:6` 给出原始订单数，所以颜色条中点标的是 3。
#en With the bubble layer `p` in place, use `matrixlegend` to add a colorbar on the right in `fig[1, 2]`. Both size and fill vary with the count. By default, `matrixlegend` uses the fill mapping and palette here. The ticks in `values=0:6` are order counts, so the midpoint reads 3.

bar = matrixlegend(fig[1, 2], p; values=0:6, title="Count")
@assert first(bar.ticks[]) ≈ (0:6) ./ 6 # hide
fig
save("counts.png", fig); # hide

# ![相同的五个气泡按计数从浅蓝过渡到深蓝，颜色条中点 3 对应青绿色](counts.png)
#en ![The same five bubbles now vary from light to dark blue. The colorbar shows teal at 3.](../../generated/counts.png)
#
# ## 给计数达到 5 的格子加星号
#en ## Mark counts of 5 or more
#
# 把气泡图层 `p` 传给 `matrixplot!`，星号层就能复用它的数据和布局。`Where` 把当前单元格传给函数，`c.value` 是原始计数，所以阈值直接写 5。
#en Pass the bubble layer `p` to `matrixplot!` to reuse its data and layout. `Where` passes each cell to the function. Since `c.value` is the original count, the threshold is simply 5.

high_counts = Where(c -> c.value >= 5)
asterisks = matrixplot!(p;
    glyph=Marker('*'),
    mask=high_counts,
    encode=(size=0.35cs, color=:white),
)
fig
save("bubbles.png", fig); # hide
@assert length(p.index_map[]) == 5 && length(asterisks.index_map[]) == 1 # hide

# ![北区第三季度的深蓝气泡中有一个白色星号](bubbles.png)
#en ![A white asterisk in the dark blue bubble for North in Q3](../../generated/bubbles.png)
#
# `Marker('*')` 直接用字符 `*` 作标记。`cs` 是当前格子的显示短边，`0.35cs` 把标记尺寸设为短边的 35%。`color=:white` 将星号设为白色。目前只有 North 的 Q3 满足条件。
#en `Marker('*')` uses the character `*` as the marker. The unit `cs` is the shorter side of the displayed cell, so `0.35cs` sets the marker size to 35% of that side. `color=:white` makes the asterisk white. Only North in Q3 qualifies so far.
#
# ## 修改一格，保持颜色含义不变
#en ## Update a cell and keep colors comparable
#
# 接下来把唯一的 0 改成 5。自动色域会从 `(0, 6)` 变为 `(1, 6)`，计数 3 在色板上的位置也会从 `0.5` 变成 `(3 - 1) / (6 - 1) = 0.4`。为了让更新前后的 3 始终呈青绿色，先固定颜色尺度的输入范围。直径尺度一开始就固定了这个范围。
#en We’re about to change the only zero to 5. With automatic limits, the domain would shift from `(0, 6)` to `(1, 6)`. A count of 3 would move from `0.5` to `(3 - 1) / (6 - 1) = 0.4` on the palette. Fix the color domain first to keep 3 teal. The diameter scale already uses these fixed limits.

fixed_color = count_source => Scale(identity; domain=(0, 6))
Makie.update!(p; encode=(size=size_rule, color=fixed_color))

# 空白格仍然可以定位。`cellcenter` 按原始行列索引找到 North 的 Q2，`cellat` 从该位置读回计数。原地修改 `A` 后，调用一次 `notifydata!` 就能让共享这份数据的两个图层一起更新。
#en The empty cell still has a position. `cellcenter` uses the original indices to locate North in Q2, and `cellat` reads the count at that position. After editing `A` in place, call `notifydata!` once to update both layers sharing the matrix.

xy = cellcenter(p, 1, 2; index=:original)
@assert cellat(p, xy).value == 0

A[1, 2] = 5
notifydata!(p, :value)
@assert cellat(asterisks, xy).value == 5
@assert first(bar.ticks[]) ≈ (0:6) ./ 6 # hide

fig
save("updated.png", fig); # hide
@assert length(p.index_map[]) == 6 && length(asterisks.index_map[]) == 2 # hide

# ![北区第二和第三季度各有一个白色星号，原有五个气泡的颜色和大小保持不变](updated.png)
#en ![North has asterisks in Q2 and Q3. All five existing bubbles keep their colors and sizes.](../../generated/updated.png)
#
# North 的 Q2 现在同时满足非零和计数达到 5 两个条件，所以多了一个气泡和一个白色星号。South 的 Q3 仍然是青绿色。
#en North in Q2 now passes both tests, so a bubble and a white asterisk appear together. South in Q3 stays teal.
#
# ## 换一批订单数据
#en ## Replace the counts
#
# 假设又拿到了下一年同期的订单数。地区和季度的顺序相同，可以直接用 `updatedata!` 换入同尺寸矩阵 `B`。这次调用已经通知了两个图层，行列标签和颜色条也会保留。
#en Suppose you receive counts for the same quarters a year later. The regions and quarters are in the same order, so pass the new matrix `B` of the same size to `updatedata!`. This call updates both layers and keeps the labels and colorbar in place.

B = [2 0 4
     6 1 3]
updatedata!(p, B)
fig
save("replaced.png", fig); # hide
@assert cellat(asterisks, xy).value == 0 && A[1, 2] == 5 # hide
@assert length(p.index_map[]) == 5 && only(asterisks.index_map[]) == 2 # hide

# ![北区第二季度恢复空白，唯一的星号出现在南区第一季度计数为 6 的气泡上](replaced.png)
#en ![North in Q2 is empty again. The only asterisk marks the bubble for 6 orders in South in Q1.](../../generated/replaced.png)
#
# 现在只有 South 的 Q1 达到阈值。图层读的是 `B`，原来的 `A` 仍保留上一步的值。以后若原地修改 `B`，再调用 `notifydata!(p, :value)`。
#en Only South in Q1 now reaches the threshold. The layers read from `B`, and `A` still holds the previous counts. If you later edit `B` in place, call `notifydata!(p, :value)` after the edit.
#
# 想在不同区域画不同图元，可以接着看[三角相关图](triangles.md)，试试把气泡和数字分别放在对角线两侧。
#en Next, try the [correlation example](triangles.md) to draw bubbles and numbers on opposite sides of the diagonal.
