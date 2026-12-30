---
---



# 行列布局 {#行列布局}

对 8 个样本和 10 个指标分别按均值排序，把负均值与非负均值分开。再加高 S1、加宽 F10，观察权重和标签怎样跟着排序移动。整个过程保留矩阵和元数据的原始顺序。

## 行从上到下，列从左到右 {#行从上到下，列从左到右}

```julia
using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
plain = MatrixLayout(MatrixData(A))
@assert Tuple(cellcenter(plain, 1, 1)) == (0.5, 7.5)
@assert Tuple(cellcenter(plain, 8, 10)) == (9.5, 0.5)
```


默认每格宽高各为 1，左下角是坐标原点。列对应 `x`，行对应 `y`。原生 Axis 的 `y` 仍向上增大，所以越靠上的行，中心的 `y` 越大。无需手动反转纵轴。

## 分别排列行和列 {#分别排列行和列}

`rowperm[k]` 是显示在第 `k` 行的原始行号，`colperm` 同理。两者都必须恰好包含对应轴的所有索引各一次。`sortperm` 直接给出这样的置换。

```julia
r = mean.(eachrow(A))
s = mean.(eachcol(A))
rows = (name=string.("S", 1:8), negative=r .< 0)
cols = (name=string.("F", 1:10), negative=s .< 0)
D = MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, colnames=:name,
    rowweights=[1.5, 1, 1, 1, 1, 1, 1, 1], colweights=[ones(9); 1.5])
ri, ci = sortperm(r), sortperm(s)
ordered = MatrixLayout(D; rowperm=ri, colperm=ci)
@assert ri == [5, 6, 1, 8, 3, 7, 2, 4]
@assert ci == [5, 7, 10, 1, 3, 6, 4, 2, 9, 8]
@assert ordered.y.widths[3] == ordered.x.widths[3] == 1.5
```


权重按原始顺序写在 `MatrixData` 中。行权重决定高度，列权重决定宽度，单位都是数据坐标。S1 移到第三行，F10 移到第三列，加大的格子就在两者交点。

## 先排序，再按连续分组切块 {#先排序，再按连续分组切块}

`rowgroups` 和 `colgroups` 可以引用字段，也可以直接给原始顺序的向量。分组只合并显示顺序中相邻且组名相同的项。原始行中负均值和非负均值交错，分为五段。按均值排序后只剩两段。

```julia
original = MatrixLayout(D; rowgroups=:negative, rowgap=[0.1, 0.2, 0.1, 0.2])
L = MatrixLayout(D; rowperm=ri, colperm=ci,
    rowgroups=:negative, colgroups=:negative, rowgap=0.25, colgap=0.25)
@assert original.y.blocks == [1:1, 2:4, 5:6, 7:7, 8:8]
@assert L.y.blocks == [1:4, 5:8]
@assert L.x.blocks == [1:5, 6:10]
```


间隙只加在块之间。标量表示每处相同，向量按显示顺序给出每处间隙，长度为块数减一。间隙必须有限且非负。总宽是 `9 + 1.5 + 0.25 = 10.75`，总高是 `7 + 1.5 + 0.25 = 8.75`。

## 按块取回输入矩阵中的值 {#按块取回输入矩阵中的值}

`matrixblocks(L)[1, 2]` 是右上块。显示列连续，输入列可能跳号。用 `originalrows` 和 `originalcols` 取子矩阵，得到的值按显示顺序排列。请把这两个索引视图当作只读数据。

```julia
B = matrixblocks(L)
b = B[1, 2]
@assert size(B) == (2, 2)
@assert b.rows == 1:4 && b.cols == 6:10
@assert b.originalrows == ri[1:4] == [5, 6, 1, 8]
@assert b.originalcols == ci[6:10] == [6, 4, 2, 9, 8]
values_in_block = view(A, b.originalrows, b.originalcols)
@assert rowblocks(L)[1].width == 4.5
@assert colblocks(L)[2].width == 5
```


如果在包外已把矩阵排好，就同步排列标签、权重和分组，直接传入排好的矩阵。不要再次应用置换。两种写法得到相同的矩形和数值，原始索引各自指向传给 `MatrixData` 的那张表。单有排序无法推断分组边界。

```julia
Ds = MatrixData(A[ri, ci]; rownames=D.rownames[ri], colnames=D.colnames[ci],
    rowweights=D.rowweights[ri], colweights=D.colweights[ci])
Ls = MatrixLayout(Ds; rowgroups=rows.negative[ri], colgroups=cols.negative[ci],
    rowgap=0.25, colgap=0.25)
sblock = matrixblocks(Ls)[1, 2]
@assert sblock.rect == b.rect && sblock.originalrows == 1:4
@assert view(Ds.value, sblock.originalrows, sblock.originalcols) == values_in_block
```


## 绘制并查询当前布局 {#绘制并查询当前布局}

```julia
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    axis=(aspect=DataAspect(),), gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
fig
```



![八行十列分成四块，第三行更高，第三列更宽，交点是 S1 的 F10](layout.png)


