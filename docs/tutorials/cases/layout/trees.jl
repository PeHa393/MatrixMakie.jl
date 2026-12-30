# # 矩阵与外部聚类树对齐
#en # Aligning matrices with external dendrograms
#
# [上一张图](annotations.md)按指标用途分块。现在让聚类树决定行列顺序，保留两层分类色带和右侧计数。这样既能看出哪些指标聚在一起，也能看出它们原来分属哪些类别。
#en The [previous plot](annotations.md) grouped variables by their roles. Let a dendrogram set the row and column order while retaining both annotation strips and the counts on the right. Compare which variables cluster together with their original families.
#
# ## 读入叶序和合并表
#en ## Read the leaf order and merge table
#
# 这里用包内的汽车相关矩阵做层次聚类。取相异度 `1 - abs(r)`，用 SciPy 的 `linkage` 做平均联接（`method="average"`、`optimal_ordering=True`）。下面列出算好的结果，绘图时只需要 Julia。
#en The tree comes from the package’s vehicle correlation matrix. It uses dissimilarity `1 - abs(r)` and SciPy’s `linkage` with `method="average"` and `optimal_ordering=True`. The results are included below, so plotting only requires Julia.

using CairoMakie, MatrixMakie, Printf

include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
family = split("Road Engine Engine Engine Drive Road Road Engine Drive Drive Engine")
space = [s in ("mpg", "wt") ? 1.5 : 1.0 for s in labels]
kind = split("Measure Count Measure Measure Measure Measure Measure Binary Binary Count Count")
order = [10, 9, 5, 4, 2, 3, 6, 1, 8, 7, 11]
merges = [
    (2, 3), (6, 1), (12, 13), (10, 9), (4, 14),
    (8, 7), (15, 5), (17, 11), (16, 19), (18, 20),
]
cluster = [2, 2, 2, 2, 1, 2, 3, 3, 1, 1, 3]
@assert sort(order) == collect(eachindex(labels))
@assert labels[order[7:8]] == ["wt", "mpg"]
@assert 1 - abs(R[6, 1]) ≈ 0.13

# - `order` 从左往右列出叶子的原始编号。SciPy 的叶号和节点号都已加 1，叶子 1 到 11 对应原表各列。
# - `merges` 只取合并表前两列，每对编号连成一个新节点。第 `k` 次合并产生节点 `11 + k`。例如 `(6, 1)` 把 `wt` 和 `mpg` 合成节点 13，下一步 `(12, 13)` 再把两个分支连起来。
# - `cluster` 是在原树的相异度 0.40 处切出的簇号，按原表顺序保存。`family` 继续表示指标用途。
#en - `order` lists original leaf IDs from left to right. Both SciPy leaf and node IDs have been increased by one, so leaves 1 through 11 correspond to the original columns.
#en - `merges` takes the first two columns of the linkage table. Pair `k` creates node `11 + k`. For example, `(6, 1)` joins `wt` and `mpg` at node 13. The next pair `(12, 13)` joins two branches.
#en - `cluster` gives membership at a dissimilarity cut of 0.40 on the original tree, in original table order. Keep `family` to identify each variable’s role.
#
# 叶序决定位置，切树决定分组。递归展开根的两个子树，节点 18 含第一个细簇，节点 20 含其余两个。因此可以从这棵树的簇号写出父簇。换树后要重新核对这个关系。
#en Leaf order sets positions. Cutting the tree defines membership. Expand the two children of the root. Node 18 holds the first cluster and node 20 holds the other two. This relationship gives the parent labels for this particular tree. Check it again for a different tree.

function members(node)
    node <= length(labels) && return [node]
    a, b = merges[node - length(labels)]
    return [members(a); members(b)]
end
@assert last(merges) == (18, 20) && members(21) == order
@assert members(18) == [10, 9, 5]
@assert members(20) == [4, 2, 3, 6, 1, 8, 7, 11]
parent_group = ifelse.(cluster .== 1, 1, 2)
@assert parent_group == [2,2,2,2,1,2,2,2,1,1,2]
@assert all(parent_group[members(18)] .== 1) && all(parent_group[members(20)] .== 2)

# ## 让两轴共用叶序
#en ## Use the same leaf order on both axes
#
# ### 创建矩阵图
#en ### Create the matrix plot
#
# 这张相关矩阵的行列是同一组指标。把叶序 `order` 同时交给 `rowperm` 和 `colperm`，让 `wt` 和 `mpg` 在两轴上都排到第 7、8 位。原表和元数据保持原来的顺序。
#en Both axes contain the same variables. Pass the leaf order `order` to both `rowperm` and `colperm` to place `wt` and `mpg` in positions 7 and 8 on each axis. Keep the matrix and metadata in their original order.

