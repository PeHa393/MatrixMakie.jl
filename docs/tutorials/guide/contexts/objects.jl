# # 从矩阵到图层
#en # From a matrix to plot layers
#
# 先画一张订单热图，再在格子里写上订单数，最后用橙圈标出有退单的地方。看右下角，数字 3 和圆圈来自两张不同的表。
#en Start with a heatmap of orders. Add the counts, then circle any cell with a return. In the bottom-right cell, the number 3 and the orange ring come from different tables.
#
# ![South 在 Q3 有 3 笔订单，橙圈表示其中有退单](order_layers.png)
#en ![South has three orders in Q3. The orange ring indicates a return.](../../../../generated/guide/contexts/order_layers.png)
#
# ## 画一张热图
#en ## Draw a heatmap
#
# 每行是一个地区，每列是一个季度。第二行第三列的 `A[2, 3]` 是 South 在 Q3 的订单数。
#en Each row is a region and each column a quarter. The entry `A[2, 3]` counts orders in South during Q3.

using CairoMakie, MatrixMakie

A = [2 0 6
     1 4 3]
fig, ax, p = matrixplot(A)
@assert p isa MatrixPlot && cellat(p, cellcenter(p, 2, 3)).value == 3 # hide

# `matrixplot` 是绘图函数。把返回结果拆开，`fig` 是整张画布，`ax` 是 Makie 坐标轴，`p` 是轴上的一个 `MatrixPlot` 图层。要保存整张图用 `save("orders.png", fig)`，要查询这一层的布局用 `matrixlayout(p)`。
#en `matrixplot` is the drawing function. Unpack its result into the figure `fig`, the Makie axis `ax` and a `MatrixPlot` layer `p` on that axis. Save the figure with `save("orders.png", fig)` or inspect the layer’s layout with `matrixlayout(p)`.
#
# ## 分开设置数据和布局
#en ## Set the data and layout separately
#
# 直接传 `A` 就有默认布局。现在给两行取名，为每个地区添一个季度目标，再给列加上季度标签。`rowdata` 和 `coldata` 保存这些资料，`rownames=:region` 和 `colnames=:quarter` 选出用作标签的字段。
#en Passing `A` gives you a default layout. Now name the two rows, give each region a quarterly target and label the columns by quarter. Store these fields in `rowdata` and `coldata`. Choose which fields to display with `rownames=:region` and `colnames=:quarter`.

D = MatrixData(A;
    rowdata=(region=["North", "South"], target=[6, 4]),
    coldata=(quarter=["Q1", "Q2", "Q3"],),
    rownames=:region, colnames=:quarter)
L = MatrixLayout(D)
fig, ax, p = matrixplot(D; layout=L, colormap=[:aliceblue, :skyblue2],
    gridvisible=true, gridcolor=:white, gridwidth=2, figure=(size=(500, 290),))
@assert D.value === A && matrixlayout(p) === L # hide

# | 变量 | 回答的问题 | 在这里试一下 |
# |:---|:---|:---|
# | `D` · `MatrixData` | 存了哪些数据？ | `D.value[2, 3]` 是 3，`D.rowdata.target[2]` 是 4 |
# | `L` · `MatrixLayout` | 格子排在哪里？ | `cellcenter(L, 2, 3)` 给出格心坐标。默认从上到下排两行，从左到右排三列 |
# | `p` · `MatrixPlot` | 要查哪一层？ | `cellat(p, cellcenter(L, 2, 3)).value` 读回 3 |
#en | Variable | Question | Try it here |
#en |:---|:---|:---|
#en | `D` · `MatrixData` | What data do I have? | `D.value[2, 3]` is 3 and `D.rowdata.target[2]` is 4 |
#en | `L` · `MatrixLayout` | Where is each cell? | `cellcenter(L, 2, 3)` gives its center. Rows run down and columns run across by default |
#en | `p` · `MatrixPlot` | Which layer am I querying? | `cellat(p, cellcenter(L, 2, 3)).value` reads back 3 |
#
# ## Layer 保存画法，MatrixPlot 代表画出的图层
#en ## Reuse a Layer and query a MatrixPlot
#
# 用 `NumberGlyph()` 写数字。`c` 代表[当前单元格](metadata.md)，`c -> string(c.value)` 把这一格的订单数转成文字。把这套画法存成 `Layer`，以后还可以用在另一张表上。
#en Use `NumberGlyph()` for the labels. Here `c` stands for the [current cell](metadata.md), and `c -> string(c.value)` converts its count to text. Save the drawing options in a `Layer` to reuse them with another table.

labels = Layer(NumberGlyph();
    encode=(text=c -> string(c.value), color=:midnightblue, fontsize=23))
q = matrixplot!(p, labels);

