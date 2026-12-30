# # 鼠标定位与图元拾取
#en # Mouse position and glyph picking
#
# 鼠标在某一格里，可能正好压在星号上，也可能落在气泡外的空白处。`mousecell(p)` 按位置查 `p` 的数据，`pickcell(p)` 则检查后端在这个位置拾取到的最上层图元。
#en A pointer inside a cell might be over a star or in the blank space around a bubble. `mousecell(p)` looks up the data of `p` at that position. `pickcell(p)` inspects the topmost glyph picked by the backend.
#
# ## 准备空格、间隙和重叠标记
#en ## Set up empty cells, a gap and overlapping markers
#
# 气泡读取偏差矩阵 `A`，白星来自独立的标记矩阵 `P`。按均值排序后，S1 在第三行。沿这一行可以同时找到白星、零值空格和列分组之间的间隙。先用 CairoMakie 画出点击时要对照的图。
#en Bubbles read deviations from `A`. A white star comes from an independent flag matrix `P`. Sorting by mean puts S1 in row 3. Follow it to find the star, an empty cell at zero and the gap between column groups. First draw a static reference with CairoMakie.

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
save("picking.png", fig); # hide

# ![第三行的 F10 有白星覆盖红色气泡，跨过分块间隙后，F6 是零值空格](picking.png)
#en ![A white star covers the red F10 bubble in row 3. The first cell past the gap, F6, is empty.](../../../../generated/guide/axes/picking.png)
#
# 没有桌面窗口时，仍然能用 [`cellat`](cells.md) 核对两层绑定和间隙。S1 的 F10 显示在 `(3, 3)`，原始索引是 `(1, 10)`。F6 的值舍入后为零，`Nonzero` 跳过了这个气泡。
#en Without a desktop window, use [`cellat`](cells.md) to check the two bindings and the gap. F10 for S1 appears at `(3, 3)` and comes from `(1, 10)`. The F6 value rounds to zero, so `Nonzero` skips that bubble.

xy = cellcenter(dots, 3, 3)
@assert cellat(dots, xy).value == -0.92
@assert cellat(flags, xy).value == 1
@assert cellat(dots, cellcenter(dots, 3, 6)).value == 0
gap = only(colgaps(dots)).center
@assert gap == 5.125
@assert isnothing(gapat(dots, xy)) && isnothing(gapat(dots, cellcenter(dots, 3, 6)))
@assert gapat(dots, gap, xy[2]).col.index == 1 && isnothing(gapat(dots, gap, xy[2]).row)
@assert isnothing(cellat(dots, gap, xy[2]))