meta = (name=labels, family=family, space=space, kind=kind, cluster=cluster, parent_group=parent_group)
@assert all(v -> length(v) == 11, meta)
D = MatrixData(R; rowdata=meta, coldata=meta, rownames=:name, colnames=:name,
    rowweights=:space, colweights=:space)
L = MatrixLayout(D; rowperm=order, colperm=order)
nothing # hide

# 把主图放在 `fig[2, 2]`，上方和左侧各留一格画色带。行名移到右侧，方便稍后把左侧的树叶贴近色带。
#en Place the matrix at `fig[2, 2]`, leaving room above and to the left for the strips. Move the row labels to the right so the tree on the left can sit next to its strip.

fig = Figure(size=(1010, 830), figure_padding=20)
ax = Axis(fig[2, 2]; yaxisposition=:right, xticksvisible=false, yticksvisible=false,
    xautolimitmargin=(0, 0), yautolimitmargin=(0, 0))
heat = matrixplot!(ax, D; layout=L, matrixticks=true, colormap=:RdBu,
    encode=(color=:value => Scale(domain=(-1, 1)),),
    gridvisible=true, gridcolor=:white, gridwidth=1)
hidespines!(ax)
nothing # hide

# ### 创建分类色带
#en ### Create the category strips
#
# 沿用[上一篇](annotations.md)的配色。先用 `marginalaxis` 把上方的色带与列对齐、左侧的色带与行对齐。用 `axisvars` 取出两轴的实际边界，这样 `wt` 和 `mpg` 的色带也会随格子加宽。
#en Reuse the [previous palette](annotations.md). Use `marginalaxis` to align the top strip with columns and the left strip with rows. Read the cell boundaries with `axisvars` so the strips widen over `wt` and `mpg`.

x, y = axisvars(heat, :col), axisvars(heat, :row)
col = marginalaxis(fig[1, 2], heat, :col)
row = marginalaxis(fig[2, 1], heat, :row)
hidedecorations!.((col, row))
hidespines!.((col, row))
rowsize!(fig.layout, 1, 28)
colsize!(fig.layout, 1, 28)
nothing # hide

# 每条色带分成两半，外侧标用途 `family`，内侧标类型 `kind`。`axismeta` 已按叶序取值，直接把颜色传给 `vspan!` 和 `hspan!` 即可。
#en Split each strip in half. Show `family` on the outside and `kind` on the inside. The colors from `axismeta` already follow the leaf order, so pass them straight to `vspan!` and `hspan!`.

palette = Dict("Drive"=>"#25877C", "Engine"=>"#DC993C", "Road"=>"#7761A6",
               "Measure"=>"#A3CBE0", "Count"=>"#365C7D", "Binary"=>"#C06180")
paint(s) = palette[s]
vspan!(col, x.lo, x.hi; ymin=0.5, color=axismeta(paint, x, :family), strokewidth=0)
vspan!(col, x.lo, x.hi; ymax=0.5, color=axismeta(paint, x, :kind), strokewidth=0)
hspan!(row, y.lo, y.hi; xmax=0.5, color=axismeta(paint, y, :family), strokewidth=0)
hspan!(row, y.lo, y.hi; xmin=0.5, color=axismeta(paint, y, :kind), strokewidth=0)
keys_in_order = split("Drive Engine Road Measure Count Binary")
Legend(fig[3, 1:2], [PolyElement(color=paint(s)) for s in keys_in_order], keys_in_order;
    orientation=:horizontal, framevisible=false, patchsize=(17, 14), colgap=12)
nothing # hide

# ### 在右侧添加强相关项数
#en ### Add strong correlation counts on the right
#
# `axisstat` 按行统计与其余指标的强相关项数，减 1 扣掉自身。用 `y.centers` 定位横柱，`y.widths` 控制柱子的厚度。最后把相关系数的颜色条放在柱状图右边。
#en Use `axisstat` to count strong correlations in each row, subtracting one for the variable itself. Position the horizontal bars at `y.centers` and set their thickness with `y.widths`. Place the correlation colorbar to the right of the bars.

