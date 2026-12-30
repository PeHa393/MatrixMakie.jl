# # 实例 · 行列元数据与稀疏矩阵
#en # Example · Metadata and sparse matrices
#
# 把[六格订单表](../contexts/metadata.md)的读法用到 8 个样本、10 个指标上。每格有一份偏差和一个标记，每行有样本名和展示权重，每列有指标名和分组。`MatrixData` 把这些信息放在一起，按原始行列索引取数。
#en Apply the same lookups as in the [six-cell example](../contexts/metadata.md) to 8 samples and 10 features. Each cell has a deviation and a flag. Each row has a sample name and a display weight. Each column has a feature name and a group. `MatrixData` keeps them together and looks them up by original row and column.
#
# ## 单矩阵和命名矩阵组
#en ## One matrix or several named matrices

using CairoMakie, MatrixMakie, Random, Statistics, Printf

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
flag = abs.(A) .>= 0.90

single = MatrixData(A)
pair = MatrixData(value=A, flag=flag)
@assert single.value === pair.value === A

# `MatrixData(A)` 把主矩阵命名为 `:value`。多份矩阵必须包含 `value`，其余名称自定。每份矩阵都要非空、尺寸相同，并使用从 1 开始的标准索引。这里 `flag` 也是 8 行 10 列，标记绝对值至少为 `0.90` 的位置。
#en `MatrixData(A)` names the main matrix `:value`. A collection must include `value`. Choose the other names freely. All matrices must be nonempty, use standard one-based indices and have the same dimensions. Here `flag` is also 8 by 10 and marks magnitudes of at least `0.90`.
#
# 不传位置参数时，所有关键字都表示矩阵。要同时传入行列信息，把命名元组 `(value=A, flag=flag)` 放在第一个位置，元数据写在分号后。
#en With no positional argument, every keyword names a matrix. To include metadata, pass `(value=A, flag=flag)` as the first argument and put metadata after the semicolon.
#
# ## 用字段指定标签与权重
#en ## Choose fields for labels and weights

r = mean.(eachrow(A))
s = mean.(eachcol(A))
rows = (sample=string.("S", 1:8), weight=[1.5, 1, 1, 1, 1, 1, 1, 1])
cols = (feature=string.("F", 1:10), negative=s .< 0)
D = MatrixData((value=A, flag=flag);
    rowdata=rows, coldata=cols,
    rownames=:sample, colnames=:feature, rowweights=:weight);

# `rowdata` 和 `coldata` 都是由向量组成的命名元组。每个字段按原始顺序排列，行字段长度为 8，列字段长度为 10。单字段元组也要写逗号，如 `(sample=names,)`。
#en `rowdata` and `coldata` are named tuples of vectors. Each vector follows the original order, with length 8 for rows or 10 for columns. Keep the trailing comma in a single-field tuple such as `(sample=names,)`.
#
# 字段名本身没有默认用途。`rownames=:sample` 引用样本名，`rowweights=:weight` 让 S1 的行高是其他行的 1.5 倍。也可以直接传 `rownames=rows.sample`。权重必须有限且大于 0，默认都是 1。字段引用会随[元数据更新](updates.md)改变。
#en Field names have no automatic role. `rownames=:sample` uses sample labels. With `rowweights=:weight`, S1 is 1.5 times as tall as the other rows. Direct vectors such as `rownames=rows.sample` work too. Weights must be finite and positive and default to 1. Field references follow [metadata updates](updates.md).
#
# ## 在同一个格子里读多个字段
#en ## Read several fields in one cell
#
# `c.value` 等同于 `c.data.value`。气泡用它决定大小和颜色，文字层用 `c.data.flag` 选择标注位置。列分组直接引用 `:negative`，排序后，同组指标相邻。
#en `c.value` is shorthand for `c.data.value`. The bubbles use it for size and color. The text layer uses `c.data.flag` to select labels. Group columns by `:negative` so that features in each group are adjacent after sorting.

