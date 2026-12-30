---
---



# 边缘坐标轴与外部图表 {#边缘坐标轴与外部图表}

上方的折线连接每列的均值，右侧的每条密度曲线对应一个样本。沿一列向上看，可以比较 8 个样本的平均偏差。沿一行向右看，可以观察该样本的 10 个指标偏向哪一侧。

## 为主图和边图留位置 {#为主图和边图留位置}

先按行、列均值升序排列，把负均值和非负均值分开。主图放在 `fig[2, 1]`。`marginalaxis` 返回原生 Makie Axis。`:col` 让上方的轴共享横向范围和绘图区宽度，`:row` 让右侧的轴共享纵向范围和绘图区高度。

```julia
using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
cols = (name=string.("F", 1:10), negative=s .< 0)
D = MatrixData(A; rownames=string.("S", 1:8), coldata=cols, colnames=:name,
               rowweights=fill(1.5, 8), colweights=fill(1.5, 10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=:negative, rowgap=0.4, colgap=0.4)

fig = Figure(size=(920, 690), figure_padding=20)
ax = Axis(fig[2, 1]; xautolimitmargin=(0, 0), yautolimitmargin=(0, 0))
p = matrixplot!(ax, D; layout=L, matrixticks=true, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1)
top = marginalaxis(fig[1, 1], p, :col; ylabel="Mean")
side = marginalaxis(fig[2, 2], p, :row; xlabel="Value", xticks=[-1, 0, 1])
rowsize!(fig.layout, 1, 125)
colsize!(fig.layout, 2, 210)
```


## 按显示顺序读取位置与数据 {#按显示顺序读取位置与数据}

`axisvars` 返回响应式变量。加 `[]` 读取当前值，传给绘图函数时保留变量本身。`axisstat(mean, x, :value)` 对每个完整列求均值，再按显示顺序排列。`axisstat(collect, y, :value)` 按显示行依次取出整行数据，每行内部仍按原始列号排列。

```julia
x = axisvars(p, :col)
y = axisvars(p, :row)
averages = axisstat(mean, x, :value)
samples = axisstat(collect, y, :value)
groups = axismeta(x, :negative)
colors = axismeta(neg -> neg ? :firebrick : :steelblue, x, :negative)

@assert averages[] ≈ s[x.perm[]]
@assert samples[][3] == A[1, :]
@assert groups[] == [trues(5); falses(5)]
```


| 变量                       | 用途                        |
|:------------------------ |:------------------------- |
| `centers`、`widths`       | 每列的中心和宽度，或每行的中心和高度        |
| `lo`、`hi`                | 每段的低、高边界，可用来定位曲线基线或设置缩放范围 |
| `perm`、`blocks`、`limits` | 原始索引的显示顺序、块的显示索引范围、整个轴的范围 |


`axismeta` 读取共享列字段 `:negative`。加上函数就能把初始分组转成折线上的点色。`axisstat` 使用 `p` 绑定的数据。要统计另一份独立数据，需从对应图层创建 `axisvars`。掩膜和缩放都不会删减统计样本。

## 对齐折线和逐行密度曲线 {#对齐折线和逐行密度曲线}

折线上的点对准 `x.centers`。右侧用 `density!` 逐行估计核密度。`offset` 将每条曲线的基线放在该行下边界稍上方。`map` 让每条曲线都能跟随数据和位置更新。

```julia
hlines!(top, [0]; color=:gray65, linestyle=:dash)
scatterlines!(top, x.centers, averages; color=:slategray, linewidth=2.5,
              markercolor=colors, markersize=13)
ylims!(top, -0.5, 0.5)

for k in eachindex(y.centers[])
    values_k = map(rows -> rows[k], samples)
    baseline = map(lo -> lo[k] + 0.1, y.lo)
    density!(side, values_k; offset=baseline, bandwidth=0.18, boundary=(-2, 2),
             color=:x, colormap=:RdBu, colorrange=(-1, 1),
             strokecolor=:slategray, strokewidth=1.5)
end
xlims!(side, -1, 1)
hidexdecorations!(top)
hideydecorations!(side)
hidespines!.((ax, top, side))
fig
```



![上方十个点与列中心对齐，右侧八条红蓝密度曲线分别展示每行的取值分布](marginals.png)


右图横轴是偏差值，峰越高表示附近的观测越集中。各行统一使用 `0.18` 的带宽，在两端留出计算余量，再用 `xlims!` 只显示 `[-1, 1]`。每行仅有 10 个值，曲线用于比较大致分布。这里为每条曲线留了 1.5 个单位的行高，换数据或减小带宽后要留意相邻曲线是否重叠。

## 更新数据与联动缩放 {#更新数据与联动缩放}

将 S1 的 F10 从 `-0.92` 改成 `0.92`。F10 的均值从 `-0.19` 升到 `0.04`，折线第三个点越过零线，S1 的密度曲线也随之改变。排序与分组只在建图时计算一次，所以该点仍在原位置，点色仍表示初始分组。

```julia
@assert averages[][3] ≈ -0.19
A[1, 10] = 0.92
notifydata!(p, :value)
@assert averages[][3] ≈ 0.04
@assert samples[][3][10] == 0.92

xlims!(ax, x.lo[][1], x.hi[][5])
ylims!(ax, y.lo[][4], y.hi[][1])
fig
```



![左上块放大后，第三列 F10 的均值刚超过零线，第三行 S1 的密度曲线与气泡对齐](marginals_zoom.png)


放大左上块后，上方只显示 5 个点，右侧只显示 4 条曲线。每个均值仍用全列 8 个数，每条曲线仍用全行 10 个数。若行数改变，需要相应增减循环创建的密度图。

建立边轴时，共享方向使用线性坐标，初始范围和反向设置由主轴决定。把 `aspect` 等比例设置放在主轴上。链接建立后，从任一侧调整共享方向的范围都会联动。删除整组矩阵会解除链接，外部 Makie 图仍保留最后的值。

`axisvars` 按行或列给出位置。用 [`gapvars`](layout.md) 对齐边图的分隔线。七个行块对应六个间隙中心，包括零宽边界。

API 速查　[`axisvars`](/api#MatrixMakie.axisvars-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Any}) · [`axismeta`](/api#MatrixMakie.axismeta-Tuple{Any,%20Symbol}) · [`axisstat`](/api#MatrixMakie.axisstat-Tuple{Any,%20Any,%20Symbol}) · [`marginalaxis`](/api#MatrixMakie.marginalaxis-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot},%20Any})