气泡直径按格子的显示短边换算，S1 和 F10 的交点两边都更长。比较不同大小的格子时，颜色仍按同一个 `[-1, 1]` 范围解释。

`matrixlayout(p)` 返回图层当前使用的布局。`x` 和 `y` 的数组都按显示顺序排列，`lo` 和 `hi` 始终表示数值较小和较大的边界。左上角是 `A[5, 5]`。

```julia
layout = matrixlayout(p)
@assert layout.x.limits == (0, 10.75)
@assert layout.y.limits == (0, 8.75)
@assert (layout.y.perm[1], layout.x.perm[1]) == (5, 5)
@assert cellcenter(p, 3, 3) == cellcenter(p, 1, 10; index=:original)
```


更新权重、分组或排序后，重新调用 `matrixlayout(p)` 取最新结果。需要让外部图表自动跟随时，使用[边缘坐标轴与外部图表](marginals.md)中的 `axisvars`。

## 从指定间距到边界函数 {#从指定间距到边界函数}

上面两轴分别只有一条边界。先把 0.25 改写为单项向量，再用同一个函数处理两轴。这里从负均值组跨到非负均值组时留 0.25，反方向留 0.6。排序后，这张图的两处间距都保持 0.25。

```julia
order = (rowperm=ri, colperm=ci, rowgroups=:negative, colgroups=:negative)
fixed = MatrixLayout(D; order..., rowgap=[0.25], colgap=[0.25])
by_sign(e) = e.before.group && !e.after.group ? 0.25 : 0.6
paired = MatrixLayout(D; order..., rowgap=by_sign, colgap=by_sign)
@assert paired.x.lo == fixed.x.lo && paired.y.lo == fixed.y.lo
updatedata!(p => D; layout=paired)
rg, cg = only(rowgaps(p)), only(colgaps(p))
@assert rg.before.originalindices == ri[1:4]
@assert rg.rect == Rect2d(0, 4, 10.75, 0.25)
@assert cg.rect == Rect2d(5.5, 0, 0.25, 8.75)
hit = gapat(p, 5.625, 4.125)
@assert hit.row.index == hit.col.index == 1
@assert isnothing(cellat(p, 5.625, 4.125))
```


每次构造或校验布局，函数按显示顺序接收每条内部边界一次。`e.axis` 是 `:row` 或 `:col`，`e.index` 从 1 开始。前后块可以读组名、块号、显示区间和原始索引。比如 `e.data.name[first(e.after.originalindices)]` 取下一块首项的名字。几何尚未确定。函数应对相同输入给出相同距离。同轴任一命名字段更新都会重算。若只改了闭包的外部变量，请重建布局并像上面那样提交。

`rowgaps`、`colgaps` 保留查询时的布局。窄边按数值坐标包含 `lo`，排除 `hi`，长边包括矩阵两个端点。交叉处 `gapat` 同时给出两条带，仅一侧命中时另一侧为 `nothing`。格子内或矩阵外整体返回 `nothing`。

## 用分类层级决定距离 {#用分类层级决定距离}

仍用上面的样本顺序。每个样本有组名、地区、校区和班级。把原始字段按行号填好，再按 `ri` 阅读。组名从上到下是 A、A、B、C、D、E、A、F，所以有七个连续块。

```julia
schools = (name=rows.name, group=[:B,:A,:D,:F,:A,:A,:E,:C],
           region=[:east,:east,:west,:east,:east,:east,:west,:east],
           campus=[1,1,2,1,1,1,1,2], team=[:v,:u,:v,:u,:u,:u,:u,:v])
samples = MatrixData(A; rowdata=schools, rownames=:name, colnames=cols.name)
school_order = (rowperm=ri, colperm=ci, rowgroups=:group)
spacing = LevelGaps(:region => 1, :campus => 0.5, :team => 0.25)
grouped = MatrixLayout(samples; school_order..., rowgap=spacing)
strips = rowgaps(grouped)
@assert [g.width for g in strips] == [0.25, 0.5, 1, 0.5, 1, 0]
@assert [g.level for g in strips] == [:team, :campus, :region, :campus, :region, nothing]
@assert strips[1].before.originalindices == [5, 6]
@assert strips[1].after.originalindices == [1]
```


每处只比较前块末项和后块首项。第一处比较 S6 和 S1，只有班级不同。第四处校区和班级都变了，按声明顺序取校区的 0.5。即使第一个不同字段的间距是 0，也在这里停止。所有字段都相同时才用 `fallback`，默认 0。最后一处能按编号取到，但没有可命中的面积。

```julia
spaced = LevelGaps(:region => 1, :campus => 0.5, :team => 0.25; fallback=0.1)
lastgap = last(rowgaps(MatrixLayout(samples; school_order..., rowgap=spaced)))
@assert lastgap.width ≈ 0.1 && isnothing(lastgap.level)
```


分类只调节已有边界。若不同地区的同名班级已被 `rowgroups` 合成一块，需要先在包外准备能区分两者的组名，例如 `collect(zip(schools.region, schools.team))`。

## 让分隔线和文字跟随数据 {#让分隔线和文字跟随数据}

