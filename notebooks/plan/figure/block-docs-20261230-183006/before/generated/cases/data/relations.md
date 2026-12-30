---
---



# 传输速率与双向图例 {#传输速率与双向图例}

J07 从 I03 读了 112 GiB，写回 18 GiB。为什么[上一张图](intervals.md)里较细的箭头反而应该画得更深？给两个方向分别填入传输期间的平均速率，再用图例把方向、量和速率分开说明。

## 沿用同一对节点 {#沿用同一对节点}

`Link.ij` 和 `Link.ji` 各自保存一条 `Transfer` 或 `nothing`。传输量按一天累计，单位是 GiB。速率的单位是 MiB/s。换成自己的日志时，同一方向的平均速率可以用 `1024 * gib / active_seconds` 计算，全天没有传输时保留 `nothing`。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "transfers.jl"))
A, rows, cols = transfer_example()
D = MatrixData(A; rownames=rows, colnames=cols)
L = MatrixLayout(D; rowgroups=repeat(1:3; inner=3), colgroups=repeat(1:3; inner=4),
    rowgap=0.25, colgap=0.25)
@assert (A[7, 3].ij.mib_per_s, A[7, 3].ji.mib_per_s) == (92, 435)
```


## 给单边箭头加圆角 {#给单边箭头加圆角}

两支粗箭头并排时，内侧的直边留出一条白缝，箭翼只向外伸。沿用上一页的轮廓，用[贝塞尔路径](../../guide/glyphs/custom_glyphs.md)把箭尾和箭翼转角修圆。`r` 是半个杆宽，`x` 是圆尾与直边的交点横坐标，`b` 决定箭翼从哪里开始。

```julia
function arrow_path(point, w)
    move(x, y) = Makie.MoveTo(point(x, y)...)
    line(x, y) = Makie.LineTo(point(x, y)...)
    curve(a, b, c, d, e, f) = Makie.CurveTo(point(a, b)..., point(c, d)..., point(e, f)...)
    r = w / 2
    x = -0.36 + r
    b = 0.36 - (0.127 + 0.65w)
    Makie.BezierPath([
        move(x, r), curve(x - 4r/3, r, x - 4r/3, -r, x, -r),
        line(b + 0.021, -r),
        curve(b + 0.029, -r, b + 0.031, -r - 0.004, b + 0.028, -r - 0.013),
        line(b, -r - 0.09),
        curve(b - 0.004, -r - 0.102, b + 0.004, -r - 0.105, b + 0.014, -r - 0.097),
        line(0.355, r - 0.017), curve(0.368, r - 0.005, 0.365, r, 0.348, r),
        Makie.ClosePath()
    ])
end
```


路径的坐标都是普通数值，交给 `poly!` 时通过 `scale=cs` 一次换成格内尺寸。画虚线时给每个端点乘上 `cs`。先判断传输量是否为零，只有画实心箭头时才读取 `t.mib_per_s`。

```julia
function transfer_arrow!(pen, t, w, s)
    point(x, y) = (s * (x - y + 0.122) / sqrt(2), s * (x + y - 0.122) / sqrt(2))
    if iszero(w)
        marks = [map(u -> u * cs, point(x + d, 0))
                 for x in (-0.24, 0, 0.24) for d in (-0.064, 0.064)]
        Makie.linesegments!(pen, marks; color="#B5C1CB", linewidth=0.019cs)
    else
        Makie.poly!(pen, arrow_path(point, w); scale=cs, color=t.mib_per_s)
    end
end

function duplex!(pen; link, down, up)
    transfer_arrow!(pen, link.ij, down, -1)
    transfer_arrow!(pen, link.ji, up, 1)
end
```


## 两个方向共用一条颜色条 {#两个方向共用一条颜色条}

`link=c -> c.value` 把完整记录交给图元，另外两个通道只负责宽度。这里把宽度的输入范围固定在 0 到 120 GiB，方便跨天比较。超过上限会报错。若希望跟随当天最大值，可以换回[上一页](intervals.md)的 `domain=(0, nothing)`。

两次 `poly!` 都传入原始速率，由同一层的 `colorrange` 和 `colormap` 着色。速率从 50 增至 550 MiB/s 时，蓝色逐渐加深。把竖向颜色条放在主图同一行，刻度每隔 50 MiB/s 标一次。

```julia
thickness = Scale(domain=(0, 120), range=(0, 0.115), share=:volume, outside=:error)
blues = ["#75BDE0", "#4CA3D3", "#2988C0", "#136AA7", "#0A4E88", "#082F5B"]
arrows = Layer(duplex!; colormap=blues, colorrange=(50, 550),
    encode=(link=c -> c.value,
            down=Source(:value, x -> volume(x.ij)) => thickness,
            up=Source(:value, x -> volume(x.ji)) => thickness))
