---
---



# 坐标轴、刻度与网格 {#坐标轴、刻度与网格}

Axis 的刻度标在格子中心，矩阵网格画在格子边界。下面先给气泡图加格线和块边框，再用同一张 8×10 矩阵比较完整网格和阶梯网格。

## 控制比例、范围和刻度 {#控制比例、范围和刻度}

```julia
using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
D = MatrixData(A; rownames=string.("S", 1:8), colnames=string.("F", 1:10),
               colweights=[ones(9); 1.5])
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)
dots = Layer(Bubble(); colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))))
fig, ax, p = matrixplot(D, dots; layout=L, figure=(size=(720, 550),),
    axis=(aspect=DataAspect(), xaxisposition=:top))
@assert ax.xticks[][1] == L.x.centers
@assert L.x.centers[1:4] == [0.5, 1.5, 2.75, 4.0]
```


`DataAspect()` 让横纵方向的一个数据单位显示为相同长度。F10 排在第三列，宽度是高度的 1.5 倍，其余格子是正方形。省略 `aspect` 时坐标轴可随可用空间伸展。
- `matrixplot(D)` 默认开启 `matrixticks`，把自动范围贴合矩阵。用 `matrixticks=false` 保留 Makie 的常规刻度设置。
    
- `matrixplot!(ax, D)` 默认保留已有轴的刻度和边距。用 `matrixticks=true` 接管仍处于自动状态的刻度，必要时调用 `tightlimits!(ax)`。
    
- 自己指定的 `xticks` 或 `yticks` 会保留。手动改写一侧刻度后，该侧不再跟随矩阵标签更新。
    

## 区分格线与块边框 {#区分格线与块边框}

用浅灰线分隔单元格，用深色线框出四个分块。`matrixgrid!` 只修改传入的选项。可以从任意有效图层调用它，整组图层共用一套网格。

```julia
matrixgrid!(p; gridvisible=true, gridcolor=:gray80, gridwidth=1)
matrixgrid!(p; blockvisible=true, blockcolor=:midnightblue, blockwidth=2)
hidespines!(ax)
fig
```



![刻度对准气泡中心，浅灰线分隔单元格，深蓝边框围住四个分块](grid.png)


格线和块边框默认关闭，也可在建图时设置。任一开启时，包会暂时关闭经过刻度中心的 Axis 原生网格。两者都关闭后，原先开启的原生网格会恢复。`hidespines!` 则单独隐藏 Axis 外框。

从当前布局取左上块，用两轴的数值边界放大。更新布局后重新调用 `matrixblocks(p)`，旧视图仍对应查询时的布局。用 `autolimits!` 恢复自动范围。

```julia
corner = matrixblocks(p)[1, 1]
xlims!(ax, corner.colblock.lo, corner.colblock.hi)
ylims!(ax, corner.rowblock.lo, corner.rowblock.hi)
fig
```



![放大后只显示均值为负的四行和五列，F10 仍比其他列宽](zoom.png)


```julia
autolimits!(ax)
```


## 分别选择图元和网格 {#分别选择图元和网格}

两幅图都只在显示行号小于显示列号时画气泡。左图保留完整网格，右图只沿上三角和对角线画格线。8 行 10 列的矩阵有 8 个对角格，最后两列全部位于上三角。

```julia
comparison = Figure(size=(940, 410))
for (k, region) in enumerate((nothing, Upper | Diag))
    title = k == 1 ? "Full grid" : "Upper + diagonal"
    a = Axis(comparison[1, k]; title, aspect=DataAspect(), xaxisposition=:top)
    q = matrixplot!(a, D, dots; layout=L, mask=Upper, matrixticks=true,
                    gridvisible=true, gridmask=region, gridwidth=1, gridcolor=:gray70)
    tightlimits!(a)
    hidespines!(a)
end
comparison
```



![两幅图的上三角气泡位置相同，左图网格完整，右图网格沿对角线呈阶梯状](regions.png)


