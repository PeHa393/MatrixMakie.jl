---
---



# 矩阵与外部聚类树对齐 {#矩阵与外部聚类树对齐}

[上一张图](annotations.md)按指标用途分块。现在让聚类树决定行列顺序，保留两层分类色带和右侧计数。这样既能看出哪些指标聚在一起，也能看出它们原来分属哪些类别。

## 读入叶序和合并表 {#读入叶序和合并表}

这里用包内的汽车相关矩阵做层次聚类。取相异度 `1 - abs(r)`，用 SciPy 的 `linkage` 做平均联接（`method="average"`、`optimal_ordering=True`）。下面列出算好的结果，绘图时只需要 Julia。

```julia
using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
family = split("Road Engine Engine Engine Drive Road Road Engine Drive Drive Engine")
space = [s in ("mpg", "wt") ? 1.5 : 1.0 for s in labels]
kind = split("Measure Count Measure Measure Measure Measure Measure Binary Binary Count Count")
order = [10, 9, 5, 4, 2, 3, 6, 1, 8, 7, 11]
merges = [
    (2, 3), (6, 1), (12, 13), (10, 9), (4, 14),
    (8, 7), (15, 5), (17, 11), (16, 19), (18, 20),
]
cluster = [2, 2, 2, 2, 1, 2, 3, 3, 1, 1, 3]
@assert sort(order) == collect(eachindex(labels))
@assert labels[order[7:8]] == ["wt", "mpg"]
@assert 1 - abs(R[6, 1]) ≈ 0.13
```

- `order` 从左往右列出叶子的原始编号。SciPy 的叶号和节点号都已加 1，叶子 1 到 11 对应原表各列。
    
- `merges` 只取合并表前两列，每对编号连成一个新节点。第 `k` 次合并产生节点 `11 + k`。例如 `(6, 1)` 把 `wt` 和 `mpg` 合成节点 13，下一步 `(12, 13)` 再把两个分支连起来。
    
- `cluster` 是在原树的相异度 0.40 处切出的簇号，按原表顺序保存。`family` 继续表示指标用途。
    

## 让两轴共用叶序 {#让两轴共用叶序}

### 创建矩阵图 {#创建矩阵图}

这张相关矩阵的行列是同一组指标。把叶序 `order` 同时交给 `rowperm` 和 `colperm`，让 `wt` 和 `mpg` 在两轴上都排到第 7、8 位。原表和元数据保持原来的顺序。

```julia
meta = (name=labels, family=family, space=space, kind=kind, cluster=cluster)
D = MatrixData(R; rowdata=meta, coldata=meta, rownames=:name, colnames=:name,
    rowweights=:space, colweights=:space)
L = MatrixLayout(D; rowperm=order, colperm=order)
```


把主图放在 `fig[2, 2]`，上方和左侧各留一格画色带。行名移到右侧，方便稍后把左侧的树叶贴近色带。

```julia
fig = Figure(size=(1010, 830), figure_padding=20)
ax = Axis(fig[2, 2]; yaxisposition=:right, xticksvisible=false, yticksvisible=false,
    xautolimitmargin=(0, 0), yautolimitmargin=(0, 0))
heat = matrixplot!(ax, D; layout=L, matrixticks=true, colormap=:RdBu,
    encode=(color=:value => Scale(domain=(-1, 1)),),
    gridvisible=true, gridcolor=:white, gridwidth=1)
hidespines!(ax)
```


### 创建分类色带 {#创建分类色带}

沿用[上一篇](annotations.md)的配色。先用 `marginalaxis` 把上方的色带与列对齐、左侧的色带与行对齐。用 `axisvars` 取出两轴的实际边界，这样 `wt` 和 `mpg` 的色带也会随格子加宽。

```julia
x, y = axisvars(heat, :col), axisvars(heat, :row)
col = marginalaxis(fig[1, 2], heat, :col)
row = marginalaxis(fig[2, 1], heat, :row)
hidedecorations!.((col, row))
hidespines!.((col, row))
rowsize!(fig.layout, 1, 28)
colsize!(fig.layout, 1, 28)
```


每条色带分成两半，外侧标用途 `family`，内侧标类型 `kind`。`axismeta` 已按叶序取值，直接把颜色传给 `vspan!` 和 `hspan!` 即可。

```julia
palette = Dict("Drive"=>"#25877C", "Engine"=>"#DC993C", "Road"=>"#7761A6",
               "Measure"=>"#A3CBE0", "Count"=>"#365C7D", "Binary"=>"#C06180")
paint(s) = palette[s]
vspan!(col, x.lo, x.hi; ymin=0.5, color=axismeta(paint, x, :family), strokewidth=0)
vspan!(col, x.lo, x.hi; ymax=0.5, color=axismeta(paint, x, :kind), strokewidth=0)
hspan!(row, y.lo, y.hi; xmax=0.5, color=axismeta(paint, y, :family), strokewidth=0)
hspan!(row, y.lo, y.hi; xmin=0.5, color=axismeta(paint, y, :kind), strokewidth=0)
keys_in_order = split("Drive Engine Road Measure Count Binary")
Legend(fig[3, 1:2], [PolyElement(color=paint(s)) for s in keys_in_order], keys_in_order;
    orientation=:horizontal, framevisible=false, patchsize=(17, 14), colgap=12)
```


### 在右侧添加强相关项数 {#在右侧添加强相关项数}

`axisstat` 按行统计与其余指标的强相关项数，减 1 扣掉自身。用 `y.centers` 定位横柱，`y.widths` 控制柱子的厚度。最后把相关系数的颜色条放在柱状图右边。

