---
---



# 更新、显隐与删除 {#更新、显隐与删除}

气泡和星号共用偏差矩阵与阈值，菱形另读复核表。改动之前，先区分变的是某一层的外观、某一份矩阵，还是大家共用的行列信息。

## 准备两份数据绑定 {#准备两份数据绑定}

```julia
using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
T = fill(0.90, size(A))
R = Int.(A .<= -0.90)
rows = (name=string.("S", 1:8), weight=ones(8))
D = MatrixData((value=A, target=T); rowdata=rows, rownames=:name,
               colnames=string.("F", 1:10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)

fig, ax, dots = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
stars = matrixplot!(dots; glyph=Marker(:star5),
    mask=Where(c -> c.value >= c.data.target),
    encode=(size=0.40cs, color=:white))
review = matrixplot!(dots, R; glyph=Marker(:diamond), mask=Nonzero(:value),
    encode=(size=0.32cs, color=:gold, strokecolor=:white, strokewidth=1))
fig
```



![白星标记不小于 0.90 的正偏差，S1 的 F10 为红色气泡，带金色复核标记](before.png)


## 替换矩阵或通知原地修改 {#替换矩阵或通知原地修改}

用 `updatedata!` 替换数据。关键字形式只替换指定矩阵，其他矩阵保留。从 `stars` 把阈值降低到 `0.85`，`dots` 也读到新阈值，独立复核表不变。若同时收到多份新数据，可以一次传入 `value=B, target=T2`。

```julia
T2 = fill(0.85, size(A))
updatedata!(stars; target=T2)
xy = cellcenter(dots, 1, 10; index=:original)
@assert cellat(dots, xy).data.target == 0.85
@assert cellat(review, xy).value == 1
```


已经改了原数组的内容时，用 `notifydata!` 触发重新计算。指定字段可缩小通知范围，省略字段通知整份绑定。多份绑定一起改动时，每份选一个图层作为代表。

```julia
A[1, 6] = 0.85
notifydata!(dots, :value)
A[1, 10] = 0.95
R[1, 10] = 0
notifydata!(stars, review)
@assert cellat(stars, xy).value == 0.95
@assert cellat(review, xy).value == 0
```


S1 的 F6 从空格变成带星号的蓝色气泡，F10 从红色变成蓝色，复核标记消失。行列排序和分组仍按初始均值确定，替换数据不会自动重新排序。

完整替换用位置参数，例如 `updatedata!(review, R2)`。多矩阵绑定要带齐原有名称，如 `updatedata!(dots, (value=B, target=T2))`。`updatedata!(p; rowdata=M)` 中的 `rowdata` 也会被当成矩阵名。

## 更新共享行列信息 {#更新共享行列信息}

从独立的复核层加高 S1，再在原向量上改名，只通知 `:name`。三个图层的位置和刻度一起更新。行高改变后，重新查询格心。

```julia
weights = [1.5; ones(7)]
updatemeta!(review; rowdata=(weight=weights,), rowweights=:weight)
rows.name[1] = "S1a"
notifymeta!(dots; rowdata=(:name,))
@assert matrixlayout(stars).y.widths[3] == 1.5
@assert cellat(review, cellcenter(review, 3, 3)).rowname == "S1a"
fig
```



![第三行加高并改名为 S1a，F10 和 F6 两个蓝色气泡都带有白星](changed.png)


`updatemeta!` 可在同一次调用里改两侧的已有字段、标签和权重来源，省略项保留。建图后两侧的字段名集合固定。原地修改直接传入的标签或权重向量时，用 `notifymeta!(dots)` 通知全部共享元数据。

## 单层属性和整体显隐 {#单层属性和整体显隐}

用 `Makie.update!` 将星号改为只标记严格超过阈值的格子，暂时隐藏菱形。`matrixvisible!` 控制整组矩阵图层和共享网格，重新显示整组时保留各层自己的开关。

```julia
Makie.update!(stars; mask=Where(c -> c.value > c.data.target))
Makie.update!(review; visible=false)
matrixvisible!(dots, false)
matrixvisible!(stars, true)
@assert !review.visible[]
```


`Makie.update!(p; encode=...)` 会替换整组映射，需要一并传入想保留的通道。整组显隐不会隐藏原生 Axis 的标签或轴上的其他 Makie 图。

## 同时改变尺寸和布局 {#同时改变尺寸和布局}

如果只想放大上半部分，用[坐标轴范围](grid.md)就够了。如果还要让统计量只使用这四个样本，可以暂时切换到子矩阵。先保存当前布局，按显示顺序取前四行的原始行号。每个绑定都要提交新尺寸的数据，包括隐藏的复核层。`dots` 和 `stars` 只选一个。

```julia
full = matrixlayout(dots)
keep = full.y.perm[1:4]
subset = MatrixData((value=A[keep, :], target=T2[keep, :]);
    rowdata=(name=rows.name[keep], weight=weights[keep]),
    rownames=:name, rowweights=:weight, colnames=D.colnames)
small = MatrixLayout(subset; colperm=full.x.perm, colgroups=s .< 0, colgap=0.25)
updatedata!(dots => subset, review => R[keep, :]; layout=small)
@assert matrixlayout(stars) === matrixlayout(review) === small
@assert length(small.y.centers) == 4
```


恢复全部 8 个样本和刚才保存的布局，再显示复核层。S1a 的 F6 恰好等于 `0.85`，严格大于的规则让它不再显示星号。

```julia
D2 = MatrixData((value=A, target=T2);
    rowdata=(name=rows.name, weight=weights), rownames=:name,
    rowweights=:weight, colnames=D.colnames)
updatedata!(dots => D2, review => R; layout=full)
Makie.update!(review; visible=true)
@assert matrixlayout(stars) === matrixlayout(review) === full
fig
```



![恢复八行十列后，S1a 的 F10 仍有白星，F6 只显示蓝色气泡](resized.png)


同一次提交中的图层必须来自同一组矩阵，不能重复指定同一绑定。已有显式排序若不再匹配新尺寸，需要一起给出新布局。替换前的结构校验失败会保留原状态。调用前已做的原地修改无法撤销，提交后自定义函数抛错也不保证回滚。

## 删除一层或整组矩阵 {#删除一层或整组矩阵}

最后两步会移除图形，需要保留上图时先保存。删除最早创建的 `dots` 后，`stars` 仍持有偏差和阈值，网格和布局仍可使用。

```julia
delete!(ax, dots)
@assert cellat(stars, cellcenter(stars, 3, 3)).value == 0.95
deletematrix!(stars)
```


`deletematrix!` 删除这组矩阵的所有剩余图层，留下 `ax` 和无关的 Makie 图。删除后请勿再用旧图层查询、追加或更新。

[条件式间隙](layout.md)随同轴字段更新。`LevelGaps` 使用声明的字段，普通函数会在任一同轴字段更新时重算。保留 `rowgaps(p)` 快照以对照旧位置，或把 `gapvars(p, :row)` 的节点直接交给原生图形。

API 速查　[`updatedata!`](/api#MatrixMakie.updatedata!-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any}) · [`notifydata!`](/api#MatrixMakie.notifydata!-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Vararg{Symbol}}) · [`updatemeta!`](/api#MatrixMakie.updatemeta!-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`notifymeta!`](/api#MatrixMakie.notifymeta!-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`matrixvisible!`](/api#MatrixMakie.matrixvisible!-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Bool}) · [`deletematrix!`](/api#MatrixMakie.deletematrix!-Tuple{Makie.Plot{MatrixMakie.matrixplot}})
