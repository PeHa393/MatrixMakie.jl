---
---



# 单元格定位与反查 {#单元格定位与反查}

给 S1 的 F10 加一个外框。先用原始索引找到它，再从图上读回偏差值。显示顺序改变、格子宽高不同时，都可以用同一套查询。

## 区分原始索引与显示索引 {#区分原始索引与显示索引}

沿用[行列布局](layout.md)中的排序、权重和间隙。查询位置时先传行号、再传列号，返回的点则按 `(x, y)` 排列。

```julia
using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
rows = (name=string.("S", 1:8), negative=r .< 0)
cols = (name=string.("F", 1:10), negative=s .< 0)
D = MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, colnames=:name,
    rowweights=[1.5, 1, 1, 1, 1, 1, 1, 1], colweights=[ones(9); 1.5])
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=:negative, colgroups=:negative, rowgap=0.25, colgap=0.25)

xy = cellcenter(L, 1, 10; index=:original)
@assert xy == cellcenter(L, 3, 3)
@assert Tuple(xy) == (2.75, 6.0)
```


`index=:display` 是默认值。`A[1, 10]` 现在显示在第 3 行第 3 列。`cellcenter`、`cellrect` 和 `cellanchor` 既能在绘图前接收布局 `L`，也能在绘图后接收图层 `p`。

## 取边界和锚点，叠加 Makie 标注 {#取边界和锚点，叠加-Makie-标注}

```julia
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    axis=(aspect=DataAspect(),), gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
box = cellrect(p, 3, 3)
corner = cellanchor(p, 3, 3, :topright)
@assert Tuple(minimum(box)) == (2, 5.25)
@assert maximum(box) == corner
@assert corner == cellanchor(p, 3, 3, (1, 1))

poly!(ax, box; color=:transparent, strokecolor=:darkorange, strokewidth=4)
scatter!(ax, [xy]; color=:white, markersize=12)
scatter!(ax, [corner]; color=:darkorange, markersize=14)
fig
```



![橙色外框圈出 S1 的 F10，红色气泡上的白点是格心，橙点是右上角锚点](cells.png)


`cellrect` 返回矩形，`minimum` 和 `maximum` 分别给出左下角与右上角。锚点可用 `(u, v)` 表示，从左下角起分别占宽和高的比例，两个数都在 0 到 1 之间。常用位置也有名称。

| `(u, v)`  | `u = 0`       | `u = 0.5` | `u = 1`        |
|:--------- |:------------- |:--------- |:-------------- |
| `v = 1`   | `:topleft`    | `:top`    | `:topright`    |
| `v = 0.5` | `:left`       | `:center` | `:right`       |
| `v = 0`   | `:bottomleft` | `:bottom` | `:bottomright` |


上面的原生标注使用查询当时的坐标。改变排序或权重后，要重新定位标注，或使用自动跟随布局的[图层](layers.md)。

## 从数据坐标反查单元格 {#从数据坐标反查单元格}

`cellat(p, xy)` 也可以写成 `cellat(p, x, y)`。它查找布局覆盖的格子，无论该图层是否在这里绘制了图元。返回的单元格上下文与 `Where` 和 `encode` 中函数接收的对象相同。

```julia
c = cellat(p, xy)
@assert (c.row, c.col) == (3, 3)
@assert (c.i, c.j, c.value) == (1, 10, -0.92)
@assert (c.rowname, c.colname) == ("S1", "F10")
@assert c.rowgroup == c.rowdata.negative == true
@assert c.colgroup == c.coldata.negative == true
```


| 字段                      | 含义                      |
|:----------------------- |:----------------------- |
| `row`、`col` 与 `i`、`j`   | 显示行列号与原始行列号             |
| `value`、`data`          | 本层主值及本层所有命名矩阵在该格的值      |
| `rowdata`、`coldata`     | 按原始索引读取的行列字段            |
| `rowname`、`colname`     | 当前行列标签                  |
| `rowweight`、`colweight` | 当前行列权重                  |
| `rowgroup`、`colgroup`   | 布局使用的组名，未分组时为 `nothing` |
| `width`、`height`        | 数据坐标中的格宽与格高             |


## 边界和间隙归谁 {#边界和间隙归谁}

每个坐标方向都包含较小端点，通常不含较大端点。共用竖边归右格，共用横边归上格。最外侧的最大坐标也计入矩阵。块间隙和矩阵外返回 `nothing`，因此处理任意位置前先判断是否命中。

```julia
@assert cellat(p, 2, 6).col == 3
@assert cellat(p, 2.75, 6.75).row == 2
@assert cellat(p, 10.75, 8.75).col == 10
@assert isnothing(cellat(p, 5.625, 6))
@assert gapat(p, 5.625, 6).col.index == 1
@assert isnothing(gapat(p, -1, 0))
@assert isnothing(cellat(p, -1, 0))
```


## 数据坐标与两种像素坐标 {#数据坐标与两种像素坐标}

传入图层时，三个位置查询都支持 `space`。默认 `:data` 使用坐标轴的数据单位。`:pixel` 从绘图区左下角算起，`:figure` 从整张画布左下角算起。先让 Makie 完成布局，再查询像素位置。

```julia
Makie.colorbuffer(fig);
local_xy = cellcenter(p, 3, 3; space=:pixel)
figure_xy = cellcenter(p, 3, 3; space=:figure)
@assert figure_xy ≈ local_xy .+ minimum(ax.scene.viewport[])
```


缩放或调整窗口后需要重新查询像素位置。`cellat` 只接收数据坐标。要按当前鼠标位置查询，直接使用 [`mousecell`](picking.md)。

`cellat` 为空时，用 [间隙反查](layout.md) 区分空白带与矩阵外的位置。交叉处可同时读到行、列两条带。

API 速查　[`cellcenter`](/api#MatrixMakie.cellcenter-Tuple{MatrixLayout,%20Integer,%20Integer}) · [`cellrect`](/api#MatrixMakie.cellrect-Tuple{MatrixLayout,%20Integer,%20Integer}) · [`cellanchor`](/api#MatrixMakie.cellanchor-Tuple{MatrixLayout,%20Integer,%20Integer,%20Any}) · [`cellat`](/api#MatrixMakie.cellat-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Real,%20Real})