让校区和班级的间距都为 0.5。用 `gapvars` 的 `centers` 画分隔线，用 `levels` 决定颜色和右侧文字。每个节点都按边界排列，包含零宽项。直接传节点可以跟随布局更新，`[]` 只读取当前值。

```julia
equal = LevelGaps(:region => 1, :campus => 0.5, :team => 0.5)
Leq = MatrixLayout(samples; school_order..., rowgap=equal)
chart = Figure(size=(680, 520))
main = Axis(chart[1, 1])
layer = matrixplot!(main, samples; layout=Leq, matrixticks=true,
    colormap=:RdBu, encode=(color=:value => Scale(domain=(-1, 1)),),
    gridvisible=true, gridcolor=:white)
side = marginalaxis(chart[1, 2], layer, :row)
colsize!(chart.layout, 2, 85)
xlims!(side, 0, 1)
hidedecorations!(side)
hidespines!(side)
rvars = gapvars(layer, :row)
deco = (xautolimits=false, yautolimits=false, inspectable=false)
palette = Dict(:region => "#88421D", :campus => "#22625E", :team => "#6640AD", nothing => "#525862")
colors = map(ls -> [palette[l] for l in ls], rvars.levels)
labels = map(ls -> [isnothing(l) ? "same" : string(l) for l in ls], rvars.levels)
positions = map(ys -> Point2d.(0, ys), rvars.centers)
hlines!(main, rvars.centers; color=colors, linewidth=2, deco...)
text!(side, positions; text=labels, color=colors, align=(:left, :center), deco...)
chart
```



![矩阵右侧逐条标明间隔来源，第一条紫色分隔线标为 team](gap-team.png)


只把 S6 移到校区 2。第一处边界的来源变成校区，线的位置保持不变。再改 S8 的地区，第二、三处的宽度会改变。两次更新都保留原始行号和块号。

```julia
snapshot = rowgaps(layer)
campus = copy(schools.campus)
campus[6] = 2
updatemeta!(layer; rowdata=(; campus))
@assert snapshot[1].level == :team && rvars.levels[][1] == :campus
@assert rvars.rects[] == [g.rect for g in snapshot]
chart
```



![第一条线变为绿色，文字改成 campus，其余五处和矩阵位置不变](gap-campus.png)


```julia
region = copy(schools.region)
region[8] = :west
updatemeta!(layer; rowdata=(; region))
@assert rvars.widths[] == [0.5, 1, 0, 0.5, 1, 0]
@assert [b.originalindices for b in rowblocks(layer)] == [ri[1:2], ([i] for i in ri[3:end])...]
println((before=[g.width for g in snapshot], after=rvars.widths[], rows=axisvars(layer, :row).perm[]))
```


```ansi
(before = [0.5, 0.5, 1.0, 0.5, 1.0, 0.0], after = [0.5, 1.0, 0.0, 0.5, 1.0, 0.0], rows = [5, 6, 1, 8, 3, 7, 2, 4])
```


`LevelGaps` 跟踪列出的字段和原分组。拼错字段或返回非法距离时，候选布局会在发布前被拒绝。原地改动向量后，使用[元数据通知](updates.md)。

## 填满视口或只填矩阵 {#填满视口或只填矩阵}

`hspan!` 默认横跨整个视口。只填矩阵范围时，用 `rects` 筛出有面积的矩形交给 `poly!`。列方向用 `gapvars(p, :col)` 和 `vspan!`。单块轴返回空向量。Makie 0.24.17 对空条带自动定界会报错，辅助图形用上面的 `deco` 同时关闭两个方向的自动定界。

```julia
bands = map(rs -> filter(b -> all(>(0), b.widths), rs), rvars.rects)
poly!(main, bands; color=(:steelblue, 0.12), strokewidth=0, deco...)
@assert length(bands[]) == 4
```


原生图形由调用方管理。矩阵隐藏或删除时，它们可以保留。最后一层删除后节点保留末值。`inspectable=false` 不保证鼠标拾取穿透，命中装饰时 `pickcell` 可能返回 `nothing`。

API 速查　[`MatrixLayout`](/api#MatrixMakie.MatrixLayout) · [`matrixlayout`](/api#MatrixMakie.matrixlayout-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`cellcenter`](/api#MatrixMakie.cellcenter-Tuple{MatrixLayout,%20Integer,%20Integer}) · [`rowblocks`](/api#MatrixMakie.rowblocks-Tuple{MatrixLayout}) · [`colblocks`](/api#MatrixMakie.colblocks-Tuple{MatrixLayout}) · [`matrixblocks`](/api#MatrixMakie.matrixblocks-Tuple{MatrixLayout}) · [`LevelGaps`](/api#MatrixMakie.LevelGaps) · [`rowgaps`](/api#MatrixMakie.rowgaps-Tuple{MatrixLayout}) · [`colgaps`](/api#MatrixMakie.colgaps-Tuple{MatrixLayout}) · [`gapat`](/api#MatrixMakie.gapat-Tuple{MatrixLayout,%20Real,%20Real}) · [`gapvars`](/api#MatrixMakie.gapvars-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any})
