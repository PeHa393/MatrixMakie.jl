# # 单元格与行列元数据
#en # Cells and row and column metadata
#
# South 在 Q3 有 3 笔订单、1 笔退单，季度目标是 4 笔。把 South 换到第一行后，怎样从图上找回这三个数？
#en South had 3 orders and 1 return in Q3 against a quarterly target of 4. If South moves to the first row, how can we recover all three numbers from the plot?
#
# ## 每格、每行、每列各存什么
#en ## What belongs to a cell, a row or a column?
#
# | 地区 | 每季目标 | Q1 订单 | Q2 订单 | Q3 订单 |
# |:---|:---|:---|:---|:---|
# | North | 6 | 2 | 0 | 6 |
# | South | 4 | 1 | 4 | **3** |
#en | Region | Quarterly target | Q1 orders | Q2 orders | Q3 orders |
#en |:---|:---|:---|:---|:---|
#en | North | 6 | 2 | 0 | 6 |
#en | South | 4 | 1 | 4 | **3** |
#
# 订单数和退单数每格各有一个，分别放进同尺寸矩阵 `A` 和 `R`。地区和目标每行各有一个，季度名每列一个。这些描述整行或整列的资料就是**行列元数据**。
#en Each cell has an order count and a return count, stored in two matrices of equal size, `A` and `R`. Each row has a region and a target. Each column has a quarter. We call these facts about an entire row or column **metadata**.

using CairoMakie, MatrixMakie

A = [2 0 6; 1 4 3]
R = [0 0 1; 0 1 1]
rows = (region=["North", "South"], target=[6, 4])
cols = (quarter=["Q1", "Q2", "Q3"],)
D = MatrixData((value=A, returned=R);
    rowdata=rows, coldata=cols,
    rownames=:region, colnames=:quarter)
@assert D.value === A && D.rowdata.target == [6, 4] && D.colnames == cols.quarter # hide

# - **每格**　`MatrixData(A)` 默认把 `A` 命名为 `value`。有多张矩阵时保留这个主名称，其余名称自定。这里 `returned` 也是一个数据层。多放一张矩阵不会自动多画一层图。
# - **每行和每列**　`rowdata` 和 `coldata` 是由向量组成的命名元组。按输入顺序，行字段各有 2 项，列字段各有 3 项。单字段的 `cols` 也要留末尾逗号。
#en - **Per cell**　`MatrixData(A)` names `A` as `value`. Keep that name for the main matrix and choose names for the others. Adding a second data field, `returned`, still lets us draw a single plot layer.
#en - **Per row and column**　`rowdata` and `coldata` are named tuples of vectors in input order. Row fields have 2 entries each and column fields have 3. Keep the trailing comma in the one-field tuple `cols`.
#
# 只提供矩阵时也可以写 `MatrixData(value=A, returned=R)`。没有位置参数时，所有关键字都用作矩阵名。要附加行列元数据，就像上面那样把矩阵组放在分号前面。
#en With matrices alone you can write `MatrixData(value=A, returned=R)`. Without a positional argument every keyword names a matrix. To add metadata, pass the named tuple of matrices before the semicolon as shown above.
#
# ## 行列元数据能用来做什么
#en ## What can row and column metadata do?
#
# 字段名由你决定，每个向量都从 1 开始索引。存入字段和指定用途是两步。上例把 `region` 和 `quarter` 选作标签，`target` 留给后面的达成率计算。因此，虽然 North 和 South 的目标分别是 6 和 4，两行仍然等高。
#en Choose your own field names and use one-based vectors. Storing a field and assigning it a role are separate steps. We chose `region` and `quarter` as labels and kept `target` for calculating progress. The rows are equally tall even though North and South have targets of 6 and 4.
#
# | 用途 | 行参数 | 列参数 | 省略时 |
# |:---|:---|:---|:---|
# | `MatrixData` 保存自定义字段，如目标、日期 | `rowdata` | `coldata` | 无自定义字段 |
# | `MatrixData` 指定刻度标签 | `rownames` | `colnames` | 原始行列号 |
# | `MatrixData` 指定行高、列宽的权重 | `rowweights` | `colweights` | 每项为 1 |
# | `MatrixLayout` 指定分组 | `rowgroups` | `colgroups` | 不分组 |
#en | Role | Rows | Columns | Default |
#en |:---|:---|:---|:---|
#en | Store custom fields such as targets or dates in `MatrixData` | `rowdata` | `coldata` | No custom fields |
#en | Set tick labels in `MatrixData` | `rownames` | `colnames` | Original indices |
#en | Set weights for row heights and column widths in `MatrixData` | `rowweights` | `colweights` | 1 for each entry |
#en | Group rows or columns in `MatrixLayout` | `rowgroups` | `colgroups` | No grouping |
#
# 标签、权重和分组都可以直接传向量，也可以用符号引用同一轴的字段。比如 `rownames=rows.region` 和 `rownames=:region` 起初显示相同。用 `updatemeta!` 替换 `region` 向量后，只有符号引用会跟随新向量。共享矩阵上下文的图层共用这些字段，建图后可以替换已有字段，不能增删或改名。见[元数据更新](../axes/updates.md)。
#en Labels, weights and groups accept a vector or a symbol naming a field on the same axis. For example, `rownames=rows.region` and `rownames=:region` initially show the same labels. When `updatemeta!` replaces the `region` vector, only the symbol follows the replacement. Layers in the same matrix context share these fields. You can replace existing fields after plotting, but cannot add, remove or rename them. See [metadata updates](../axes/updates.md).
#
# ## 交换两行，追踪同一格
#en ## Follow a cell as the rows swap
#
# `rowperm=[2, 1]` 表示先显示原来的第 2 行，再显示第 1 行。左图保留输入顺序，右图是新布局。两边橙框圈出的都是 `A[2, 3]`。
#en With `rowperm=[2, 1]`, original row 2 comes first and row 1 comes second. The left panel keeps the input order. The right panel uses the new layout. Both orange outlines mark `A[2, 3]`.