right = marginalaxis(fig[2, 3], heat, :row; xlabel="|r| ≥ 0.70", xticks=0:2:8)
count_other(v) = count(r -> abs(r) >= 0.70, v) - 1
counts = axisstat(count_other, y, :value)
barplot!(right, y.centers, counts;
    direction=:x, width=y.widths, gap=0.12, color="#436883")
xlims!(right, 0, 8)
hideydecorations!(right)
hidespines!(right)
colsize!(fig.layout, 3, 115)
matrixlegend(fig[2, 4], heat; title="r")
fig
save("ordered.png", fig); # hide
@assert x.perm[] == y.perm[] == order # hide
@assert count_other(R[6, :]) == count_other(R[1, :]) == 4 # hide

# ![按叶序排列的热图，wt 和 mpg 的行列相邻，外侧色带均为紫色，右侧两根横柱都到达 4](ordered.png)
#en ![The heatmap in leaf order places wt and mpg side by side. Both have purple outer strips and bars reaching 4.](../../../../generated/cases/layout/ordered.png)
#
# `wt` 和 `mpg` 的横柱都停在 4。接下来把树加在色带外侧，检查这两个相邻的宽格是否各自对准一片叶子。
#en Both `wt` and `mpg` have a count of 4. Add the trees outside the strips and check that each of these wide cells lines up with its own leaf.
#
# ## 用 Makie 的 `dendrogram!` 对齐树叶
#en ## Align leaves with Makie’s `dendrogram!`
#
# [`dendrogram!`](https://docs.makie.org/stable/reference/plots/dendrogram) 接收叶子坐标和合并表。`merges` 里的编号按原表查找叶子，`axisvars` 返回的中心却按显示顺序排列。用 `invperm` 把中心放回原始编号对应的位置。例如 `wt` 是第 6 号叶子，显示在第 7 列，所以第 6 个坐标要取第 7 列的中心。
#en [`dendrogram!`](https://docs.makie.org/stable/reference/plots/dendrogram) takes leaf positions and merge pairs. The pairs refer to original leaf IDs, while `axisvars` returns centers in display order. Use `invperm` to put the centers back in leaf ID order. For example, `wt` is leaf 6 in display column 7, so position 6 must use the center of column 7.

leaves(centers, perm) = Point2d.(centers[invperm(perm)], 0)
col_leaves = map(leaves, x.centers, x.perm)
row_leaves = map(leaves, y.centers, y.perm)
@assert col_leaves[][6] == Point2d(x.centers[][7], 0)

# Makie 0.24.17 默认把树根移到原点。设 [`absolute=true`](https://docs.makie.org/dev/reference/plots/dendrogram#absolute) 保留叶子的输入坐标，再用 `rotation` 指定叶子相对树根的方向。上方的树叶朝下，左侧的树叶朝右，旋转后 `(行中心, 0)` 就落在 `(0, 行中心)`。`marginalaxis` 负责与主图共享相应方向的坐标范围。
#en In Makie 0.24.17, [`absolute=true`](https://docs.makie.org/dev/reference/plots/dendrogram#absolute) keeps the input positions without translating the root to the origin. `rotation` specifies where the leaves point relative to the root. They point down above the matrix and right on its left side. The latter rotation takes `(row center, 0)` to `(0, row center)`. Each `marginalaxis` shares the corresponding limits with the matrix.
#
# 只传合并编号时，父节点比两个子节点中较高的一个再高一层。这棵树从叶子到根最多经过 5 次合并，给根部多留 0.2 个单位。
#en With merge pairs alone, each parent sits one level above its higher child. The longest path in this tree spans five merges. Leave another 0.2 units of room at the root.

top = marginalaxis(fig[0, 2], heat, :col)
left = marginalaxis(fig[2, 0], heat, :row)
rowsize!(fig.layout, 0, 130)
colsize!(fig.layout, 0, 130)
rowgap!(fig.layout, 6)
colgap!(fig.layout, 6)
ylims!(top, 0, 5.2)
xlims!(left, -5.2, 0)
hidedecorations!.((top, left))
hidespines!.((top, left))
nothing # hide

# 用 `groups=cluster` 显示原树在 0.40 处的切分结果。同簇分支用同一种颜色，连接不同簇的分支用灰色。比如图上可以看出 `wt` 和 `mpg` 直接合并，但无法从分支高度读出它们的实际相异度 0.13。
#en Use `groups=cluster` to show the original cut at 0.40. Each cluster gets one branch color and gray joins different clusters. For example, `wt` and `mpg` join directly, but their dissimilarity of 0.13 cannot be read from branch height.

