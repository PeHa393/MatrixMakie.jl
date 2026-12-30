---
---



# 矩阵与行列元数据 {#矩阵与行列元数据}

每格有一份偏差和一个标记，每行有样本名和展示权重，每列有指标名和分组。`MatrixData` 把这些信息放在一起，按原始行列索引取数。

## 单矩阵和命名矩阵组 {#单矩阵和命名矩阵组}

```julia
using CairoMakie, MatrixMakie, Random, Statistics, Printf

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
flag = abs.(A) .>= 0.90

single = MatrixData(A)
pair = MatrixData(value=A, flag=flag)
@assert single.value === pair.value === A
```


`MatrixData(A)` 把主矩阵命名为 `:value`。多份矩阵必须包含 `value`，其余名称自定。每份矩阵都要非空、尺寸相同，并使用从 1 开始的标准索引。这里 `flag` 也是 8 行 10 列，标记绝对值至少为 `0.90` 的位置。

不传位置参数时，所有关键字都表示矩阵。要同时传入行列信息，把命名元组 `(value=A, flag=flag)` 放在第一个位置，元数据写在分号后。

## 用字段指定标签与权重 {#用字段指定标签与权重}

```julia
r = mean.(eachrow(A))
s = mean.(eachcol(A))
rows = (sample=string.("S", 1:8), weight=[1.5, 1, 1, 1, 1, 1, 1, 1])
cols = (feature=string.("F", 1:10), negative=s .< 0)
D = MatrixData((value=A, flag=flag);
    rowdata=rows, coldata=cols,
    rownames=:sample, colnames=:feature, rowweights=:weight);
```


`rowdata` 和 `coldata` 都是由向量组成的命名元组。每个字段按原始顺序排列，行字段长度为 8，列字段长度为 10。单字段元组也要写逗号，如 `(sample=names,)`。

字段名本身没有默认用途。`rownames=:sample` 引用样本名，`rowweights=:weight` 让 S1 的行高是其他行的 1.5 倍。也可以直接传 `rownames=rows.sample`。权重必须有限且大于 0，默认都是 1。字段引用会随[元数据更新](updates.md)改变。

## 在同一个格子里读多个字段 {#在同一个格子里读多个字段}

`c.value` 等同于 `c.data.value`。气泡用它决定大小和颜色，文字层用 `c.data.flag` 选择标注位置。列分组直接引用 `:negative`，排序后，同组指标相邻。

```julia
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=:negative, rowgap=0.25, colgap=0.25)
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
matrixplot!(p; glyph=NumberGlyph(), mask=Where(c -> c.data.flag),
    encode=(text=c -> @sprintf("%.2f", c.value), fontsize=14, color=:white))
fig
```



![第三行 S1 较高，带标记的气泡内有白色数值，S1 的 F10 为负 0.92](metadata.png)


S1 的 F10 现在位于第三行第三列。`c.rowdata.weight` 只读取该行的权重。`c.coldata.negative` 表示整列均值是否为负。

```julia
c = cellat(p, cellcenter(p, 3, 3))
@assert (c.value, c.data.flag) == (-0.92, true)
@assert (c.rowdata.weight, c.coldata.negative) == (1.5, true)
```


## 稀疏输入 {#稀疏输入}

如果只保留带标记的偏差，可以把其余位置置零，转成稀疏矩阵。沿用同一套标签、行高与排序。`Nonzero(:value)` 筛出有限非零值，空白处仍保留行列位置。

```julia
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
```



![稀疏气泡图只保留上一张图中带有数字的红蓝气泡](sparse.png)


掩膜只选择绘制位置，自动尺度默认仍考虑整张矩阵。若统计时也要排除零，可将映射的数据源写为 `Source(:value; scope=:nonzero)`。稀疏矩阵中显式存储的 0 也会被排除。

API 速查　[`MatrixData`](/api#MatrixMakie.MatrixData) · [`Nonzero`](/api#MatrixMakie.Nonzero) · [`Source`](/api#MatrixMakie.Source)
