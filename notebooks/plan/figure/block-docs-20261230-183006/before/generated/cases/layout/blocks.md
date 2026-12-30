---
---



# 非等宽矩阵、分块间隙与区域筛选 {#非等宽矩阵、分块间隙与区域筛选}

在[汽车指标表](../layout.md)里，`mpg` 和 `wt` 隔了四列。先给它们多留一点空间，再把同类指标排在一起。最后保留整张热图，只给组内强相关的指标对标数值。

## 加宽两列，也加高对应的行 {#加宽两列，也加高对应的行}

按原表顺序给每个指标记录名称、类别和绘图权重。行列表示同一批指标，两边可以共用 `meta`。`:space` 让 `mpg` 和 `wt` 各占 1.5 个单位，其余各占 1 个单位。格子大小表示阅读时的侧重点，相关系数仍由颜色表示。

```julia
using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
family = split("Road Engine Engine Engine Drive Road Road Engine Drive Drive Engine")
space = [s in ("mpg", "wt") ? 1.5 : 1.0 for s in labels]
meta = (name=labels, family=family, space=space)
D = MatrixData(R; rowdata=meta, coldata=meta, rownames=:name, colnames=:name,
    rowweights=:space, colweights=:space)

fig, ax, heat = matrixplot(D; colormap=:RdBu, encode=(color=:value => Scale(domain=(-1, 1)),),
    gridvisible=true, gridcolor=:white, gridwidth=1, figure=(size=(770, 670),),
    axis=(aspect=DataAspect(), xaxisposition=:top, xticksvisible=false, yticksvisible=false))
hidespines!(ax)
matrixlegend(fig[1, 2], heat; title="r")
fig
```



![原表顺序的热图，第一行和第六行较高，第一列和第六列较宽，交点为深红色](weighted.png)


## 把三类指标排成连续的块 {#把三类指标排成连续的块}

分组只合并相邻的同名项。先用 `sortperm` 得到传动系统 `Drive`、发动机 `Engine`、燃耗与性能 `Road` 的显示顺序，组内保留原来的次序。把同一个置换交给两轴，对角线仍是各项与自身的相关。`R` 和 `meta` 都保持原样。

```julia
order = sortperm(family)
L = MatrixLayout(D; rowperm=order, colperm=order, rowgroups=:family, colgroups=:family,
    rowgap=[0.25, 0.5], colgap=[0.25, 0.5])
@assert L.x.blocks == L.y.blocks == [1:3, 4:8, 9:11]
@assert labels[order[9:11]] == ["mpg", "wt", "qsec"]

updatedata!(heat => D; layout=L)
matrixgrid!(heat; blockvisible=true, blockcolor=:gray35, blockwidth=1.4)
fig
```



![热图按三类指标切成九块，右下角的 mpg 和 wt 相邻，第二道间隙比第一道宽一倍](blocks.png)


三块之间有两道缝，按显示顺序各填一个宽度。`rowgap` 和 `colgap` 与权重共用数据坐标单位。前三列各宽 1，第一道列间隙从 3 延伸到 3.25。用 `cellat` 试一下，缝里查不到格子。

```julia
c = cellat(heat, cellcenter(heat, 9, 10))
@assert (c.i, c.j, c.value) == (1, 6, -0.87)
@assert isnothing(cellat(heat, 3.125, L.y.centers[9]))
```


## 只标出组内的强相关 {#只标出组内的强相关}

`Upper` 按显示位置选严格上三角，每对只出现一次。再用两个 `Where` 条件要求行列同组，且相关系数的绝对值至少为 0.70。条件只交给文字层，跨组的色块仍然可见。

```julia
same = Where(c -> c.rowgroup == c.colgroup)
strong = Where(c -> abs(c.value) >= 0.70)
numbers = matrixplot!(heat; glyph=NumberGlyph(), mask=Upper & same & strong,
    encode=(text=c -> @sprintf("%.2f", c.value), color=:white, fontsize=14))
fig
```



![三个对角块的上三角共标出 11 对强相关指标，右下块只有 mpg 与 wt 标着负 0.87](within.png)


`mpg` 与排量 `disp` 的相关系数也有 −0.85，分属两组，所以只有颜色。要比较所有强相关，去掉 `same` 即可。若只关心显示时相邻的两项，可以把 `same` 换成 `Where(c -> c.col == c.row + 1)`，这会跨过组间隙。

[下一篇](annotations.md)沿用这张图，在边上标出类别，再统计每个指标与其余十项的关系。

API 速查　[`MatrixData`](/api#MatrixMakie.MatrixData) · [`MatrixLayout`](/api#MatrixMakie.MatrixLayout) · [`updatedata!`](/api#MatrixMakie.updatedata!-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any}) · [`matrixgrid!`](/api#MatrixMakie.matrixgrid!-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`cellcenter`](/api#MatrixMakie.cellcenter-Tuple{MatrixLayout,%20Integer,%20Integer}) · [`cellat`](/api#MatrixMakie.cellat-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Real,%20Real}) · [`Upper`](/api#MatrixMakie.Upper) · [`Where`](/api#MatrixMakie.Where)