L = MatrixLayout(D; rowperm=[2, 1])
fig, ax, p = matrixplot(D; layout=L)
xy = cellcenter(p, 2, 3; index=:original)
c = cellat(p, xy)
@assert xy == cellcenter(p, 1, 3) # hide
@assert (c.i, c.j, c.row, c.col) == (2, 3, 1, 3) # hide
(c.i, c.j, c.row, c.col)  # (2, 3, 1, 3)

# ```@setup metadata
# let
#     f = Figure(size=(760, 245), fontsize=18)
#     for (k, layout) in enumerate((MatrixLayout(D), L))
#         a = Axis(f[1,k]; title=k == 1 ? "rowperm = [1, 2]" : "rowperm = [2, 1]",
#                  titlesize=18, limits=(0, 3, 0, 2))
#         t = matrixplot!(a, D; layout, matrixticks=true, colormap=[:aliceblue, :skyblue2],
#                         gridvisible=true, gridcolor=:white, gridwidth=2)
#         matrixplot!(t; glyph=NumberGlyph(), encode=(text=c -> string(c.value), color=:midnightblue, fontsize=22))
#         poly!(a, cellrect(t, 2, 3; index=:original); color=:transparent, strokecolor=:darkorange3, strokewidth=6)
#         @assert cellat(t, cellcenter(t, 2, 3; index=:original)).value == 3
#     end
#     save("order_positions.png", f)
# end
# ```
#
# ![交换两行后，South 在 Q3 的橙框从右下移到右上，框内仍是 3](order_positions.png)
#en ![When the rows swap, South in Q3 moves from bottom right to top right. The outlined value stays 3.](../../../../generated/guide/contexts/order_positions.png)
#
# `cellcenter` 默认接收显示行列号。指定 `index=:original` 以后，它从原始行列号找到格心坐标 `xy`。`cellat(p, xy)` 再从坐标查回图层 `p` 的**单元格上下文**。这里把它叫作 `c`。落在间隙或矩阵外时会得到 `nothing`。
#en `cellcenter` takes display indices by default. Pass `index=:original` to get the center `xy` from the original indices. Then `cellat(p, xy)` looks up the **cell context** for layer `p` at that point. We call it `c`. A gap or a point outside the matrix gives `nothing`.
#
# ## 从 c 读取数据
#en ## Read data from c
#
# 先查整份数据，再查这一格。`D.rowdata.target` 按原序保留两个目标，`c.rowdata.target` 只给出 South 的目标。
#en Compare the full data with one cell. `D.rowdata.target` keeps both targets in input order. `c.rowdata.target` gives just the target for South.

D.rowdata.target                         # [6, 4]
(c.rowdata.region, c.coldata.quarter)     # ("South", "Q3")
(c.value, c.data.returned, c.rowdata.target)  # (3, 1, 4)
@assert c.value == c.data.value == D.value[2, 3] == 3 # hide
@assert (c.data.returned, c.rowdata.target) == (1, 4) # hide
@assert c.rowname == c.rowdata.region == "South" && c.colname == c.coldata.quarter == "Q3" # hide

# 在 Julia 里用 `propertynames` 查看可用属性。`c.data` 的名字来自矩阵组，`c.rowdata` 和 `c.coldata` 的名字来自你提供的字段。
#en Use `propertynames` in Julia to discover available properties. The names in `c.data` come from the matrices. Those in `c.rowdata` and `c.coldata` come from the metadata you supplied.

propertynames(c.data)      # (:value, :returned)
propertynames(c.rowdata)   # (:region, :target)
propertynames(c.coldata)   # (:quarter,)
propertynames(c)
@assert propertynames(c.data) == (:value, :returned) && propertynames(c.rowdata) == (:region, :target) # hide
@assert propertynames(c.coldata) == (:quarter,) && length(propertynames(c)) == 16 # hide
@assert (c.width, c.height, c.rowweight, c.colweight) == (1, 1, 1, 1) && isnothing(c.rowgroup) && isnothing(c.colgroup) # hide