L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=:negative, rowgap=0.25, colgap=0.25)
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
matrixplot!(p; glyph=NumberGlyph(), mask=Where(c -> c.data.flag),
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=14, color=:white))
fig
save("metadata.png", fig); # hide

# ![第三行 S1 较高，带标记的气泡内有白色数值，S1 的 F10 为负 0.92](metadata.png)
#en ![The third row, S1, is taller. White labels show flagged values including minus 0.92 at S1 and F10.](../../../../generated/guide/axes/metadata.png)
#
# S1 的 F10 现在位于第三行第三列。`c.rowdata.weight` 只读取该行的权重。`c.coldata.negative` 表示整列均值是否为负。
#en F10 in S1 appears at row 3, column 3. `c.rowdata.weight` reads only that row’s weight. `c.coldata.negative` tells us whether the whole column has a negative mean.

c = cellat(p, cellcenter(p, 3, 3))
@assert (c.value, c.data.flag) == (-0.92, true)
@assert (c.rowdata.weight, c.coldata.negative) == (1.5, true)

# 在[多级间距示例](gaps.md)中，字段也按原始行号存储。排序后 S6 紧挨 S1。`group` 从 A 变到 B，形成块边界。依次比较地区、校区和班级，前两项相同，班级决定距离。建图后两轴字段名集合固定，需要的字段应事先给齐。
#en In the [hierarchical spacing example](gaps.md), store fields by input row. Sorting places S6 next to S1. The change of `group` from A to B creates a boundary. Region and campus agree, so team determines its width. Supply the fields up front because the field names on each axis are fixed at creation.
#
# | 原始行 | 样本 | 组 | 地区 | 校区 | 班级 |
# |---|---|---|---|---|---|
# | 6 | S6 | A | east | 1 | u |
# | 1 | S1 | B | east | 1 | v |
#en | Input row | Sample | Group | Region | Campus | Team |
#en |---|---|---|---|---|---|
#en | 6 | S6 | A | east | 1 | u |
#en | 1 | S1 | B | east | 1 | v |
#
# ## 稀疏输入
#en ## Sparse input
#
# 如果只保留带标记的偏差，可以把其余位置置零，转成稀疏矩阵。沿用同一套标签、行高与排序。`Nonzero(:value)` 筛出有限非零值，空白处仍保留行列位置。
#en To retain only flagged deviations, replace the other entries with zeros and convert to a sparse matrix. Keep the same labels, heights and order. `Nonzero(:value)` selects finite, nonzero entries. Blank cells keep their positions.

using SparseArrays

S = sparse(ifelse.(flag, A, 0.0))
sparse_data = MatrixData(S; rowdata=rows, coldata=cols,
    rownames=:sample, colnames=:feature, rowweights=:weight)
fig2, ax2, q = matrixplot(sparse_data; layout=L, glyph=Bubble(), mask=Nonzero(:value),
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    colormap=:RdBu, gridvisible=true, figure=(size=(680, 550),))
@assert cellat(q, cellcenter(q, 1, 1)).value == 0
@assert cellat(q, cellcenter(q, 3, 3)).value == -0.92
fig2
save("sparse.png", fig2); # hide

# ![稀疏气泡图只保留上一张图中带有数字的红蓝气泡](sparse.png)
#en ![The sparse matrix retains only the red and blue bubbles labeled in the previous plot.](../../../../generated/guide/axes/sparse.png)
#
# 掩膜只选择绘制位置，自动尺度默认仍考虑整张矩阵。若统计时也要排除零，可将映射的数据源写为 `Source(:value; scope=:nonzero)`。稀疏矩阵中显式存储的 0 也会被排除。
#en A mask selects what to draw. Automatic scales still consider the entire matrix by default. Use `Source(:value; scope=:nonzero)` in a mapping to exclude zeros from the statistics as well, including explicitly stored zeros.
#
# API 速查　[`MatrixData`](@ref) · [`Nonzero`](@ref) · [`Source`](@ref)
#en API reference　[`MatrixData`](@ref) · [`Nonzero`](@ref) · [`Source`](@ref)
