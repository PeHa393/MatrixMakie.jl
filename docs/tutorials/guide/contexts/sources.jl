# # 数据源与上下文
#en # Data sources and contexts
#
# 同一格里有 3 笔订单、1 笔退单，目标是 4 笔。画订单量要用 3，画净订单量要用 2，画目标达成率要用 75%。`Source` 把“从哪里读、读完怎么算”保存为一条取值规则。
#en One cell holds 3 orders and 1 return against a target of 4. Use 3 for orders, 2 for net orders or 75% for progress toward the target. A `Source` describes what to read and how to compute an observation.
#
# ## 从名称到这一格的值
#en ## From a name to a cell value
#
# 重建[上一页](metadata.md)的两张表。这次保留原始顺序，South 的 Q3 就在右下角。
#en Recreate the [two tables](metadata.md) in input order. South in Q3 is at the bottom right.

using CairoMakie, MatrixMakie

A = [2 0 6; 1 4 3]
R = [0 0 1; 0 1 1]
D = MatrixData((value=A, returned=R);
    rowdata=(region=["North", "South"], target=[6, 4]),
    coldata=(quarter=["Q1", "Q2", "Q3"],),
    rownames=:region, colnames=:quarter)
fig, ax, p = matrixplot(D)
c = cellat(p, cellcenter(p, 2, 3))
@assert c.value == c.data.value == 3 && c.data.returned == 1 # hide
c.value  # 3

# | 写法 | 这里的含义 |
# |:---|:---|
# | `(value=A, returned=R)` | 用 `value` 和 `returned` 给两张矩阵命名 |
# | `D.value` | 整张主矩阵 `A` |
# | `:value` | Julia 的符号，表示名字。在映射的 `=>` 左边，它选择名为 `value` 的矩阵 |
# | `c.value` | `c.data.value` 的简写，这一格的数是 3 |
# | `Source(:value)` | 从当前图层的主矩阵逐格取值的规则 |
#en | Expression | Meaning here |
#en |:---|:---|
#en | `(value=A, returned=R)` | Name the two matrices `value` and `returned` |
#en | `D.value` | The entire main matrix `A` |
#en | `:value` | A Julia symbol representing a name. On the left of a mapping’s `=>` it selects the matrix named `value` |
#en | `c.value` | Short for `c.data.value`, which is 3 in this cell |
#en | `Source(:value)` | A rule for reading the main matrix of the current layer one cell at a time |
#
# 例如 `color=:value => Scale()` 展开为 `color=Source(:value) => Scale()`。左边的数据源给出订单数，右边的尺度把它换成色板上的位置。单独写 `color=:teal` 会固定填色。参见[映射中的三种符号](../glyphs/encoding.md)。
#en For example, `color=:value => Scale()` expands to `color=Source(:value) => Scale()`. The source on the left supplies a count. The scale on the right converts it to a position on the palette. Writing `color=:teal` sets a constant fill. See [mapping syntax](../glyphs/encoding.md).
#
# ## 三种 Source 写法
#en ## Three ways to write a Source
#
# 创建 `Source` 时至少要传一个矩阵名或一个函数，不能直接写 `Source()`。下面三种写法分别读取原值、转换单值、组合整格信息。
#en A `Source` needs a matrix name or a function. An empty call `Source()` is invalid. These three forms read an entry unchanged, transform a single entry or combine several fields of a cell.

orders = Source(:value)
root_orders = Source(:value, sqrt)
net = Source(c -> c.value - c.data.returned)

# 第一种读到 3。第二种把 3 交给 `sqrt`，得到约 1.73。第三种把整格交给函数，得到 `3 - 1 = 2`。若只想看退单量，写 `Source(:returned)` 即可。
#en The first reads 3. The second passes 3 to `sqrt` and yields about 1.73. The third passes the whole cell to a function and yields `3 - 1 = 2`. For the return count alone, use `Source(:returned)`.
#
# **怎样读季度目标？** `Source(:target)` 会查找名为 `target` 的矩阵。这里的 `target` 是行字段，要从 `c.rowdata.target` 读取。先用刚才查到的 `c` 试算，再把函数交给 `Source`。
#en **How do we read the target?** `Source(:target)` would look for a matrix called `target`. Our target is a row field, available as `c.rowdata.target`. Try the calculation on the cell we looked up, then give the function to `Source`.

progress(c) = c.value / c.rowdata.target
ratio = Source(progress)
@assert progress(c) == 0.75 && net.transform(c) == 2 && root_orders.transform(c.value) == sqrt(3) # hide
progress(c)  # 0.75