# `labels` 保存配置，`q` 是新画出的文字层。调用时显式指定的关键字会覆盖配置中的同名选项。把已有图层 `p` 传给 `matrixplot!`，文字就会沿用热图的数据和位置。
#en `labels` holds the options. The new text layer is `q`. Explicit keywords in the call override matching options in the specification. Passing `p` to `matrixplot!` gives the text layer the same data and positions as the heatmap.
#
# 退单数单独存在 `R` 中。这次把它传给 `matrixplot!`，让第三层 `r` 在退单数非零的格子画圈。`0.66cs` 表示圆的直径占格子短边的 66%。
#en The matrix `R` counts returns. Pass it to `matrixplot!` so the third layer `r` circles cells with a nonzero return count. A diameter of `0.66cs` spans 66% of the shorter cell side.

R = [0 0 1
     0 1 1]
r = matrixplot!(p, R; glyph=Bubble(), mask=Nonzero(:value),
    encode=(size=0.66cs, color=:transparent, strokecolor=:darkorange3, strokewidth=3px))
fig
save("order_layers.png", fig); # hide
@assert matrixlayout(p) === matrixlayout(q) === matrixlayout(r) # hide

# ## 三层共用什么
#en ## What the three layers share
#
# 同一组图层的**矩阵上下文**管理布局、行列资料、刻度和网格。每层的**数据绑定**决定它读哪份矩阵，以及替换矩阵时哪些层一起变化。这里有一个上下文、两份绑定、三个图层。
#en The **matrix context** manages the layout, row and column metadata, ticks and grid for a group of layers. A **data binding** determines which matrices a layer reads and which layers update together. Here we have one context, two bindings and three layers.
#
# ```text
# 同一矩阵 · 布局 L、地区名、季度目标、季度名
# ├── 订单 A
# │   ├── p  热图底色
# │   └── q  订单数字
# └── 退单 R
#     └── r  橙色圆圈
# ```
#en ```text
#en One matrix · Layout L, regions, targets and quarters
#en ├── Orders A
#en │   ├── p  Tile colors
#en │   └── q  Order counts
#en └── Returns R
#en     └── r  Orange rings
#en ```
#
# | 调用 | 矩阵上下文 | 数据绑定 |
# |:---|:---|:---|
# | `matrixplot(D)` | 新建画布、轴和上下文 | 新建，使用 `D` |
# | `matrixplot!(ax, D)` | 在已有轴上新建上下文 | 新建，使用 `D` |
# | `matrixplot!(p, labels)` | 加入 `p` 所在的上下文 | 与 `p` 共享订单表 |
# | `matrixplot!(p, R)` | 加入 `p` 所在的上下文 | 独立读取同尺寸的退单表 |
#en | Call | Matrix context | Data binding |
#en |:---|:---|:---|
#en | `matrixplot(D)` | New figure, axis and context | New binding to `D` |
#en | `matrixplot!(ax, D)` | New context on an existing axis | New binding to `D` |
#en | `matrixplot!(p, labels)` | Join the context of `p` | Share the orders with `p` |
#en | `matrixplot!(p, R)` | Join the context of `p` | Separate binding to returns of the same shape |
#
# 在同一个格心分别问三层。`cellat` 返回指定图层在该位置的单元格。每次更新后重新查询，就能看到最新结果。
#en Query all three layers at one point. `cellat` returns the cell of the specified layer at that position. Query again after each update to read the latest values.

xy = cellcenter(p, 2, 3)
layers = (p, q, r)
values_at() = map(t -> cellat(t, xy).value, layers)
targets() = map(t -> cellat(t, xy).rowdata.target, layers)
@assert values_at() == (3, 3, 1) && targets() == (4, 4, 4) # hide
values_at()   # (3, 3, 1)

# 把 South 在 Q3 的订单数改成 5，文字和底色一起更新。再从退单层把 South 的目标改成 7。
#en Change the order count for South in Q3 to 5. The label and fill update together. Then set South’s target to 7 through the returns layer.

A2 = copy(A)
A2[2, 3] = 5
updatedata!(p; value=A2)
@assert values_at() == (5, 5, 1) && targets() == (4, 4, 4) # hide
values_at()   # (5, 5, 1)

updatemeta!(r; rowdata=(target=[6, 7],))
@assert values_at() == (5, 5, 1) && targets() == (7, 7, 7) # hide
targets()  # (7, 7, 7)

# `p` 和 `q` 读到新的订单数，`r` 仍有 1 笔退单。地区目标属于共享的行资料，所以三层都读到 7。更多用法见[建图与叠层](../axes/layers.md)和[更新、显隐与删除](../axes/updates.md)。
#en Layers `p` and `q` see the new order count. Layer `r` still has one return. All three see 7 because the target belongs to the shared row metadata. See [adding layers](../axes/layers.md) and [updating and removing layers](../axes/updates.md).
#
# 下一篇从原来的 3 笔订单重新开始，把两张表放进一份 [`MatrixData`](metadata.md)，在一次查询中读出订单和退单数。
#en Next, start again with the original three orders. Put both tables in one [`MatrixData`](metadata.md) to read orders and returns in a single query.
#
# API 速查　[`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`matrixplot`](@ref) · [`MatrixPlot`](@ref) · [`Layer`](@ref)
#en API reference　[`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`matrixplot`](@ref) · [`MatrixPlot`](@ref) · [`Layer`](@ref)
