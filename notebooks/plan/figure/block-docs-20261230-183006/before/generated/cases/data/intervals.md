---
---



# 双向箭头与共享宽度尺度 {#双向箭头与共享宽度尺度}

[上一张气泡图](flows.md)合计了两个方向的传输量。现在给每个方向留一条平行的斜线。**左下箭头**表示数据从列 I 流到行 J，**右上箭头**表示从行 J 写回列 I。灰色虚线表示该方向当天无传输。

## 先看左上角的四格 {#先看左上角的四格}

取完整矩阵的前两行和前两列。第一行两格都有读写，第二行第一格只有写回，最后一格全天空闲。先用相同宽度画出所有有传输的方向。

```julia
using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "transfers.jl"))
A, rows, cols = transfer_example()
sample = MatrixData(A[1:2, 1:2]; rownames=rows[1:2], colnames=cols[1:2])
@assert A[2, 1].ij === nothing && volume(A[2, 1].ji) == 36
```


在[格内局部坐标](../../guide/glyphs/units.md)中，先沿水平轴画一支只有下侧箭翼的箭。令 `x` 沿箭杆，`y` 垂直于箭杆。`point` 将轮廓平移 0.122 个短边单位，再旋转 45°。`s = 1` 指向右上，`s = -1` 把整支箭绕格心转半圈，箭翼始终朝外。

`w` 是箭杆宽度占短边的比例。宽度为零时，沿原来的方向画三段短线。这个分支只结束当前一支箭的绘制，同格的反向数据仍会用到。

```julia
function half_arrow!(pen, s, w)
    point(x, y) = (s * (x - y + 0.122) / sqrt(2) * cs,
                   s * (x + y - 0.122) / sqrt(2) * cs)
    if iszero(w)
        marks = [point(x + d, 0) for x in (-0.24, 0, 0.24) for d in (-0.064, 0.064)]
        Makie.linesegments!(pen, marks; color="#B5C1CB", linewidth=0.019cs)
        return
    end
    r = w / 2
    b = 0.36 - (0.127 + 0.65w)
    outline = [point(-0.36, r), point(-0.36, -r), point(b + 0.028, -r),
               point(b, -r - 0.09), point(0.36, r)]
    Makie.poly!(pen, outline; color="#136AA7")
end

function pair!(pen; down, up)
    half_arrow!(pen, -1, down)
    half_arrow!(pen,  1, up)
end
```


一次调用 `pair!` 就画完一个格子。即使两个方向都空闲也要画两条虚线，所以这里去掉气泡图的掩膜。画在图例里的箭头也会按各自格子的短边缩放。

```julia
axes_style = (xaxisposition=:top, xticksvisible=false, yticksvisible=false)
width_if_active(t) = iszero(volume(t)) ? 0.0 : 0.065
fig, ax, small = matrixplot(sample; glyph=pair!,
    encode=(down=c -> width_if_active(c.value.ij), up=c -> width_if_active(c.value.ji)),
    gridvisible=true, gridcolor="#B5C1CB", gridwidth=1.4,
    axis=(; axes_style..., aspect=DataAspect()), figure=(size=(395, 380),))
hidespines!(ax)
fig
```



![放大的四格中，第一行各有两支等宽单边箭头。第二行左格只有右上箭头，右格只有两条虚线](directions.png)


## 让两个方向共用宽度尺度 {#让两个方向共用宽度尺度}

J01 从 I01 读了 28 GiB，也写回 28 GiB。从 I02 读取 120 GiB，却只写回 65 GiB。现在让箭杆宽度与各自的传输量成正比，第一格仍然等宽，第二格的读取箭头应当更粗。

`Source(:value, f)` 会把 `Link` 交给 `f`。两条规则声明相同的 `share=:volume`，让尺度在两组数据中一起找上限。单独复用同一个自动尺度配置时，各通道仍会各自准备范围。先用这四格检查差别。

```julia
width_scale = Scale(domain=(0, nothing), range=(0, 0.115), share=:volume)
widths = (down=Source(:value, link -> volume(link.ij)) => width_scale,
          up=Source(:value, link -> volume(link.ji)) => width_scale)
Makie.update!(small; encode=widths)
fig
```



![同一组四格按传输量改变粗细，右上格的读取箭杆约为写回箭杆的 1.85 倍](widths.png)


四格中最大的写回量是 65 GiB。如果分开定上限，65 和 120 都会画到最粗。共享后，65 对应的宽度为 `0.115 × 65 / 120` 个短边单位。

## 回到九行十二列 {#回到九行十二列}

每三行、每四列分成一组，组间留出四分之一个格子的间隙。用 `Layer` 把图元和两个取值规则放在一起。把三个读写量相同的 `Link` 交给 `GlyphLegend`，图例就能沿用主图的宽度尺度。

```julia
D = MatrixData(A; rownames=rows, colnames=cols)
L = MatrixLayout(D; rowgroups=repeat(1:3; inner=3), colgroups=repeat(1:3; inner=4),
    rowgap=0.25, colgap=0.25)
arrows = Layer(pair!; encode=widths)
full, ax2, p = matrixplot(D, arrows; layout=L, axis=axes_style,
    gridvisible=true, gridcolor="#DCE5ED", figure=(size=(880, 595),))
hidespines!(ax2)
amounts = [20, 60, 120]
key_links = [Link(Transfer(g, 350), Transfer(g, 350)) for g in amounts]
matrixlegend(full[1, 2], p, GlyphLegend(:value; values=key_links,
    labels=string.(amounts), title="GiB per day"); cellsize=56)
full
```



![单色双向箭头按三个节点组排列。J07 行 I03 列的左下箭头粗，右上箭头细，右侧图例给出三种日传输量](volumes.png)


第三组第一行的 J07 向第一组的 I03 写回 18 GiB，只相当于读取量 112 GiB 的约六分之一。[下一篇](relations.md)用速率给箭头上色，看看这支细箭头为何更深。

API 速查　[`cs`](/api#MatrixMakie.cs) · [`Source`](/api#MatrixMakie.Source) · [`Scale`](/api#MatrixMakie.Scale) · [`Layer`](/api#MatrixMakie.Layer) · [`MatrixLayout`](/api#MatrixMakie.MatrixLayout) · [`GlyphLegend`](/api#MatrixMakie.GlyphLegend) · [`matrixlegend`](/api#MatrixMakie.matrixlegend-Tuple{Any,%20Makie.Plot{MatrixMakie.matrixplot}})