style = (groups=cluster, colormap=["#137C80", "#A34564", "#82602A"],
    colorrange=(1, 3), ungrouped_color=:gray55, linewidth=2)
col_tree = dendrogram!(top, col_leaves, merges; absolute=true, rotation=:down, style...)
row_tree = dendrogram!(left, row_leaves, merges; absolute=true, rotation=:right, style...)
fig
save("leaves.png", fig); # hide
col_nodes = Makie.dendrogram_node_positions(col_tree) # hide
row_nodes = Makie.dendrogram_node_positions(row_tree) # hide
@assert col_nodes[][order] ≈ Point2d.(x.centers[], 0) # hide
@assert row_nodes[][order] ≈ Point2d.(0, y.centers[]) # hide

# ![上方和左侧的树叶分别对准列和行中心，第七和第八个叶子对准较宽的 wt、mpg](leaves.png)
#en ![Trees above and to the left meet the column and row centers. Leaves seven and eight align with the enlarged wt and mpg cells.](../../../../generated/cases/layout/leaves.png)
#
# ## 按切树结果留出间隙
#en ## Open gaps at the tree cut
#
# 让 `rowgroups` 和 `colgroups` 引用同一份簇号，在三簇之间留出两道间隙。前面用 `map` 连接了中心与叶子坐标，布局更新后两棵树会跟着移动。沿用[第一篇](blocks.md)的筛选条件，这次只标出同簇的强相关指标对。
#en Use the same cluster IDs for `rowgroups` and `colgroups` and open two gaps. The earlier `map` calls keep leaf positions tied to cell centers, so both trees follow the layout change. Reuse the [first example’s](blocks.md) filter to label strong pairs within each cluster.

gapped = MatrixLayout(D; rowperm=order, colperm=order,
    rowgroups=:cluster, colgroups=:cluster, rowgap=0.4, colgap=0.4)
updatedata!(heat => D; layout=gapped)
same = Where(c -> c.rowgroup == c.colgroup)
strong = Where(c -> abs(c.value) >= 0.70)
numbers = matrixplot!(heat; glyph=NumberGlyph(), mask=Upper & same & strong,
    encode=(text=c -> @sprintf("%.2f", c.value), color=:white, fontsize=14))
c = cellat(heat, cellcenter(heat, 7, 8))
@assert (c.i, c.j, c.value) == (6, 1, -0.87)
fig
save("trees.png", fig); # hide
function check_frame(total, widths) # hide
    @assert x.blocks[] == y.blocks[] == [1:3, 4:8, 9:11] # hide
    @assert col_nodes[][order] ≈ Point2d.(x.centers[], 0) # hide
    @assert row_nodes[][order] ≈ Point2d.(0, y.centers[]) # hide
    @assert x.limits[][2] ≈ total && y.limits[][2] ≈ total # hide
    for gaps in (rowgaps(heat), colgaps(heat)) # hide
        @assert [g.width for g in gaps] ≈ widths # hide
    end # hide
    for (side, dim) in ((top,1), (col,1), (left,2), (row,2), (right,2)), f in (minimum, maximum) # hide
        @assert f(side.scene.viewport[])[dim] == f(ax.scene.viewport[])[dim] # hide
        @assert f(side.finallimits[])[dim] ≈ f(ax.finallimits[])[dim] # hide
    end # hide
    @assert counts[][7:8] == [4,4] # hide
    item = cellat(heat, cellcenter(heat, 8, 7)) # hide
    @assert (item.i, item.j, item.value) == (1, 6, -0.87) # hide
    expected = Dict((i,j) => R[order[i],order[j]] for i in 1:11 for j in i+1:11 # hide
        if cluster[order[i]] == cluster[order[j]] && abs(R[order[i],order[j]]) >= 0.70) # hide
    @assert length(expected) == 13 && expected[(7,8)] == -0.87 # hide
    encoded = numbers.encoded[] # hide
    @assert Dict(Tuple(k) => v.text for (k,v) in zip(encoded.cells, encoded.params)) == # hide
        Dict(k => @sprintf("%.2f", r) for (k,r) in expected) # hide
end # hide
check_frame(12.8, [0.4, 0.4]) # hide

