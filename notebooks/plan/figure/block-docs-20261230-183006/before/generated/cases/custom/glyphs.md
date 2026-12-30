---
---



# 自定义带参数的图元 {#自定义带参数的图元}

[浊度与叶绿素 a](../custom.md)在枯水期的相关系数约为 −0.75。先用一条橙弧表示它，再往同一个格子里加丰水期的蓝弧和两期合并的指针。

## 从正上方量角度 {#从正上方量角度}

用模拟湖泊数据中的第一行第二列。`1:1` 和 `2:2` 保留两个维度，取出的仍是一个矩阵。把相关系数乘以 `π/2` 得到弧度角，−1 在最左端，0 在正上方，+1 在最右端。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "lake_water.jl"))
labels, data = lake_water()
drycell = data.dry[1:1, 2:2]
θdry = only(drycell) * π/2
@assert round(rad2deg(θdry); digits=1) == -67.2
```


`pen` 的原点在格心，向右、向上为正。把转轴下移 `0.19cs` 给半圆留出空间。用 `sin` 算水平偏移、`cos` 算竖直偏移，角度为零时点就在转轴正上方。半径和线宽都按格子的短边 `cs` 计算。

```julia
dialpoint(r, θ) = (r * sin(θ) * cs, (r * cos(θ) - 0.19) * cs)

function season_arc!(pen; angle=0, radius=0.40, width=0.076, color="#D57113")
    arc(a, b) = [dialpoint(radius, t) for t in range(a, b; length=49)]
    Makie.lines!(pen, arc(-π/2, π/2); color="#DEE7EE", linewidth=width * cs)
    if !iszero(angle)
        Makie.lines!(pen, arc(0, angle); color, linewidth=width * cs)
    end
    Makie.scatter!(pen, dialpoint(radius, angle)...; color, markersize=width * cs)
end
```


先铺满灰色半圆，再从零刻度画到 `angle`，最后用圆点封住末端。读数为零时只留灰弧和零点。`encode` 只给 `angle` 传常量，其余三个参数沿用函数的默认值。

```julia
fig, ax, track = matrixplot(drycell; glyph=season_arc!, encode=(angle=θdry,),
    axis=(title="Turb × Chl a    /    Dry",), figure=(size=(370, 250),))
hidedecorations!(ax)
hidespines!(ax)
fig
```



![枯水期的橙弧从半圆顶端向左延伸约 67 度](dry_arc.png)


## 在同一个 pen 上组合两条弧和指针 {#在同一个-pen-上组合两条弧和指针}

两次调用 `season_arc!`，固定外弧半径为 0.40，内弧为 0.28。两条弧共用零刻度。指针沿同一路径先画白色粗线，再画深色细线，穿过彩色弧时仍能看清边缘。

```julia
function season_dial!(pen; outer=0, inner=0, needle=0, width=0.076,
                      drycolor="#D57113", wetcolor="#087FBB", ink="#132C43")
    season_arc!(pen; angle=outer, radius=0.40, width, color=drycolor)
    season_arc!(pen; angle=inner, radius=0.28, width, color=wetcolor)
    Makie.lines!(pen, [dialpoint(0.22, 0), dialpoint(0.46, 0)];
                 color="#93A6B5", linewidth=0.012cs)
    hand = [dialpoint(0, 0), dialpoint(0.45, needle)]
    Makie.lines!(pen, hand; color=:white, linewidth=0.062cs)
    Makie.lines!(pen, hand; color=ink, linewidth=0.032cs)
    Makie.scatter!(pen, dialpoint(0, 0)...; color=ink, markersize=0.10cs)
end
```


把三个角度直接交给 `season_dial!`。试着把 `width` 改为 0.05，或用 `wetcolor=:teal` 改内弧颜色。每个关键字都可以独立覆盖。

```julia
angles = (outer=θdry, inner=data.wet[1, 2] * π/2, needle=data.value[1, 2] * π/2)
fig2, ax2, dial = matrixplot(drycell; glyph=season_dial!, encode=angles,
    axis=(title="Turb × Chl a    /    Both seasons",), figure=(size=(370, 250),))
hidedecorations!(ax2)
hidespines!(ax2)
fig2
```



![橙弧和蓝弧都指向左边，深色指针从圆心偏向右上方](one_dial.png)


## 放在一起读三个格子 {#放在一起读三个格子}

再取总磷与总氮、浊度与透明度。先把每对指标的三个角度算好，组成一行三列的命名元组矩阵。`encode=c -> c.value` 直接把这一格的参数交给图元。

```julia
indices = [(1, 2), (3, 4), (1, 8)]
titles = [labels[i] * " × " * labels[j] for (i, j) in indices]
readings = [(outer=data.dry[i, j] * π/2, inner=data.wet[i, j] * π/2,
             needle=data.value[i, j] * π/2) for (i, j) in indices]
@assert first(readings) == angles
strip = MatrixData(reshape(readings, 1, 3); colnames=titles)
fig3, ax3, dials = matrixplot(strip; glyph=season_dial!, encode=c -> c.value,
    gridvisible=true, gridcolor="#D4DFE8", gridwidth=1,
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
          yticklabelsvisible=false, xticklabelpad=10),
    figure=(size=(790, 250),))
hidespines!(ax3)
fig3
```



![三个放大表盘从左到右依次是两弧与指针方向相反、全部向右、全部向左](dials.png)


第一格两弧向左、指针向右。中间一格三个读数都为正，最后一格都为负。换成完整的 8 × 8 方阵时，可以把三张原始系数表留在 `MatrixData` 里，让[映射](mappings.md)逐格计算角度。

API 速查　[`matrixplot`](/api#MatrixMakie.matrixplot) · [`MatrixData`](/api#MatrixMakie.MatrixData) · [`cs`](/api#MatrixMakie.cs)