```julia
right = marginalaxis(fig[2, 3], heat, :row; xlabel="|r| ≥ 0.70", xticks=0:2:8)
count_other(v) = count(r -> abs(r) >= 0.70, v) - 1
barplot!(right, y.centers, axisstat(count_other, y, :value);
    direction=:x, width=y.widths, gap=0.12, color="#436883")
xlims!(right, 0, 8)
hideydecorations!(right)
hidespines!(right)
colsize!(fig.layout, 3, 115)
matrixlegend(fig[2, 4], heat; title="r")
fig
```



![按叶序排列的热图，wt 和 mpg 的行列相邻，外侧色带均为紫色，右侧两根横柱都到达 4](ordered.png)


`wt` 和 `mpg` 的横柱都停在 4。接下来把树加在色带外侧，检查这两个相邻的宽格是否各自对准一片叶子。

## 用 Makie 的 `dendrogram!` 对齐树叶 {#用-Makie-的-dendrogram!-对齐树叶}

[`dendrogram!`](https://docs.makie.org/stable/reference/plots/dendrogram) 接收叶子坐标和合并表。`merges` 里的编号按原表查找叶子，`axisvars` 返回的中心却按显示顺序排列。用 `invperm` 把中心放回原始编号对应的位置。例如 `wt` 是第 6 号叶子，显示在第 7 列，所以第 6 个坐标要取第 7 列的中心。

```julia
leaves(centers, perm) = Point2d.(centers[invperm(perm)], 0)
col_leaves = map(leaves, x.centers, x.perm)
row_leaves = map(leaves, y.centers, y.perm)
@assert col_leaves[][6] == Point2d(x.centers[][7], 0)
```


Makie 0.24.17 默认把树根移到原点。设 [`absolute=true`](https://docs.makie.org/dev/reference/plots/dendrogram#absolute) 保留叶子的输入坐标，再用 `rotation` 指定叶子相对树根的方向。上方的树叶朝下，左侧的树叶朝右，旋转后 `(行中心, 0)` 就落在 `(0, 行中心)`。`marginalaxis` 负责与主图共享相应方向的坐标范围。

只传合并编号时，父节点比两个子节点中较高的一个再高一层。这棵树从叶子到根最多经过 5 次合并，给根部多留 0.2 个单位。

```julia
top = marginalaxis(fig[0, 2], heat, :col)
left = marginalaxis(fig[2, 0], heat, :row)
rowsize!(fig.layout, 0, 130)
colsize!(fig.layout, 0, 130)
rowgap!(fig.layout, 6)
colgap!(fig.layout, 6)
ylims!(top, 0, 5.2)
xlims!(left, -5.2, 0)
hidedecorations!.((top, left))
hidespines!.((top, left))
```


用 `groups=cluster` 显示原树在 0.40 处的切分结果。同簇分支用同一种颜色，连接不同簇的分支用灰色。比如图上可以看出 `wt` 和 `mpg` 直接合并，但无法从分支高度读出它们的实际相异度 0.13。

```julia
style = (groups=cluster, colormap=["#137C80", "#A34564", "#82602A"],
    colorrange=(1, 3), ungrouped_color=:gray55, linewidth=2)
col_tree = dendrogram!(top, col_leaves, merges; absolute=true, rotation=:down, style...)
row_tree = dendrogram!(left, row_leaves, merges; absolute=true, rotation=:right, style...)
fig
```



![上方和左侧的树叶分别对准列和行中心，第七和第八个叶子对准较宽的 wt、mpg](leaves.png)


## 按切树结果留出间隙 {#按切树结果留出间隙}

让 `rowgroups` 和 `colgroups` 引用同一份簇号，在三簇之间留出两道间隙。前面用 `map` 连接了中心与叶子坐标，布局更新后两棵树会跟着移动。沿用[第一篇](blocks.md)的筛选条件，这次只标出同簇的强相关指标对。

```julia
gapped = MatrixLayout(D; rowperm=order, colperm=order,
    rowgroups=:cluster, colgroups=:cluster, rowgap=0.4, colgap=0.4)
updatedata!(heat => D; layout=gapped)
same = Where(c -> c.rowgroup == c.colgroup)
strong = Where(c -> abs(c.value) >= 0.70)
numbers = matrixplot!(heat; glyph=NumberGlyph(), mask=Upper & same & strong,
    encode=(text=c -> @sprintf("%.2f", c.value), color=:white, fontsize=14))
c = cellat(heat, cellcenter(heat, 7, 8))
@assert (c.i, c.j, c.value) == (6, 1, -0.87)
fig
```



![三簇的彩色分支对准三个矩阵块，中间一簇混合了发动机和燃耗性能指标，wt 与 mpg 的交点标出负 0.87](trees.png)


中间一簇有 `hp`、`cyl`、`disp`、`wt` 和 `mpg`。`mpg` 与另四项都是负相关，仍会聚在一起，因为这里的相异度只看强弱。符号可以从热图的红蓝配色读出。

换自己的聚类结果时，让叶号与原表行列一一对应，用同一棵树导出的叶序和合并表。只调整格宽或间隙时可以复用树。若更换数据后需要重新聚类，须在外部重新计算树、叶序和簇号。矩形表的行树、列树通常要各准备一份。

API 速查　[`MatrixLayout`](/api#MatrixMakie.MatrixLayout) · [`marginalaxis`](/api#MatrixMakie.marginalaxis-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot},%20Any}) · [`axisvars`](/api#MatrixMakie.axisvars-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any}) · [`axismeta`](/api#MatrixMakie.axismeta-Tuple{Any,%20Symbol}) · [`axisstat`](/api#MatrixMakie.axisstat-Tuple{Any,%20Any,%20Symbol}) · [`updatedata!`](/api#MatrixMakie.updatedata!-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any})
