# # 自定义带参数的图元
#en # Define a glyph with parameters
#
# [浊度与叶绿素 a](../custom.md)在枯水期的相关系数约为 −0.75。先用一条橙弧表示它，再往同一个格子里加丰水期的蓝弧和两期合并的指针。
#en The dry-season correlation between [turbidity and chlorophyll a](../custom.md) is about −0.75. Draw it as an orange arc, then add a blue wet-season arc and a needle for the pooled reading in the same cell.
#
# ## 从正上方量角度
#en ## Measure angles from the top
#
# 用模拟湖泊数据中的第一行第二列。`1:1` 和 `2:2` 保留两个维度，取出的仍是一个矩阵。把相关系数乘以 `π/2` 得到弧度角，−1 在最左端，0 在正上方，+1 在最右端。
#en Use row 1 and column 2 of the simulated lake data. The ranges `1:1` and `2:2` keep both dimensions so the result is still a matrix. Multiply a correlation by `π/2` to get radians. The scale runs from −1 on the left through 0 at the top to +1 on the right.

using CairoMakie, MatrixMakie

include(pkgdir(MatrixMakie, "examples", "lake_water.jl"))
labels, data = lake_water()
drycell = data.dry[1:1, 2:2]
θdry = only(drycell) * π/2
@assert round(rad2deg(θdry); digits=1) == -67.2

# `pen` 的原点在格心，向右、向上为正。把转轴下移 `0.19cs` 给半圆留出空间。用 `sin` 算水平偏移、`cos` 算竖直偏移，角度为零时点就在转轴正上方。半径和线宽都按格子的短边 `cs` 计算。
#en The origin of `pen` is the cell center, with positive x to the right and positive y upward. Shift the pivot down by `0.19cs` to fit the semicircle. Using `sin` for x and `cos` for y puts angle zero directly above the pivot. Both radius and stroke width scale with the shorter cell side `cs`.

dialpoint(r, θ) = (r * sin(θ) * cs, (r * cos(θ) - 0.19) * cs)

function season_arc!(pen; angle=0, radius=0.40, width=0.076, color="#D57113")
    arc(a, b) = [dialpoint(radius, t) for t in range(a, b; length=49)]
    Makie.lines!(pen, arc(-π/2, π/2); color="#DEE7EE", linewidth=width * cs)
    if !iszero(angle)
        Makie.lines!(pen, arc(0, angle); color, linewidth=width * cs)
    end
    Makie.scatter!(pen, dialpoint(radius, angle)...; color, markersize=width * cs)
end
nothing # hide

# 先铺满灰色半圆，再从零刻度画到 `angle`，最后用圆点封住末端。读数为零时只留灰弧和零点。`encode` 只给 `angle` 传常量，其余三个参数沿用函数的默认值。
#en Draw the gray track first, then the colored arc from zero to `angle`. Round the tip with a dot. A zero reading leaves the track and a dot at zero. Supply only a constant `angle` through `encode` to use the other three defaults.

fig, ax, track = matrixplot(drycell; glyph=season_arc!, encode=(angle=θdry,),
    axis=(title="Turb × Chl a    /    Dry",), figure=(size=(370, 250),))
hidedecorations!(ax)
hidespines!(ax)
fig
save("dry_arc.png", fig); # hide
#md deletematrix!(track); # hide

# ![枯水期的橙弧从半圆顶端向左延伸约 67 度](dry_arc.png)
#en ![The dry-season arc extends about 67 degrees to the left of the top of the track.](../../../../generated/cases/custom/dry_arc.png)
#
# ## 在同一个 pen 上组合两条弧和指针
#en ## Draw two arcs and a needle with the same pen
#
# 两次调用 `season_arc!`，固定外弧半径为 0.40，内弧为 0.28。两条弧共用零刻度。指针沿同一路径先画白色粗线，再画深色细线，穿过彩色弧时仍能看清边缘。
#en Call `season_arc!` twice with radii of 0.40 and 0.28. The arcs share a zero tick. Draw the needle twice along the same path, first as a broad white line, then as a narrow dark one. The white edge keeps the needle visible as it crosses an arc.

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
nothing # hide

# 把三个角度直接交给 `season_dial!`。试着把 `width` 改为 0.05，或用 `wetcolor=:teal` 改内弧颜色。每个关键字都可以独立覆盖。
#en Pass the three angles directly to `season_dial!`. Try setting `width` to 0.05 or `wetcolor=:teal` to change the inner arc. Each keyword can be overridden independently.

angles = (outer=θdry, inner=data.wet[1, 2] * π/2, needle=data.value[1, 2] * π/2)
fig2, ax2, dial = matrixplot(drycell; glyph=season_dial!, encode=angles,
    axis=(title="Turb × Chl a    /    Both seasons",), figure=(size=(370, 250),))
hidedecorations!(ax2)
hidespines!(ax2)
fig2
save("one_dial.png", fig2); # hide
#md deletematrix!(dial); # hide

# ![橙弧和蓝弧都指向左边，深色指针从圆心偏向右上方](one_dial.png)
#en ![Both colored arcs extend left and the dark needle points up and to the right.](../../../../generated/cases/custom/one_dial.png)
#
# ## 放在一起读三个格子
#en ## Compare three cells
#
# 再取总磷与总氮、浊度与透明度。先把每对指标的三个角度算好，组成一行三列的命名元组矩阵。`encode=c -> c.value` 直接把这一格的参数交给图元。
#en Add total phosphorus with total nitrogen, and turbidity with Secchi depth. Precompute three angles per pair and store the named tuples in a one-row matrix. The rule `encode=c -> c.value` passes each tuple to the glyph.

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
save("dials.png", fig3); # hide
#md deletematrix!(dials); # hide

# ![三个放大表盘从左到右依次是两弧与指针方向相反、全部向右、全部向左](dials.png)
#en ![The first dial has opposing arcs and needle. All readings point right on the second dial and left on the third.](../../../../generated/cases/custom/dials.png)
#
# 第一格两弧向左、指针向右。中间一格三个读数都为正，最后一格都为负。换成完整的 8 × 8 方阵时，可以把三张原始系数表留在 `MatrixData` 里，让[映射](mappings.md)逐格计算角度。
#en Only the first dial has two arcs to the left and a needle to the right. The middle pair has three positive correlations and the last has three negative ones. For the full 8 × 8 matrix, keep the three original tables in `MatrixData` and let the [mapping](mappings.md) compute the angles.
#
# API 速查　[`matrixplot`](@ref) · [`MatrixData`](@ref) · [`cs`](@ref)
#en API reference　[`matrixplot`](@ref) · [`MatrixData`](@ref) · [`cs`](@ref)