# ![三簇的彩色分支对准三个矩阵块，中间一簇混合了发动机和燃耗性能指标，wt 与 mpg 的交点标出负 0.87](trees.png)
#en ![Colored branches align with three blocks. The middle cluster mixes engine and road variables, with −0.87 at wt and mpg.](../../../../generated/cases/layout/trees.png)
#
# 中间一簇有 `hp`、`cyl`、`disp`、`wt` 和 `mpg`。`mpg` 与另四项都是负相关，仍会聚在一起，因为这里的相异度只看强弱。符号可以从热图的红蓝配色读出。
#en The middle cluster contains `hp`, `cyl`, `disp`, `wt` and `mpg`. Correlations of `mpg` with all four others are negative. These variables cluster together because the chosen dissimilarity uses magnitude alone. Read the signs from the red and blue cells.
#
# ## 让父簇之间留出更宽的距离
#en ## Widen the gap between parent groups
#
# 第一条边界跨过根的两个分支，留 0.8。第二条仍在节点 20 内，只换细簇，留 0.2。两轴总长从 12.8 变成 13，三簇成员与 13 对标注保持不变。
#en The first boundary crosses the root branches and gets 0.8. The second stays within node 20 and changes only the finer cluster, so it gets 0.2. Both axes grow from 12.8 to 13 units. Membership and the 13 labeled pairs stay fixed.

spacing = LevelGaps(:parent_group => 0.8, :cluster => 0.2)
nested = MatrixLayout(D; rowperm=order, colperm=order,
    rowgroups=:cluster, colgroups=:cluster, rowgap=spacing, colgap=spacing)
updatedata!(heat => D; layout=nested)
for edges in (rowgaps(heat), colgaps(heat))
    @assert [g.level for g in edges] == [:parent_group, :cluster]
end
save("tree-levels.png", fig); # hide
check_frame(13, [0.8, 0.2]) # hide

# ![树叶和色带仍对准格心，第一道间隙是第二道的四倍](tree-levels.png)
#en ![Leaves and strips stay aligned with cell centers. The first gap is four times the second.](../../../../generated/cases/layout/tree-levels.png)
#
# ## 多级间距与对角框
#en ## Hierarchical gaps and diagonal outlines
#
# 用深框圈出三个簇。第 8 行第 7 列是原表 `mpg` 对 `wt`，上三角的 −0.87 在第 7 行第 8 列。框外仍可看跨簇颜色，右侧两项的全表计数都是 4。
#en Outline all three clusters. Display row 8 and column 7 give the input `mpg` versus `wt`. Its upper-triangle label −0.87 appears at row 7 and column 8. Colors outside the outlines show cross-cluster values. Both full-table counts on the right are four.

matrixgrid!(heat; blockvisible=true, blockmask=Diag, blockwidth=2.5, blockcolor="#172E46")
save("tree-blocks.png", fig); # hide
check_frame(13, [0.8, 0.2]) # hide

# ![三道对角框与两棵树、双层色带和右侧计数对齐，宽缝分开两个父簇](tree-blocks.png)
#en ![Three outlined clusters align with both trees, paired strips and counts. The wider gap separates parent groups.](../../../../generated/cases/layout/tree-blocks.png)
#
# 参看[分块查询与条件式边框](../../guide/axes/blocks.md)和[块间距与间隙区域](../../guide/axes/gaps.md)。
#en See [block queries and conditional outlines](../../guide/axes/blocks.md) and [block spacing and gap regions](../../guide/axes/gaps.md).
#
# 换自己的聚类结果时，让叶号与原表行列一一对应，用同一棵树导出的叶序和合并表。只调整格宽或间隙时可以复用树。若更换数据后需要重新聚类，须在外部重新计算树、叶序和簇号。矩形表的行树、列树通常要各准备一份。
#en For your own tree, match leaf IDs to the original table and take the order and merges from the same tree. Changing widths or gaps reuses the tree. If new data call for reclustering, recompute the tree, leaf order and memberships externally. A rectangular table generally needs separate row and column trees.
#
# API 速查　[`MatrixLayout`](@ref) · [`marginalaxis`](@ref) · [`axisvars`](@ref) · [`axismeta`](@ref) · [`axisstat`](@ref) · [`updatedata!`](@ref) · [`LevelGaps`](@ref) · [`matrixgrid!`](@ref)
#en API reference　[`MatrixLayout`](@ref) · [`marginalaxis`](@ref) · [`axisvars`](@ref) · [`axismeta`](@ref) · [`axisstat`](@ref) · [`updatedata!`](@ref) · [`LevelGaps`](@ref) · [`matrixgrid!`](@ref)