# | 这 16 个属性分成七组 | South × Q3 的结果 |
# |:---|:---|
# | `c.value`、`c.data` | 主值 3，以及包含 `value=3` 和 `returned=1` 的整格数据 |
# | `c.i`、`c.j` | 原始行列号 `(2, 3)` |
# | `c.row`、`c.col` | 显示行列号 `(1, 3)` |
# | `c.rowdata`、`c.coldata` | 该行有 `region` 和 `target`，该列有 `quarter` |
# | `c.rowname`、`c.colname` | 选作标签的 `"South"` 和 `"Q3"` |
# | `c.rowweight`、`c.colweight`、`c.rowgroup`、`c.colgroup` | 两个权重默认都是 1。未分组时两个组名都是 `nothing` |
# | `c.width`、`c.height` | 数据坐标中的宽和高，这里都是 1。屏幕上的尺寸见[局部长度单位](../glyphs/units.md) |
#en | The 16 properties in seven groups | Result for South × Q3 |
#en |:---|:---|
#en | `c.value` and `c.data` | The main value 3 and the full cell data with `value=3` and `returned=1` |
#en | `c.i` and `c.j` | Original row and column `(2, 3)` |
#en | `c.row` and `c.col` | Display row and column `(1, 3)` |
#en | `c.rowdata` and `c.coldata` | This row has `region` and `target`. This column has `quarter` |
#en | `c.rowname` and `c.colname` | The chosen labels `"South"` and `"Q3"` |
#en | `c.rowweight`, `c.colweight`, `c.rowgroup` and `c.colgroup` | Both weights default to 1. Both groups are `nothing` on an ungrouped layout |
#en | `c.width` and `c.height` | Width and height in data coordinates, both 1. See [local units](../glyphs/units.md) for screen sizes |
#
# ## 用目标决定行高，按半年分列
#en ## Size rows by target and group quarters by half-year
#
# 现在让 `target` 兼作行权重。权重必须是有限的正实数，North 的行高就是 South 的 `6 / 4 = 1.5` 倍。给列增加 `half` 字段，Q1 和 Q2 属于上半年，Q3 属于下半年。
#en Now use `target` as the row weight too. Weights must be finite positive real numbers, so North is `6 / 4 = 1.5` times as tall as South. Add a column field called `half` to put Q1 and Q2 in the first half of the year and Q3 in the second.

quarters = (quarter=cols.quarter, half=["H1", "H1", "H2"])
weighted = MatrixData((value=A, returned=R);
    rowdata=rows, coldata=quarters,
    rownames=:region, colnames=:quarter, rowweights=:target)
layout = MatrixLayout(weighted; rowperm=[2, 1], colgroups=:half, colgap=0.2)
fig2, ax2, p2 = matrixplot(weighted; layout, matrixticks=true,
    figure=(size=(520, 260),), gridvisible=true, gridcolor=:white, gridwidth=2)
south = cellat(p2, cellcenter(p2, 2, 3; index=:original))
(south.rowname, south.rowweight, south.colgroup)  # ("South", 4, "H2")
@assert south.rowname == "South" && south.rowweight == south.rowdata.target == 4 # hide
@assert south.colgroup == south.coldata.half == "H2" && south.value == 3 # hide
@assert cellat(p2, cellcenter(p2, 1, 3; index=:original)).height == 1.5 * south.height # hide
save("order_weights.png", fig2) # hide

# ![上方 South 行高为 4，下方 North 行高为 6，Q2 与 Q3 之间留有间隙](order_weights.png)
#en ![South has height 4 above North with height 6. A gap separates Q2 and Q3.](../../../../generated/guide/contexts/order_weights.png)
#

# 分组只把显示顺序中相邻且同组的列合成一块。这里 `colgap=0.2` 在 Q2 和 Q3 之间留出间隙。如果用 `colperm=[1, 3, 2]` 把 Q3 移到中间，三个连续块就依次为 H1、H2、H1。分组不会自动排序。见[行列布局](../axes/layout.md)。
#en Grouping forms blocks from adjacent columns with the same group in display order. Here `colgap=0.2` leaves a gap between Q2 and Q3. Moving Q3 to the middle with `colperm=[1, 3, 2]` would give three blocks in order, H1, H2, H1. Grouping does not sort the columns. See [row and column layout](../axes/layout.md).
#
# ## 谁把 c 传给函数
#en ## Who passes c to a function?
#
# 刚才手动查询了一格。要对许多格子做相同的计算，可以写一个函数，先用手里的 `c` 试算。
#en We just looked up one cell by hand. To repeat a calculation across cells, write a function and test it on that cell.

net = cell -> cell.value - cell.data.returned
@assert net(c) == 2 # hide
net(c)  # 2

# `cell` 是形参，写作 `c -> c.value - c.data.returned` 一样有效。把函数交给 [`Source`](sources.md) 时，MatrixMakie 会逐格提供上下文。若数据或布局已更新，手动查询时要用当前坐标重新取格。
#en `cell` is the argument name. Writing `c -> c.value - c.data.returned` works just as well. Pass this function to [`Source`](sources.md) and MatrixMakie will supply each cell context. After changing data or layout, repeat manual lookups with the current coordinates.
#
# API 速查　[`MatrixData`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref)
#en API reference　[`MatrixData`](@ref) · [`cellcenter`](@ref) · [`cellat`](@ref)