`mask` 属于单个图层，可以用 `Where`、`Nonzero` 等按数据筛选。`gridmask` 只控制共享格线，接受 `nothing`、`Upper`、`Lower`、`Diag` 及其逻辑组合。这些区域按显示行列判断。用 `blockmask` 单独选择块边框。

用 `matrixgrid!(p; gridmask=nothing)` 恢复完整格线。即使某个格子既没有图元也没有格线，仍可按[数据坐标反查](cells.md)。

## 只框两个对角块 {#只框两个对角块}

这 11 个变量在包外分成 5 个和 6 个两组。`order` 给出原始变量的显示顺序，`cluster` 按原始顺序给出组号。行列使用同一套分组，块之间不留间隙。

```julia
include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
order   = [11, 6, 4, 2, 3, 7, 8, 1, 5, 9, 10]
cluster = [ 2, 1, 1, 1, 2, 1, 2, 2, 2, 2,  1]
cars = MatrixData(R; rownames=labels, colnames=labels)
groups = MatrixLayout(cars; rowperm=order, colperm=order,
    rowgroups=cluster, colgroups=cluster)
chart, a, bubbles = matrixplot(cars; layout=groups, glyph=Bubble(), mask=!Diag,
    encode=(size=c -> 0.93 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    colormap=:RdBu, gridvisible=true, blockvisible=true, blockmask=Diag,
    blockwidth=2, axis=(aspect=DataAspect(),), figure=(size=(660, 620),))
matrixplot!(bubbles; glyph=NumberGlyph(), mask=Diag, encode=(text=c -> c.rowname, color=:red))
hidespines!(a)
chart
```



![两个深色方框在中间相接，框外的跨组气泡和全部细格线仍然可见](diagonal-blocks.png)


`mask=Diag` 选 11 个对角单元格来写名称。`blockmask=Diag` 比较块行号和块列号，只描两个方框。60 个跨组气泡仍在框外。右上块共有 5 行、6 列，可以按原始索引取值。

```julia
B = matrixblocks(bubbles)
@assert size(B) == (2, 2)
b = B[1, 2]
@assert b.originalrows == [11, 6, 4, 2, 3]
@assert size(view(R, b.originalrows, b.originalcols)) == (5, 6)
@assert Tuple(b.center) == (8, 8.5)
@assert Tuple(blockanchor(b, :topright)) == (11, 11)
matrixgrid!(bubbles; blockmask=[(1, 2)])
chart
```



![同一矩阵只框出右上方的五行六列](one-block.png)


比较组名也能在本例中恢复对角框。如果两轴都是 A、B、A 三段，按组名相等会额外选中右上和左下两块。未分组的轴只有一块，组名是 `nothing`。

```julia
matrixgrid!(bubbles; blockmask=Where(b -> b.rowgroup == b.colgroup))
matrixgrid!(bubbles; blockmask=nothing)
```


`blockmask` 省略时保留当前选择，显式传 `nothing` 恢复全框，传 `[]` 清空。开关仍由 `blockvisible` 控制。条件可用 `&`、`|`、`!` 组合。共享块没有专属数据层，不能用 `Nonzero`。外部统计量改变后请重新提交条件。若重新分组会使已选编号越界，先清除或更换选择。

`blockmask` 只选边框。用 `LevelGaps` 设置边界距离、用 `gapvars` 对齐分隔线的示例见[行列布局](layout.md)。

API 速查　[`matrixgrid!`](/api#MatrixMakie.matrixgrid!-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`Upper`](/api#MatrixMakie.Upper) · [`Lower`](/api#MatrixMakie.Lower) · [`Diag`](/api#MatrixMakie.Diag) · [`matrixblocks`](/api#MatrixMakie.matrixblocks-Tuple{MatrixLayout}) · [`blockanchor`](/api#MatrixMakie.blockanchor-Tuple{MatrixMakie.BlockContext,%20Any}) · [`Where`](/api#MatrixMakie.Where)