fig, ax, p = matrixplot(D, arrows; layout=L, gridvisible=true,
    gridcolor="#DCE5ED", gridwidth=0.95, figure=(size=(978, 758),),
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
          xticklabelpad=10, yticklabelpad=12))
hidespines!(ax)
bar = matrixlegend(fig[1, 2], p; vertical=true, values=50:50:550,
    title="Transfer rate (MiB/s)")
bar.width = 19
bar.spinewidth = 0
bar.ticksize = 5
bar.tickwidth = 1
bar.ticklabelsize = 15
```


## 固定速率，比较方向和传输量 {#固定速率，比较方向和传输量}

底部图例都用 350 MiB/s。左边三个样本只改变哪个方向有记录。右边三个样本让两支箭一样粗，标签表示**每个方向**的 GiB 数。每个样本都是完整的 `Link`，用 `GlyphLegend(:value; values=...)` 就可以重新执行同一套映射。

```julia
keys_row = GridLayout(fig[2, 1:2]; tellwidth=false, halign=:center)
Label(keys_row[1, 1], "Direction"; font=:bold)
Label(keys_row[1, 5], "GiB per day"; font=:bold)
t = Transfer(55, 350)
samples = [(Link(t, nothing), "Read I → J"), (Link(nothing, t), "Write J → I"),
           (Link(nothing, nothing), "Idle")]
for g in (20, 60, 120)
    both = Transfer(g, 350)
    push!(samples, (Link(both, both), string(g)))
end
for (slot, (link, label)) in zip((2, 3, 4, 6, 7, 8), samples)
    spec = GlyphLegend(:value; values=[link], labels=[label])
    key = matrixlegend(keys_row[1, slot], p, spec; cellsize=50)
    key.axis.yticklabelsize = 15
    key.axis.yticklabelpad = 2
end
colgap!(keys_row, 13)
colgap!(keys_row, 4, 32)
rowsize!(fig.layout, 2, 52)
fig
```



![九行十二列的双向传输矩阵，J07 与 I03 的读取箭头粗而浅，写回箭头细而深。右侧速率颜色条与矩阵等高，下方是方向和传输量图例](duplex.png)


## 找出跨组的大流量慢传输 {#找出跨组的大流量慢传输}

回到 J07 与 I03。左下箭头粗而浅，表示 **112 GiB、92 MiB/s**。右上箭头细而深，表示 **18 GiB、435 MiB/s**。还可以让 `Where` 找出分属不同组、任一方向达到 90 GiB 且该方向速率低于 150 MiB/s 的节点对。

```julia
slow(t) = !isnothing(t) && t.gib >= 90 && t.mib_per_s < 150
across = Where(c -> c.rowgroup != c.colgroup)
large_slow = Where(c -> slow(c.value.ij) || slow(c.value.ji))
Makie.update!(p; mask=across & large_slow)
@assert cellat(p, cellcenter(p, 7, 3)).value == A[7, 3]
fig
```



![筛选后只有 J04 与 I09、J07 与 I03 两格保留，J04 只有写回，J07 仍能看到两个方向](cross_group.png)


掩膜选择整格，所以 J07 那支快速写回的细箭头仍在。另一格 J04 与 I09 只有写回，左下的虚线表示读取量为零。用 `Makie.update!(p; mask=nothing)` 恢复全图，或回到[多类型数据](../data.md)对照最初的总量热图。

API 速查　[`Layer`](/api#MatrixMakie.Layer) · [`Scale`](/api#MatrixMakie.Scale) · [`cs`](/api#MatrixMakie.cs) · [`GlyphLegend`](/api#MatrixMakie.GlyphLegend) · [`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}}) · [`Where`](/api#MatrixMakie.Where) · [`cellcenter`](/api#MatrixMakie.cellcenter-Tuple{MatrixLayout,%20Integer,%20Integer}) · [`cellat`](/api#MatrixMakie.cellat-Tuple{Makie.Plot{MatrixMakie.matrixplot},%20Real,%20Real})
