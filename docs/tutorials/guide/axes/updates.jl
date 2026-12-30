# # 更新、显隐与删除
#en # Updates, visibility and removal
#
# 气泡和星号共用偏差矩阵与阈值，菱形另读复核表。改动之前，先区分变的是某一层的外观、某一份矩阵，还是大家共用的行列信息。
#en Bubbles and stars share the deviations and thresholds. Diamonds use a separate review matrix. Choose an update according to whether the change affects one layer, a data binding or the shared row and column information.
#
# ## 准备两份数据绑定
#en ## Set up two data bindings

using CairoMakie, MatrixMakie, Random, Statistics

A = round.(2 .* rand(Xoshiro(1178), 8, 10) .- 1; digits=2)
r = mean.(eachrow(A))
s = mean.(eachcol(A))
T = fill(0.90, size(A))
R = Int.(A .<= -0.90)
rows = (name=string.("S", 1:8), weight=ones(8))
D = MatrixData((value=A, target=T); rowdata=rows, rownames=:name,
               colnames=string.("F", 1:10))
L = MatrixLayout(D; rowperm=sortperm(r), colperm=sortperm(s),
    rowgroups=r .< 0, colgroups=s .< 0, rowgap=0.25, colgap=0.25)

fig, ax, dots = matrixplot(D; layout=L, glyph=Bubble(), colormap=:RdBu,
    encode=(size=c -> 0.86 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    gridvisible=true, gridcolor=:gray85, gridwidth=1, figure=(size=(680, 550),))
stars = matrixplot!(dots; glyph=Marker(:star5),
    mask=Where(c -> c.value >= c.data.target),
    encode=(size=0.40cs, color=:white))
review = matrixplot!(dots, R; glyph=Marker(:diamond), mask=Nonzero(:value),
    encode=(size=0.32cs, color=:gold, strokecolor=:white, strokewidth=1))
fig
save("before.png", fig); # hide

# ![白星标记不小于 0.90 的正偏差，S1 的 F10 为红色气泡，带金色复核标记](before.png)
#en ![White stars flag values of at least 0.90. The red F10 bubble in S1 has a gold review marker.](../../../../generated/guide/axes/before.png)
#
# ## 替换矩阵或通知原地修改
#en ## Replace matrices or report in-place edits
#
# 用 `updatedata!` 替换数据。关键字形式只替换指定矩阵，其他矩阵保留。从 `stars` 把阈值降低到 `0.85`，`dots` 也读到新阈值，独立复核表不变。若同时收到多份新数据，可以一次传入 `value=B, target=T2`。
#en Use `updatedata!` to replace data. The keyword form replaces only the named matrices. Lowering the threshold to `0.85` through `stars` also updates the threshold seen by `dots`. The separate review matrix stays unchanged. To update several matrices at once, pass `value=B, target=T2` together.

T2 = fill(0.85, size(A))
updatedata!(stars; target=T2)
xy = cellcenter(dots, 1, 10; index=:original)
@assert cellat(dots, xy).data.target == 0.85
@assert cellat(review, xy).value == 1

# 已经改了原数组的内容时，用 `notifydata!` 触发重新计算。指定字段可缩小通知范围，省略字段通知整份绑定。多份绑定一起改动时，每份选一个图层作为代表。
#en After editing an array in place, use `notifydata!` to trigger recomputation. Name the fields that changed or omit the names for the whole binding. For simultaneous edits to several bindings, pass one representative layer per binding.

A[1, 6] = 0.85
notifydata!(dots, :value)
A[1, 10] = 0.95
R[1, 10] = 0
notifydata!(stars, review)
@assert cellat(stars, xy).value == 0.95
@assert cellat(review, xy).value == 0

# S1 的 F6 从空格变成带星号的蓝色气泡，F10 从红色变成蓝色，复核标记消失。行列排序和分组仍按初始均值确定，替换数据不会自动重新排序。
#en In S1, F6 changes from an empty cell to a blue bubble with a star. F10 switches from red to blue and loses its review marker. Order and groups still reflect the initial means. Changing data does not rerun the sort.
#
# 完整替换用位置参数，例如 `updatedata!(review, R2)`。多矩阵绑定要带齐原有名称，如 `updatedata!(dots, (value=B, target=T2))`。`updatedata!(p; rowdata=M)` 中的 `rowdata` 也会被当成矩阵名。
#en Use a positional argument for a full replacement, as in `updatedata!(review, R2)`. Preserve every matrix name, as in `updatedata!(dots, (value=B, target=T2))`. Even `rowdata` in `updatedata!(p; rowdata=M)` denotes a matrix name.
#
# ## 更新共享行列信息
#en ## Update shared metadata
#
# 从独立的复核层加高 S1，再在原向量上改名，只通知 `:name`。三个图层的位置和刻度一起更新。行高改变后，重新查询格心。
#en Increase the height of S1 through the independent review layer, then edit the name in place and notify just `:name`. Positions and labels update together across all layers. Query the center again after the height changes.

weights = [1.5; ones(7)]
updatemeta!(review; rowdata=(weight=weights,), rowweights=:weight)
rows.name[1] = "S1a"
notifymeta!(dots; rowdata=(:name,))
@assert matrixlayout(stars).y.widths[3] == 1.5
@assert cellat(review, cellcenter(review, 3, 3)).rowname == "S1a"
fig
save("changed.png", fig); # hide

# ![第三行加高并改名为 S1a，F10 和 F6 两个蓝色气泡都带有白星](changed.png)
#en ![Row three is taller and relabeled S1a. The blue F10 and F6 bubbles both have stars.](../../../../generated/guide/axes/changed.png)
#
# `updatemeta!` 可在同一次调用里改两侧的已有字段、标签和权重来源，省略项保留。建图后两侧的字段名集合固定。原地修改直接传入的标签或权重向量时，用 `notifymeta!(dots)` 通知全部共享元数据。
#en `updatemeta!` can change existing fields, labels and weight sources on both axes in one call. Omitted settings are retained. The set of field names on each axis is fixed at creation. After editing direct label or weight vectors in place, use `notifymeta!(dots)` to notify all shared metadata.
#
# [条件式间隙](gaps.md)随同轴字段更新。`LevelGaps` 使用声明的字段，普通函数会在任一同轴字段更新时重算。保留 `rowgaps(p)` 快照以对照旧位置，或把 `gapvars(p, :row)` 的节点直接交给原生图形。
#en [Conditional gaps](gaps.md) follow metadata updates. `LevelGaps` uses its declared fields. Functions rerun on any field change along that axis. Keep a `rowgaps(p)` snapshot for comparison or pass nodes from `gapvars(p, :row)` directly to native plots.
#
# ## 重分组前检查框选编号
#en ## Check selected block numbers before regrouping
#
# 另建一个 3×4 小例。行间距用标量，排除间距向量长度不符的干扰。把三段合成一段时，第 3 行块消失。先观察拒绝，再换成按结构选框并重试。
#en Start a separate 3×4 example. A scalar row gap rules out a vector length mismatch. Combining three runs removes row block 3. Observe the rejection, then retry with a structural selection.

M = reshape(1:12, 3, 4)
groups = [:B, :A, :A]
example = MatrixData(M; rowdata=(group=groups, area=[2,1,3]), coldata=(group=[:Y,:X,:Y,:X],),
                     rowweights=[1,2,1], colweights=[1.5,1,0.5,2])
layout = MatrixLayout(example; rowperm=[3,1,2], colperm=[2,4,1,3],
    rowgroups=:group, colgroups=:group, rowgap=0.25, colgap=0.5)
_, _, p = matrixplot(example; layout, blockvisible=true, blockmask=[(3, 1)])
old_blocks, old_gaps = matrixblocks(p), rowgaps(p)
edges = gapvars(p, :row)
@assert [b.group for b in rowblocks(p)] == [:A, :B, :A]
@assert size(old_blocks) == (3, 2) && length(old_gaps) == 2
xy3 = cellcenter(p, 3, 1)
one_group = (group=fill(:A, 3),)
rejected = try
    updatemeta!(p; rowdata=one_group)
    false
catch err
    err isa ArgumentError || rethrow()
    true
end
@assert rejected && matrixlayout(p) === layout
@assert size(matrixblocks(p)) == (3, 2) && cellat(p, xy3).value == M[2, 2]
@assert cellat(p, cellcenter(p, 2, 1)).rowdata.group == :B
@assert edges.rects[] == [g.rect for g in old_gaps]
@assert matrixlayout(p).y.limits == (0, 4.5) && matrixlayout(p).x.limits == (0, 5.5)

matrixgrid!(p; blockmask=Diag)
updatemeta!(p; rowdata=one_group)
@assert size(matrixblocks(p)) == (1, 2) && isempty(rowgaps(p))
@assert all(node -> isempty(node[]), edges)
@assert old_blocks[3, 1].originalrows == [2] && old_gaps[2].before.group == :B
updatemeta!(p; rowdata=(group=groups,))
@assert length(edges.centers[]) == 2
deletematrix!(p)

# | 操作 | 块数 | 行间隙 |
# |---|---|---|
# | `[(3, 1)]` 选框 | 3×2 | 2 |
# | 合并被拒，保留原值与范围 | 3×2 | 2 |
# | 换 `Diag` 后合并成功 | 1×2 | 0，旧快照仍有两条 |
# | 恢复原分组 | 3×2 | 2 |
#en | Action | Blocks | Row gaps |
#en |---|---|---|
#en | Select `[(3, 1)]` | 3×2 | 2 |
#en | Merge rejected, values and limits preserved | 3×2 | 2 |
#en | Merge succeeds with `Diag` | 1×2 | 0, snapshot retains two |
#en | Restore groups | 3×2 | 2 |
#
# ## 单层属性和整体显隐
#en ## Layer attributes and group visibility
#
# 用 `Makie.update!` 将星号改为只标记严格超过阈值的格子，暂时隐藏菱形。`matrixvisible!` 控制整组矩阵图层和共享网格，重新显示整组时保留各层自己的开关。
#en Use `Makie.update!` to mark only values strictly above the threshold and temporarily hide the diamonds. `matrixvisible!` controls the whole matrix and shared grid. Showing the group again preserves each layer’s own setting.

Makie.update!(stars; mask=Where(c -> c.value > c.data.target))
Makie.update!(review; visible=false)
matrixvisible!(dots, false)
matrixvisible!(stars, true)
@assert !review.visible[]

# `Makie.update!(p; encode=...)` 会替换整组映射，需要一并传入想保留的通道。整组显隐不会隐藏原生 Axis 的标签或轴上的其他 Makie 图。
#en `Makie.update!(p; encode=...)` replaces the complete encoding. Include any channels you want to keep. Group visibility leaves native Axis labels and unrelated Makie plots alone.
#
# ## 同时改变尺寸和布局
#en ## Change shape and layout together
#
# 如果只想放大上半部分，用[坐标轴范围](grid.md)就够了。如果还要让统计量只使用这四个样本，可以暂时切换到子矩阵。先保存当前布局，按显示顺序取前四行的原始行号。每个绑定都要提交新尺寸的数据，包括隐藏的复核层。`dots` 和 `stars` 只选一个。
#en Use [axis limits](grid.md) to zoom into the upper half. To also restrict statistics to those four samples, switch temporarily to a subset. Save the current layout and look up the original indices of the first four displayed rows. Supply the new shape for every binding, including the hidden review layer. Choose just one of `dots` and `stars`.

full = matrixlayout(dots)
keep = rowblocks(dots)[1].originalindices
@assert keep == full.y.perm[1:4]
subset = MatrixData((value=A[keep, :], target=T2[keep, :]);
    rowdata=(name=rows.name[keep], weight=weights[keep]),
    rownames=:name, rowweights=:weight, colnames=D.colnames)
small = MatrixLayout(subset; colperm=full.x.perm, colgroups=s .< 0, colgap=0.25)
updatedata!(dots => subset, review => R[keep, :]; layout=small)
@assert matrixlayout(stars) === matrixlayout(review) === small
@assert length(small.y.centers) == 4

# 恢复全部 8 个样本和刚才保存的布局，再显示复核层。S1a 的 F6 恰好等于 `0.85`，严格大于的规则让它不再显示星号。
#en Restore all 8 samples and the saved layout, then show the review layer. In S1a, F6 equals `0.85` exactly, so the strict threshold removes its star.

D2 = MatrixData((value=A, target=T2);
    rowdata=(name=rows.name, weight=weights), rownames=:name,
    rowweights=:weight, colnames=D.colnames)
updatedata!(dots => D2, review => R; layout=full)
Makie.update!(review; visible=true)
@assert matrixlayout(stars) === matrixlayout(review) === full
fig
save("resized.png", fig); # hide

# ![恢复八行十列后，S1a 的 F10 仍有白星，F6 只显示蓝色气泡](resized.png)
#en ![Back at eight rows and ten columns, F10 in S1a retains a star while F6 shows only a blue bubble.](../../../../generated/guide/axes/resized.png)
#
# 同一次提交中的图层必须来自同一组矩阵，不能重复指定同一绑定。已有显式排序若不再匹配新尺寸，需要一起给出新布局。替换前的结构校验失败会保留原状态。调用前已做的原地修改无法撤销，提交后自定义函数抛错也不保证回滚。
#en All layers in a joint update must belong to the same matrix group. Each binding can appear only once. Replace any explicit ordering that no longer fits. Failed structural validation leaves the previous state intact. Prior in-place edits cannot be undone, and exceptions from user functions after submission do not guarantee rollback.
#
# ## 删除一层或整组矩阵
#en ## Remove one layer or the whole matrix
#
# 最后两步会移除图形，需要保留上图时先保存。删除最早创建的 `dots` 后，`stars` 仍持有偏差和阈值，网格和布局仍可使用。
#en Save the figure before these final removal steps if you want to keep it. After deleting the original `dots` layer, `stars` retains the deviations and thresholds and can still use the grid and layout.

delete!(ax, dots)
@assert cellat(stars, cellcenter(stars, 3, 3)).value == 0.95
deletematrix!(stars)
@assert !(stars in ax.scene.plots) && !(review in ax.scene.plots) # hide

# `deletematrix!` 删除这组矩阵的所有剩余图层，留下 `ax` 和无关的 Makie 图。原生装饰仍由调用者管理。删除后请勿再用旧图层查询、追加或更新。
#en `deletematrix!` removes all remaining layers in the group and leaves `ax` and unrelated Makie plots in place. You still manage native decorations. A deleted layer is no longer valid for queries, additions or updates.
#
# API 速查　[`updatedata!`](@ref) · [`notifydata!`](@ref) · [`updatemeta!`](@ref) · [`notifymeta!`](@ref) · [`matrixvisible!`](@ref) · [`deletematrix!`](@ref)
#en API reference　[`updatedata!`](@ref) · [`notifydata!`](@ref) · [`updatemeta!`](@ref) · [`notifymeta!`](@ref) · [`matrixvisible!`](@ref) · [`deletematrix!`](@ref)
