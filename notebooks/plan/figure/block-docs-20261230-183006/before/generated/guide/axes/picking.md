---
---



# 鼠标定位与图元拾取 {#鼠标定位与图元拾取}

鼠标在某一格里，可能正好压在星号上，也可能落在气泡外的空白处。`mousecell(p)` 按位置查 `p` 的数据，`pickcell(p)` 则检查后端在这个位置拾取到的最上层图元。

## 准备空格、间隙和重叠标记 {#准备空格、间隙和重叠标记}

气泡读取偏差矩阵 `A`，白星来自独立的标记矩阵 `P`。按均值排序后，S1 在第三行。沿这一行可以同时找到白星、零值空格和列分组之间的间隙。先用 CairoMakie 画出点击时要对照的图。

```julia
using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
D = MatrixData(A; rownames=string.("S", 1:8), colnames=string.("F", 1:10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)
P = zeros(Int, size(A))
P[1, 10] = 1
fig, ax, dots = matrixplot(D; layout=L, glyph=Bubble(), mask=Nonzero(:value), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
flags = matrixplot!(dots, P; glyph=Marker(:star5), mask=Nonzero(:value),
                    encode=(size=0.40cs, color=:white))
fig
```



![第三行的 F10 有白星覆盖红色气泡，跨过分块间隙后，F6 是零值空格](picking.png)


没有桌面窗口时，仍然能用 [`cellat`](cells.md) 核对两层绑定和间隙。S1 的 F10 显示在 `(3, 3)`，原始索引是 `(1, 10)`。F6 的值舍入后为零，`Nonzero` 跳过了这个气泡。

```julia
xy = cellcenter(dots, 3, 3)
@assert cellat(dots, xy).value == -0.92
@assert cellat(flags, xy).value == 1
@assert cellat(dots, cellcenter(dots, 3, 6)).value == 0
gap = (L.x.hi[5] + L.x.lo[6]) / 2
@assert isnothing(cellat(dots, gap, xy[2]))
```


## 在 GLMakie 窗口中点击 {#在-GLMakie-窗口中点击}

在有图形桌面的机器上，从仓库根目录用 `julia --project=.` 启动 Julia。依次运行上面的代码和下面的代码。仓库环境包含 GLMakie。若使用自己的项目，需要在该项目中安装 GLMakie。激活后端后，左键单击窗口，结果打印到 Julia 终端。

```julia
import GLMakie
GLMakie.activate!()
screen = display(GLMakie.Screen(), fig)

listener = on(events(fig).mousebutton) do event
    event.button == Mouse.left && event.action == Mouse.press || return
    c = mousecell(dots)
    hit = pickcell(dots)
    if isnothing(c)
        println("position = nothing")
    else
        println("position = ", (c.row, c.col), "  A", (c.i, c.j), " = ", c.value)
    end
    if isnothing(hit)
        println("pick = nothing")
    else
        source = hit.layer === flags ? "P" : "A"
        h = hit.cell
        println("pick = ", source, (h.i, h.j), " = ", h.value)
    end
end
```


## 在第三行试四个位置 {#在第三行试四个位置}

| 点击位置           | `mousecell(dots)`    | `pickcell(dots)`           |
|:-------------- |:-------------------- |:-------------------------- |
| F10 白星中心       | `A[1, 10]` 为 `-0.92` | 星号层 `flags`，`P[1, 10]` 为 1 |
| F10 红色气泡内，避开白星 | 同一格，仍为 `-0.92`       | 气泡层 `dots`，值为 `-0.92`      |
| F6 空格中心        | `A[1, 6]` 为 0        | `nothing`                  |
| F3 与 F6 的间隙中央  | `nothing`            | `nothing`                  |


`pickcell(dots)` 可以命中同组的其他图层。`hit.layer` 是所属的 `MatrixPlot`，`hit.plot` 和 `hit.index` 是后端命中的绘图对象及其局部索引。要回查原矩阵，请用 `hit.cell.i`、`hit.cell.j` 和 `hit.cell.data`。一个图元可以由多个绘图命令组成，局部索引只在对应绘图对象内有意义。

鼠标在绘图区外或整组矩阵隐藏时，两者都返回 `nothing`。只隐藏星号层后，再点击 F10 中心就能拾取气泡。后端若命中普通装饰、其他矩阵或不支持的对象，`pickcell` 返回 `nothing`，不会继续向下搜索。

## 结束监听 {#结束监听}

在 REPL 中先用第一行隐藏星号并再次点击，结束时运行第二行移除回调。若改成脚本，在注册回调后用 `wait(screen)` 等待窗口关闭，再移除回调。

```julia
Makie.update!(flags; visible=false)
off(listener)
```


API 速查　[`mousecell`](/api#MatrixMakie.mousecell-Tuple{Makie.Plot{MatrixMakie.matrixplot}}) · [`pickcell`](/api#MatrixMakie.pickcell-Tuple{Makie.Plot{MatrixMakie.matrixplot}})