# ## 在 GLMakie 窗口中点击
#en ## Click in a GLMakie window
#
# 在有图形桌面的机器上，从仓库根目录用 `julia --project=.` 启动 Julia。依次运行上面的代码和下面的代码。仓库环境包含 GLMakie。若使用自己的项目，需要在该项目中安装 GLMakie。激活后端后，左键单击窗口，结果打印到 Julia 终端。
#en On a desktop, start Julia with `julia --project=.` at the repository root. Run the code above, then the block below. The repository environment includes GLMakie. If you use your own project, install GLMakie there. After activating the backend, left-click in the window to print results in Julia.
#
#md # ```julia
#md # import GLMakie
#md # GLMakie.activate!()
#md # screen = display(GLMakie.Screen(), fig)
#md #
#md # listener = on(events(fig).mousebutton) do event
#md #     event.button == Mouse.left && event.action == Mouse.press || return
#md #     c = mousecell(dots)
#md #     hit = pickcell(dots)
#md #     println("gap = ", gapat(dots, Makie.mouseposition(ax)))
#md #     if isnothing(c)
#md #         println("position = nothing")
#md #     else
#md #         println("position = ", (c.row, c.col), "  A", (c.i, c.j), " = ", c.value)
#md #     end
#md #     if isnothing(hit)
#md #         println("pick = nothing")
#md #     else
#md #         source = hit.layer === flags ? "P" : "A"
#md #         h = hit.cell
#md #         println("pick = ", source, (h.i, h.j), " = ", h.value)
#md #     end
#md # end
#md # ```
#
# ## 在第三行试四个位置
#en ## Try four positions in the third row
#
# | 点击位置 | `mousecell(dots)` | `pickcell(dots)` | 间隙 |
# |:---|:---|:---| :--- |
# | F10 白星中心 | `A[1, 10]` 为 `-0.92` | 星号层 `flags`，`P[1, 10]` 为 1 | `nothing` |
# | F10 红色气泡内，避开白星 | 同一格，仍为 `-0.92` | 气泡层 `dots`，值为 `-0.92` | `nothing` |
# | F6 空格中心 | `A[1, 6]` 为 0 | `nothing` | `nothing` |
# | F3 与 F6 的间隙中央 | `nothing` | `nothing` | 列 1 |
#en | Click position | `mousecell(dots)` | `pickcell(dots)` | Gap |
#en |:---|:---|:---| :--- |
#en | Center of the F10 star | `A[1, 10]` is `-0.92` | Star layer `flags`, `P[1, 10]` is 1 | `nothing` |
#en | Red part of F10 away from the star | Same cell, still `-0.92` | Bubble layer `dots`, value `-0.92` | `nothing` |
#en | Center of the empty F6 cell | `A[1, 6]` is 0 | `nothing` | `nothing` |
#en | Middle of the gap between F3 and F6 | `nothing` | `nothing` | Column 1 |
#
# `pickcell(dots)` 可以命中同组的其他图层。`hit.layer` 是所属的 `MatrixPlot`，`hit.plot` 和 `hit.index` 是后端命中的绘图对象及其局部索引。要回查原矩阵，请用 `hit.cell.i`、`hit.cell.j` 和 `hit.cell.data`。一个图元可以由多个绘图命令组成，局部索引只在对应绘图对象内有意义。
#en `pickcell(dots)` can hit other layers in the same group. `hit.layer` identifies the owning `MatrixPlot`. The backend returns the picked plot and its local index as `hit.plot` and `hit.index`. Use `hit.cell.i`, `hit.cell.j` and `hit.cell.data` to recover the original entry. A glyph may use several drawing commands, so its local index only has meaning within the picked plot.
#
# 鼠标在绘图区外或整组矩阵隐藏时，两者都返回 `nothing`。只隐藏星号层后，再点击 F10 中心就能拾取气泡。后端若命中普通装饰、其他矩阵或不支持的对象，`pickcell` 返回 `nothing`，不会继续向下搜索。
#en Both queries return `nothing` outside the viewport or when the whole matrix is hidden. Hide only the star layer and click the F10 center again to pick the bubble. If the backend picks a decoration, a different matrix or an unsupported object, `pickcell` returns `nothing` without searching beneath it.
#
# [`gapat`](gaps.md) 直接查主轴当前数据坐标，不受掩膜和显隐影响。点击 F3 和 F6 之间时只有列带命中。
#en [`gapat`](gaps.md) uses current data coordinates on the main axis independently of masks and visibility. Only the column strip matches between F3 and F6.
#
# ## 结束监听
#en ## Stop listening
#
# 在 REPL 中先用第一行隐藏星号并再次点击，结束时运行第二行移除回调。若改成脚本，在注册回调后用 `wait(screen)` 等待窗口关闭，再移除回调。
#en In the REPL, run the first line to hide the star and click again. When finished, run the second line to disconnect the callback. In a script, use `wait(screen)` after registering the callback and disconnect it once the window closes.
#
#md # ```julia
#md # Makie.update!(flags; visible=false)
#md # off(listener)
#md # ```
#
# API 速查　[`mousecell`](@ref) · [`pickcell`](@ref) · [`gapat`](@ref)
#en API reference　[`mousecell`](@ref) · [`pickcell`](@ref) · [`gapat`](@ref)