# ## 从达成率到气泡直径
#en ## From progress to bubble diameter
#
# 用 `size=ratio => Scale(domain=(0, 1))` 把达成率从 0 到 1 对应到气泡直径。再用文字层写出百分数。这里比较的是直径，South 的 Q3 气泡直径占格子短边的四分之三。
#en Map progress from 0 to 1 to bubble diameter with `size=ratio => Scale(domain=(0, 1))`. Add a text layer for the percentages. Compare diameters here. The bubble for South in Q3 spans three quarters of the shorter cell side.

chart, axis, dots = matrixplot(D; glyph=Bubble(),
    encode=(size=ratio => Scale(domain=(0, 1)), color=:skyblue2),
    gridvisible=true, gridcolor=:gray85, figure=(size=(540, 350),))
percent(c) = string(round(Int, 100 * progress(c)), "%")
matrixplot!(dots; glyph=NumberGlyph(),
    encode=(text=percent, color=:midnightblue, fontsize=18))
@assert percent(c) == "75%" && 0.75 in dots.encoded[].sizes # hide
chart
save("order_progress.png", chart); # hide

# ![North 依次达到目标的 33%、0%、100%，South 为 25%、100%、75%。右下角标出 75%](order_progress.png)
#en ![North reaches 33%, 0% and 100% of target. South reaches 25%, 100% and 75%. The bottom-right cell reads 75%.](../../../../generated/guide/contexts/order_progress.png)
#
# 试着把 `ratio` 换成 `orders`，同时把 `domain` 改成 `(0, 6)`。现在 3 笔订单对应一半的直径。文字层仍按 `progress` 计算，所以还会显示 75%。更多换算方法见[内置尺度](../glyphs/scales.md)。
#en Try replacing `ratio` with `orders` and setting `domain=(0, 6)`. Three orders now give half the available diameter. The text layer still uses `progress`, so the label stays at 75%. See [built-in scales](../glyphs/scales.md) for other conversions.
#
# ## Source 的三个字段
#en ## The three fields of a Source
#
# | 字段 | 命名矩阵源 `orders` | 上下文源 `ratio` |
# |:---|:---|:---|
# | `name` | `:value`，选择矩阵 | `nothing`，函数自行读字段 |
# | `transform` | 默认 `identity`，接收单个矩阵值 | `progress`，接收当前格子 |
# | `scope` | 默认 `:all`，可改为 `:stored` 或 `:nonzero` | 只支持 `:all` |
#en | Field | Named source `orders` | Context source `ratio` |
#en |:---|:---|:---|
#en | `name` | `:value` selects the matrix | `nothing` because the function reads the fields |
#en | `transform` | Defaults to `identity` and takes a single entry | `progress` takes a cell |
#en | `scope` | Defaults to `:all`, also accepts `:stored` or `:nonzero` | Only `:all` is supported |
#
# `scope` 影响自动尺度统计。`:all` 考虑全表，在稀疏矩阵上 `:stored` 只考虑已存储的位置，`:nonzero` 排除变换前的零值。命名矩阵源会跳过缺失和非有限值。写上下文函数时要自己处理可能缺失的字段。选择哪些格子画出来用[掩膜](../glyphs/masks.md)。
#en `scope` controls the sample for automatic scales. Use `:all` for the full table, `:stored` for stored entries of a sparse matrix, or `:nonzero` to exclude zeros before transformation. Named sources skip missing and nonfinite values. Handle missing fields yourself in a context function. Use a [mask](../glyphs/masks.md) to select which cells to draw.

nonzero_orders = Source(:value; scope=:nonzero)
@assert orders.name === :value && orders.transform === identity && orders.scope === :all # hide
@assert isnothing(ratio.name) && ratio.transform === progress && ratio.scope === :all # hide
@assert nonzero_orders.scope === :nonzero && !applicable(Source) # hide
(nonzero_orders.name, nonzero_orders.scope)  # (:value, :nonzero)

