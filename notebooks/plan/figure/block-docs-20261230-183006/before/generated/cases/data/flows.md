---
---



# 结构体矩阵与读写量占比 {#结构体矩阵与读写量占比}

在[传输总量热图](../data.md)里，J07 与 I03 之间有 130 GiB 的读写。它占 J07 全天传输量的多少？换到 I03 一侧看，这对节点又占多少？用气泡面积和颜色同时比较这两个比例。

## 一格保留两个方向 {#一格保留两个方向}

`transfer_example()` 返回一张 `Matrix{Link}` 和两组节点名。矩阵按 `A[j, i]` 索引，先行后列。字段名按传输方向读，`ij` 表示从存储节点 I 读到计算节点 J，`ji` 表示从 J 写回 I。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "transfers.jl"))
A, rows, cols = transfer_example()
link = A[7, 3]
@assert link == Link(Transfer(112, 92), Transfer(18, 435))
@assert link.ij.gib == 112 && link.ji.mib_per_s == 435
```


`Transfer(gib, mib_per_s)` 的两个整数分别是一天的传输量和实际传输期间的平均速率。`Link` 的两个字段都是 `Union{Nothing,Transfer}` 类型。一个方向全天无传输时，用 `nothing` 表示。`volume` 把它计为 0 GiB，这个方向没有速率读数。

```julia
@assert A[2, 1] == Link(nothing, Transfer(36, 150))
@assert volume(A[2, 1].ij) == 0
@assert total_gib(A[2, 1]) == 36
@assert A[2, 2] == Link(nothing, nothing)
```


## 分别计算行总量和列总量 {#分别计算行总量和列总量}

先把 `total_gib` 逐格应用到 `A`。沿第二维求和得到每行总量，沿第一维求和得到每列总量。`vec` 把结果转成行列元数据需要的向量。主矩阵仍是 `A`，`c.value` 仍是一条完整的 `Link`。

```julia
F = total_gib.(A)
row_totals = vec(sum(F; dims=2))
col_totals = vec(sum(F; dims=1))
D = MatrixData(A; rownames=rows, colnames=cols,
    rowdata=(total=row_totals,), coldata=(total=col_totals,))
@assert sum(row_totals) == sum(col_totals) == sum(F)
```


两个 `Source` 都取当前格的双向总量，只换分母。分母为零时返回 `missing`，该行或列没有可比较的份额。用 `Where` 跳过双向都空闲的格子。另一个方向仍在传输的格子会保留。

```julia
share(link, total) = iszero(total) ? missing : total_gib(link) / total
by_row = Source(c -> share(c.value, c.rowdata.total))
by_col = Source(c -> share(c.value, c.coldata.total))
active = Where(c -> total_gib(c.value) > 0)
```


## 两组占比，两份图例 {#两组占比，两份图例}

行占比从 0 到 30%，直径从 0 到格子短边的 84%。用 `sqrt` 让面积与份额成正比。列占比用 0 到 50% 的蓝色渐变。两个上限都留出一点余量，`outside=:error` 会在新数据越界时提醒你调整范围。

```julia
diameter = Scale(sqrt; domain=(0, 0.30), range=(0, 0.84), outside=:error)
shade = Scale(domain=(0, 0.50), outside=:error)
fig, ax, bubbles = matrixplot(D; glyph=Bubble(), mask=active,
    encode=(size=by_row => diameter, color=by_col => shade),
    colormap=["#75BDE0", "#2988C0", "#0A4E88", "#082F5B"],
    gridvisible=true, gridcolor="#DCE5ED",
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false),
    figure=(size=(930, 580),))
hidespines!(ax)
```


原始 `Link` 本身没有行列总量。大小图例用 `MatrixMakie.prepare` 将选好的比例换成直径，再通过 `samples` 复用气泡图元。颜色条沿用列占比尺度的六个等距刻度，只把标签改成百分数。

```julia
to_size = MatrixMakie.prepare(diameter, ())
percent = [5, 15, 30]
sizes = GlyphLegend(; title="Row share", labels=string.(percent, "%"),
    samples=[(size=to_size(x / 100), color="#2988C0") for x in percent])
matrixlegend(fig[1, 2], bubbles, sizes; cellsize=58)
matrixlegend(fig[1, 3], bubbles; title="Column share", labels=string.(0:10:50, "%"))
fig
```



![同一行内气泡越大，所占读写量越高。同一列内蓝色越深，所占读写量越高。右侧分别给出大小图例和竖向颜色条](shares.png)


## 从气泡查回两条记录 {#从气泡查回两条记录}

取 J07 行、I03 列的格心，再查回单元格。节点名中的 J 和 I 表示两类设备。`cellat` 返回的 `c.i` 和 `c.j` 始终按矩阵索引顺序记录原始行号和列号。

```julia
c = cellat(bubbles, cellcenter(bubbles, 7, 3))
@assert (c.i, c.j) == (7, 3) && c.value == link
@assert by_row(c) == 130 / row_totals[7] && by_col(c) == 130 / col_totals[3]
round.((100 * by_row(c), 100 * by_col(c)); digits=1)
```


```ansi
(17.2, 16.0)
```


这 130 GiB 约占 J07 全天传输量的 **17.2%**，占 I03 全天传输量的 **16.0%**。其中 112 GiB 来自读取。要看出读写量的差别，[下一篇](intervals.md)把气泡换成两支单边箭头，让两个方向分别占一条斜线。

API 速查　[`MatrixData`](/api#MatrixMakie.MatrixData) · [`Source`](/api#MatrixMakie.Source) · [`Where`](/api#MatrixMakie.Where) · [`Scale`](/api#MatrixMakie.Scale) · [`Bubble`](/api#MatrixMakie.Bubble) · [`MatrixMakie.prepare`](/api#MatrixMakie.prepare-Tuple{Scale,%20Any}) · [`GlyphLegend`](/api#MatrixMakie.GlyphLegend) · [`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}}) · [`cellat`](/api#MatrixMakie.cellat-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Real,%20Real})