# ## 我的函数会收到什么
#en ## What does my function receive?
#
# 形参叫 `c`、`cell` 还是 `x` 都由你决定。看函数放在哪个位置，就知道 MatrixMakie 会传入什么。
#en Choose any argument name, such as `c`, `cell` or `x`. Where you pass the function determines what MatrixMakie supplies.
#
# | 写法 | 函数接收的对象 |
# |:---|:---|
# | `Source(:value, x -> …)` | 主矩阵的单个值 `x` |
# | `Source(c -> …)`、`encode=(color=c -> …,)` | [当前单元格](metadata.md)。前者算出观测值，后者直接返回颜色 |
# | `mask=Where(c -> …)`、`Scale(by=c -> …)` | 单元格。掩膜判断是否绘制，`by` 返回统计分组的键 |
# | `blockmask=Where(b -> …)` | [矩阵块](../axes/blocks.md)。可读 `b.rows`、`b.originalcols`、`b.rowgroup` 等布局信息，没有 `b.value` |
# | `rowgap=e -> …` | [两块之间的边界](../axes/gaps.md)。读 `e.before`、`e.after`、`e.data`，返回间距 |
# | `glyph=f` | `f(pen; …)` 的第一个参数是[局部绘图上下文](../glyphs/custom_glyphs.md)，图元参数通过关键字传入 |
#en | Expression | What the function receives |
#en |:---|:---|
#en | `Source(:value, x -> …)` | One entry `x` from the main matrix |
#en | `Source(c -> …)`, `encode=(color=c -> …,)` | The [current cell](metadata.md). The first produces an observation and the second returns a color directly |
#en | `mask=Where(c -> …)`, `Scale(by=c -> …)` | A cell. The mask decides whether to draw it and `by` returns a group key for statistics |
#en | `blockmask=Where(b -> …)` | A [matrix block](../axes/blocks.md) with layout fields such as `b.rows`, `b.originalcols` and `b.rowgroup`. There is no `b.value` |
#en | `rowgap=e -> …` | A [boundary between blocks](../axes/gaps.md). Read `e.before`, `e.after` and `e.data` and return a distance |
#en | `glyph=f` | The first argument in `f(pen; …)` is the [local drawing context](../glyphs/custom_glyphs.md). Glyph parameters arrive as keywords |
#
# ## 从其他入口取数据
#en ## Other ways to access data
#
# - [块与间隙](../axes/gaps.md)　`matrixblocks(p)[i, j]` 查显示块。`LevelGaps` 按字段定间距。`rowgaps(p)`、`colgaps(p)` 查已经排好的间隙，`gapat` 按坐标反查。
# - [整行或整列](../axes/marginals.md)　令 `a = axisvars(p, :row)`。`axismeta(a, :target)[]` 按显示顺序取目标，`axisstat(sum, a, :value)[]` 给出本层各行总和。`gapvars` 提供间隙位置。`[]` 读取当前值，传给 Makie 绘图时保留节点本身即可跟随更新。
# - [鼠标拾取](../axes/picking.md)　`mousecell(p)` 按位置查这一层。`pickcell(p)` 命中时，从 `hit.layer` 和 `hit.cell` 读出图元所属的层和格子。两者都可能返回 `nothing`。
# - [图例样本](../legends/samples.md)　`GlyphLegend` 的 `cells` 可读取真实行列信息，`values` 配合 `fixed` 提供矩阵字段，`samples` 直接给出最终参数。本例需要行目标，选 `cells` 就能重用 `progress`。
#en - [Blocks and gaps](../axes/gaps.md)　`matrixblocks(p)[i, j]` looks up a displayed block. `LevelGaps` assigns spacing by field. Inspect the resulting strips with `rowgaps(p)` and `colgaps(p)`, or find them by coordinate with `gapat`.
#en - [Whole rows or columns](../axes/marginals.md)　Set `a = axisvars(p, :row)`. Read targets in display order with `axismeta(a, :target)[]` and this layer’s row totals with `axisstat(sum, a, :value)[]`. Use `gapvars` for gap positions. Append `[]` for current values or pass the nodes directly to Makie for reactive updates.
#en - [Mouse picking](../axes/picking.md)　`mousecell(p)` looks up a position in this layer. When `pickcell(p)` finds a glyph, `hit.layer` and `hit.cell` identify its layer and cell. Both queries can return `nothing`.
#en - [Legend samples](../legends/samples.md)　With `GlyphLegend`, use `cells` for real row and column data, `values` with `fixed` for matrix fields or `samples` for final parameters. Use `cells` here so `progress` can read each row’s target.
#
# API 速查　[`Source`](@ref) · [`Scale`](@ref) · [`Where`](@ref) · [`GlyphLegend`](@ref)
#en API reference　[`Source`](@ref) · [`Scale`](@ref) · [`Where`](@ref) · [`GlyphLegend`](@ref)
