# # 块间距与间隙区域
#en # Block spacing and gap regions
#
# S8 和 S3 之间为什么空了一整行，S2 和 S4 却紧挨着？先看左侧的分组，再看右侧标出的间距。下面从最简单的固定间距开始，一步步画出这张图。
#en Why is there a full row of space between S8 and S3, while S2 and S4 touch? Compare the groups on the left with the gap sizes on the right. Start with a fixed gap and work up to this plot.
#
# ![四列分类与样本对齐。两处跨地区留 1，最后一道边界的距离为 0](gap-levels.png)
#en ![Four aligned categories. Both region changes add one unit. The last boundary adds zero.](../../../../generated/guide/axes/gap-levels.png)
#
# ## 准备七个行块
#en ## Prepare seven row blocks
#
# 沿用[行列布局](layout.md)的 8 个样本和 10 个指标。这里直接给出按均值排好的行号和列号，原矩阵保持原序。
#en Use the eight samples and ten features from [Row and column layout](layout.md). The row and column orders below are already sorted by mean. Keep the input matrix in its original order.

using CairoMakie, MatrixMakie, Random

A = rand(Xoshiro(1178), 8, 10)
A = map(x -> round(2 * x - 1; digits=2), A)  # Scale each value to [-1, 1]

rows = [5, 6, 1, 8, 3, 7, 2, 4]
cols = [5, 7, 10, 1, 3, 6, 4, 2, 9, 8]
nothing # hide

# 把每个样本的资料按 S1 到 S8 的顺序写进 `rowdata`。先看 `group`，其余三个分类字段到第四张子图再用。
#en Supply row metadata in S1 to S8 order. Start with `group`. The other three categories come into play in the fourth panel.

schools = (
    name   = split("S1 S2 S3 S4 S5 S6 S7 S8"),
    group  = [:B, :A, :D, :F, :A, :A, :E, :C],
    region = [:east, :east, :west, :east, :east, :east, :west, :east],
    campus = [1, 1, 2, 1, 1, 1, 1, 2],
    team   = [:v, :u, :v, :u, :u, :u, :u, :v]
)
features = split("F1 F2 F3 F4 F5 F6 F7 F8 F9 F10")
samples = MatrixData(A; rowdata=schools, rownames=:name, colnames=features)

schools.name[rows]   # S5  S6  S1  S8  S3  S7  S2  S4
schools.group[rows]  #  A   A   B   C   D   E   A   F
nothing # hide

# 让 `rowgroups=:group` 把相邻的同组样本合成一块。开头的 S5、S6 同属 A，合成第一块。S2 也属于 A，但它排在 E 和 F 之间，单独成块。这样就有 **7 个行块、6 道内部边界**。
#en Set `rowgroups=:group` to join adjacent samples in the same group. S5 and S6 form the first A block. S2 is also in A, but falls between E and F and forms its own block. This gives **seven row blocks and six internal boundaries**.
#
# ## 用四种方法设置行间距
#en ## Four ways to set row gaps
#
# 在一张图里依次画四张子图。每行高 1，`rowgap=0.25` 就是留出四分之一行。四张图的坐标范围相同，比较时只看块与块之间的白带。运行每段末尾的 `fig` 就能看到当前结果。
#en Add four panels to one figure. Each row is one unit tall, so `rowgap=0.25` leaves a quarter of a row. All panels share the same limits. Compare the white strips between blocks. Evaluate `fig` after each step to see the result so far.

heat = (color=:value => Scale(domain=(-1, 1)),)  # Same color scale in all panels
fig = Figure(size=(790, 810), fontsize=15)
nothing # hide

# ### A　每道间隙一样宽
#en ### A　Use one width everywhere
#
# 给 `rowgap` 一个数，六道间隙就都用这个宽度。注意 S5 和 S6 在同一个块里，两行之间没有间隙。
#en Pass one number to `rowgap` to set all six widths. S5 and S6 belong to the same block, so there is no gap between them.

fixed = MatrixLayout(samples; rowperm=rows, colperm=cols,
    rowgroups=:group, rowgap=0.25)  # Same gap at every boundary

ax1 = Axis(fig[1, 1]; title="A   Fixed", aspect=DataAspect())
matrixplot!(ax1, samples; layout=fixed, matrixticks=true,
    colormap=:RdBu, encode=heat, gridvisible=true, gridcolor=:white)
limits!(ax1, 0, 10, 0, 11.25)
fig
nothing # hide

# ### B　逐个指定六道间隙
#en ### B　Set each of the six widths
#
# 把数换成向量，从上到下每道边界对应一个值。第一个值是 0，所以 S6 和 S1 仍分属两块，只是中间不留白。
#en Replace the number with a vector. Each entry describes one boundary from top to bottom. The first value is zero, so S6 and S1 touch while still belonging to separate blocks.

steps = [0, 0.25, 0.5, 0.75, 0.5, 0.25]  # Top to bottom
manual = MatrixLayout(samples; rowperm=rows, colperm=cols,
    rowgroups=:group, rowgap=steps)

ax2 = Axis(fig[1, 2]; title="B   Vector", aspect=DataAspect())
matrixplot!(ax2, samples; layout=manual, matrixticks=true,
    colormap=:RdBu, encode=heat, gridvisible=true, gridcolor=:white)
limits!(ax2, 0, 10, 0, 11.25)
fig
nothing # hide

# ### C　只加宽 C 组与 D 组之间的间隙
#en ### C　Widen only the gap from group C to group D
#
# 如果想按组名决定间距，就写一个函数。`edge.before` 是上面的块，`edge.after` 是下面的块。只有上面是 C、下面是 D 时才留出一整行。
#en Write a function to choose a width by group name. `edge.before` is the block above the gap and `edge.after` is the block below. Leave a full row only when C is above D.

function group_gap(edge)
    if edge.before.group == :C && edge.after.group == :D
        return 1.0    # C to D
    else
        return 0.25   # All other pairs
    end
end
nothing # hide

# 把函数名交给 `rowgap`。构造布局时，MatrixMakie 会逐一把六道边界传给它。第三道边界正好在 S8 和 S3 之间。
#en Pass the function itself to `rowgap`. MatrixMakie calls it on each of the six boundaries when building the layout. The third boundary lies between S8 and S3.

conditional = MatrixLayout(samples; rowperm=rows, colperm=cols,
    rowgroups=:group, rowgap=group_gap)  # Pass the function itself

ax3 = Axis(fig[2, 1]; title="C   C → D", aspect=DataAspect())
matrixplot!(ax3, samples; layout=conditional, matrixticks=true,
    colormap=:RdBu, encode=heat, gridvisible=true, gridcolor=:white)
limits!(ax3, 0, 10, 0, 11.25)
fig
nothing # hide

# 还可以读 `edge.index`（这里是 3）、`edge.axis`（这里是 `:row`）和 `edge.data` 中的行资料。例如 `edge.data.name[first(edge.after.originalindices)]` 取下一块首行的名字，这里是 S3。函数在布局校验时也会调用，相同输入应返回相同的有限非负数。
#en The function can also read `edge.index` (3 here), `edge.axis` (`:row` here) and the row metadata in `edge.data`. For instance, `edge.data.name[first(edge.after.originalindices)]` gives the first name in the next block, S3 here. Layout validation also calls the function. Return the same finite, nonnegative number for the same inputs.
#
# ### D　按地区、校区和班级设置间距
#en ### D　Set gaps by region, campus and team
#
# `LevelGaps` 从左到右比较前一块的最后一行和后一块的第一行。地区不同就留 1，地区相同才接着看校区，最后看班级。三个字段都相同，默认留 0。
#en `LevelGaps` compares the last row of one block with the first row of the next. It checks the fields from left to right. A change of region gives 1. If the regions match, it checks campus and then team. The default is zero when all three match.

spacing = LevelGaps(:region => 1, :campus => 0.5, :team => 0.25)
grouped = MatrixLayout(samples; rowperm=rows, colperm=cols,
    rowgroups=:group, rowgap=spacing)  # First field that changes

ax4 = Axis(fig[2, 2]; title="D   First change", aspect=DataAspect())
matrixplot!(ax4, samples; layout=grouped, matrixticks=true,
    colormap=:RdBu, encode=heat, gridvisible=true, gridcolor=:white)
limits!(ax4, 0, 10, 0, 11.25)
fig
save("gap-rules.png", fig); # hide

# ![固定间距均为四分之一，向量逐条变化，函数只加宽第三处，多级规则留下两个整行空白](gap-rules.png)
#en ![Uniform quarter units, a vector of distances, one wider third gap and two full rows under the hierarchy.](../../../../generated/guide/axes/gap-rules.png)
#
# 比较下排两图。C 只在 S8 和 S3 之间留一整行。D 在 S7 和 S2 之间也留了一整行，因为这里从 west 回到了 east。列块间距用 `colgap`，可以和 `rowgap` 使用不同的规则。
#en Compare the bottom panels. C leaves a full row only between S8 and S3. D adds another between S7 and S2 because the region switches from west back to east. Use `colgap` for column blocks. The two axes can use different rules.
#
# ## 用 rowgaps 查每一道间隙
#en ## Inspect individual gaps with rowgaps
#
# 从右下图的布局取出所有行间隙。第三道间隙在 C 组和 D 组之间。`level` 说明哪个字段决定了间距，`width` 给出实际宽度。
#en Get the row gaps from the lower right layout. Gap 3 lies between groups C and D. `level` identifies the field that set the gap and `width` gives its size.

gaps = rowgaps(grouped)
length(gaps)          # 6
gaps[3].before.group  # :C
gaps[3].after.group   # :D
gaps[3].level         # :region
gaps[3].width         # 1.0
nothing # hide

# 对照每一块的分类，可以逐条读出页首图右侧的间距。
#en Compare the categories in successive blocks to read the gap labels in the opening figure.
#
# | 块 | 样本 | 组 | 地区 / 校区 / 班级 | 到下一块 |
# |---|---|---|---|---|
# | 1 | S5, S6 | A | east / 1 / u | team 0.25 |
# | 2 | S1 | B | east / 1 / v | campus 0.5 |
# | 3 | S8 | C | east / 2 / v | region 1 |
# | 4 | S3 | D | west / 2 / v | campus 0.5 |
# | 5 | S7 | E | west / 1 / u | region 1 |
# | 6 | S2 | A | east / 1 / u | 相同 0 |
# | 7 | S4 | F | east / 1 / u | — |
#en | Block | Sample | Group | Region / campus / team | To next block |
#en |---|---|---|---|---|
#en | 1 | S5, S6 | A | east / 1 / u | team 0.25 |
#en | 2 | S1 | B | east / 1 / v | campus 0.5 |
#en | 3 | S8 | C | east / 2 / v | region 1 |
#en | 4 | S3 | D | west / 2 / v | campus 0.5 |
#en | 5 | S7 | E | west / 1 / u | region 1 |
#en | 6 | S2 | A | east / 1 / u | match 0 |
#en | 7 | S4 | F | east / 1 / u | — |
#
# 第四处同时换校区和班级，校区排在前面，所以取 0.5。第六处没有留白，依然能按编号查到。
#en Both campus and team change at boundary 4. Campus comes first, so the width is 0.5. Boundary 6 has no visible gap and still has an index.

gaps[4].level   # :campus
gaps[4].width   # 0.5
gaps[6].level   # nothing
gaps[6].width   # 0.0
nothing # hide

# `fallback` 只在三个字段都相同时使用。把它设为 0.1，再把 `:team` 的间距设为 0。最后一道间隙变成 0.1，第一道仍由班级决定，宽度为 0。
#en `fallback` applies only when all three fields match. With the rule below the last gap becomes 0.1. The first gap is still set by team, even though its width is zero.

custom = LevelGaps(:region => 1, :campus => 0.5, :team => 0; fallback=0.1)
adjusted = MatrixLayout(samples; rowperm=rows, colperm=cols,
    rowgroups=:group, rowgap=custom)
rowgaps(adjusted)[1].level  # :team
rowgaps(adjusted)[1].width  # 0.0
rowgaps(adjusted)[6].width  # ≈ 0.1
nothing # hide

# `rowgroups` 决定哪里分块，`LevelGaps` 只给已有的边界设置间距。若两个相邻同名组需要分开，先给它们不同的组名。
#en `rowgroups` defines the blocks. `LevelGaps` only adjusts existing boundaries. Give adjacent groups distinct labels if you need to keep them separate.
#
# ## 间隙、格子与交叉点
#en ## Gaps, cells and crossings
#
# ### 找到一条横带和一条竖带
#en ### Locate a horizontal and a vertical strip
#
# 换一张 3 行 4 列的小表，方便按坐标读图。显示顺序下，行组是 A、B、A，列组是 X、X、Y、Y。三个行块之间留两道横向间隙，两个列块之间留一道纵向间隙。
#en Switch to a 3 by 4 table to read coordinates more easily. In display order the rows are grouped A, B, A and the columns X, X, Y, Y. Three row blocks give two horizontal gaps. Two column blocks give one vertical gap.

M = reshape(1:12, 3, 4)
D = MatrixData(M; rowweights=[1, 2, 1], colweights=[1.5, 1, 0.5, 2])
small = MatrixLayout(D;
    rowperm=[3, 1, 2], colperm=[2, 4, 1, 3],
    rowgroups=[:B, :A, :A], colgroups=[:Y, :X, :Y, :X],
    rowgap=[0.25, 0.75], colgap=0.5)
nothing # hide

# `rowgaps` 从上往下数，`colgaps` 从左往右数。横带的 `lo`、`hi`、`center` 都是 y 坐标，竖带的则是 x 坐标。`rect` 给出覆盖矩阵宽度或高度的矩形。
#en `rowgaps` counts from the top and `colgaps` from the left. For a horizontal strip, `lo`, `hi` and `center` are y coordinates. For a vertical strip they are x coordinates. Each `rect` spans the matrix along its long side.

horizontal = rowgaps(small)[1]
horizontal.lo      # 3.75
horizontal.hi      # 4.0
horizontal.center  # 3.875

vertical = colgaps(small)[1]
vertical.lo        # 3.0
vertical.hi        # 3.5
vertical.center    # 3.25
nothing # hide

# 先画数字，再把这两条间隙填成浅蓝色和橙色。`xautolimits=false` 和 `yautolimits=false` 让填色时的坐标范围保持不变。
#en Draw the numbers, then shade the two gaps in blue and orange. Set `xautolimits=false` and `yautolimits=false` to keep the axis limits unchanged.

lookup, ax, table = matrixplot(D; layout=small, glyph=NumberGlyph(),
    encode=(text=c -> string(c.value), align=(:left, :bottom), fontsize=15),
    matrixticks=false, gridvisible=true,
    axis=(aspect=DataAspect(),), figure=(size=(690, 510),))
limits!(ax, -1.6, 6, -0.3, 5.4)
ax.xticks = [-1, 0.5, 3.25, 5.5]
ax.yticks = [0, 2, 2.75, 3.875, 4.5, 5]

poly!(ax, horizontal.rect; color=:lightblue,
    xautolimits=false, yautolimits=false)
poly!(ax, vertical.rect; color=(:orange, 0.45),
    xautolimits=false, yautolimits=false)
lookup
nothing # hide

# 把交叉处框起来，标出五个要查询的点。D 的 x 取自竖带中心，y 取自横带中心。
#en Outline the crossing and mark five points to check. Point D takes its x from the vertical strip and its y from the horizontal strip.

crossing = Rect2d(vertical.lo, horizontal.lo, vertical.width, horizontal.width)
poly!(ax, crossing; color=:transparent, strokecolor=:black, strokewidth=2,
    xautolimits=false, yautolimits=false)

points = [
    Point2d(0.5, 4.5),                            # A  Cell
    Point2d(0.5, horizontal.center),              # B  Row gap
    Point2d(vertical.center, 4.5),                # C  Column gap
    Point2d(vertical.center, horizontal.center),  # D  Crossing
    Point2d(-1, horizontal.center)                # E  Outside
]
scatter!(ax, points; markersize=9, color=:purple,
    xautolimits=false, yautolimits=false)
text!(ax, points; text=["A", "B", "C", "D", "E"], offset=(-6, 0),
    align=(:right, :center), color=:purple, font=:bold,
    xautolimits=false, yautolimits=false)
lookup
save("gap-lookup.png", lookup); # hide

# ![A 在格内，B 在蓝色横带，C 在橙色竖带，D 在交叉处，E 在矩阵外](gap-lookup.png)
#en ![A is inside a cell, B on the blue horizontal strip, C on the orange vertical strip, D at their crossing and E outside.](../../../../generated/guide/axes/gap-lookup.png)
#
# ### 用 gapat 判断一个点落在哪里
#en ### Check a point with gapat
#
# 先看 A 和 B。`cellat` 找到 A 所在的格子。B 位于空白带上，`cellat` 返回 `nothing`，再用 `gapat` 就能查到行间隙编号。
#en Start with A and B. `cellat` finds the cell at A. At B it returns `nothing`. Use `gapat` to find which row gap contains B.

cellat(table, 0.5, 4.5).value  # A: 6
cellat(table, 0.5, 3.875)      # B: nothing

hit = gapat(table, 0.5, 3.875)
hit.row.index  # 1
hit.col        # nothing
nothing # hide

# 再查交叉点 D。同一次查询就能取到行、列两个编号。
#en Now check point D. A single call gives both gap indices.

hit = gapat(table, 3.25, 3.875)
hit.row.index  # 1
hit.col.index  # 1
nothing # hide

# `cellat` 接收图层，`gapat` 也接受布局。两者都没命中时，点在矩阵外。表中的横线表示 `nothing`。
#en Pass a layer to `cellat`. `gapat` also accepts a layout. If neither finds a match, the point is outside the matrix. A dash in the table means `nothing`.
#
# | 点 | 数据坐标 | `cellat` | `gapat` |
# |---|---|---|---|
# | A | (0.5, 4.5) | `M[3,2] = 6` | — |
# | B | (0.5, 3.875) | — | 行 1 |
# | C | (3.25, 4.5) | — | 列 1 |
# | D | (3.25, 3.875) | — | 行 1、列 1 |
# | E | (−1, 3.875) | — | — |
#en | Point | Data coordinates | `cellat` | `gapat` |
#en |---|---|---|---|
#en | A | (0.5, 4.5) | `M[3,2] = 6` | — |
#en | B | (0.5, 3.875) | — | Row 1 |
#en | C | (3.25, 4.5) | — | Column 1 |
#en | D | (3.25, 3.875) | — | Row 1 and column 1 |
#en | E | (−1, 3.875) | — | — |
#
# 窄边取 `lo ≤ t < hi`。例如第一条横带包含 y = 3.75，到 y = 4 就进入上方格子。长边包含两端。宽度为 0 的间隙仍有编号，但没有可命中的面积。只有一块的轴没有内部间隙。
#en Across a strip, `lo ≤ t < hi`. The first horizontal gap includes y = 3.75, while y = 4 reaches the cell above. Both ends of the long side are included. A gap of width zero retains its index but cannot be hit. An axis with a single block has no internal gaps.
#
# ## 填满视口或只填矩阵
#en ## Shade the viewport or just the matrix
#
# 沿用上面的小表，给左右两张子图留出相同的外边距。辅助图形都关闭 x、y 两轴的自动定界，避免色带或分隔线改变矩阵的显示范围。
#en Keep the small table and give both panels the same margins. Disable automatic limits on both axes for the decorations so shading and separators cannot change the displayed range.

extent = Figure(size=(870, 390))
numbers = (text=c -> string(c.value), fontsize=18)
nothing # hide

# ### 左图　让色带延伸到坐标轴边缘
#en ### Left panel　Extend the strips to the edges of the axes
#
# 用 `gapvars` 取得全部横带和竖带的位置。`hspan!` 和 `vspan!` 在上下限之间填色，`hlines!` 和 `vlines!` 沿中心画虚线。
#en Get all strip positions with `gapvars`. Shade between the bounds with `hspan!` and `vspan!`, then draw dashed lines through the centers with `hlines!` and `vlines!`.

left = Axis(extent[1, 1]; title="Viewport", aspect=DataAspect())
p1 = matrixplot!(left, D; layout=small, gridvisible=true,
    glyph=NumberGlyph(), encode=numbers)
limits!(left, -1, 6.5, -1, 6)

r1 = gapvars(p1, :row)
c1 = gapvars(p1, :col)
hspan!(left, r1.lo, r1.hi; color=:lightblue,
    xautolimits=false, yautolimits=false)
vspan!(left, c1.lo, c1.hi; color=(:orange, 0.45),
    xautolimits=false, yautolimits=false)
hlines!(left, r1.centers; linestyle=:dash,
    xautolimits=false, yautolimits=false)
vlines!(left, c1.centers; linestyle=:dash,
    xautolimits=false, yautolimits=false)
extent
nothing # hide

# ### 右图　让色带停在矩阵边缘
#en ### Right panel　Stop at the matrix edges
#
# 这次只画 `rects` 里的矩形。先用 `filter` 跳过宽或高为零的矩形。没有间隙时，结果是空数组。
#en This time draw the rectangles in `rects`. Use `filter` to skip rectangles with zero width or height. With no gaps, the result is an empty vector.

function has_area(rect)
    return rect.widths[1] > 0 && rect.widths[2] > 0
end

function visible_rects(rects)
    return filter(has_area, rects)
end
nothing # hide

# `map` 把过滤函数接到 `rects` 上。以后布局变化，传给 `poly!` 的矩形也会更新。
#en `map` connects the filter to `rects`. When the layout changes, the rectangles passed to `poly!` update too.

right = Axis(extent[1, 2]; title="Matrix", aspect=DataAspect())
p2 = matrixplot!(right, D; layout=small, gridvisible=true,
    glyph=NumberGlyph(), encode=numbers)
limits!(right, -1, 6.5, -1, 6)

r2 = gapvars(p2, :row)
c2 = gapvars(p2, :col)
row_rects = map(visible_rects, r2.rects)
col_rects = map(visible_rects, c2.rects)
poly!(right, row_rects; color=:lightblue,
    xautolimits=false, yautolimits=false)
poly!(right, col_rects; color=(:orange, 0.45),
    xautolimits=false, yautolimits=false)
extent
save("gap-extent.png", extent); # hide

# ![左侧横竖色带和虚线越过矩阵，右侧色带停在矩阵边缘](gap-extent.png)
#en ![Spans and dashed lines extend past the matrix on the left. The right strips stop at its edges.](../../../../generated/guide/axes/gap-extent.png)
#
# 这些色带和分隔线是独立的 Makie 图形。隐藏或删除矩阵时，需单独处理它们。最后一层删除后，节点保留末值。即使设置了 `inspectable=false`，点中装饰时 `pickcell` 仍可能返回 `nothing`。
#en These strips and lines are separate Makie plots. Manage them separately when hiding or deleting the matrix. Nodes keep their last values after the final layer is removed. Even with `inspectable=false`, picking a decoration can return `nothing` from `pickcell`.
#
# ## 让分隔线和文字跟随数据
#en ## Keep separators and labels in sync
#
# ### 取出间隙中心
#en ### Read the gap centers
#
# 回到七个行块。这次把校区和班级的间距都设为 0.5。这样即使线的位置不动，也能通过颜色和文字看出是哪一个字段决定了间距。
#en Return to the seven row blocks. Give campus and team the same width of 0.5. Color and text will tell us which field sets the gap even when its position stays fixed.

equal = LevelGaps(:region => 1, :campus => 0.5, :team => 0.5)
layout = MatrixLayout(samples; rowperm=rows, colperm=cols,
    rowgroups=:group, rowgap=equal)

chart = Figure(size=(680, 520))
main = Axis(chart[1, 1])
layer = matrixplot!(main, samples; layout=layout, matrixticks=true,
    colormap=:RdBu, encode=heat, gridvisible=true, gridcolor=:white)
nothing # hide

# `rowgaps(layer)` 保留查询时的结果。`gapvars(layer, :row)` 返回随布局更新的节点。加上 `[]` 就能读出节点当前的值。
#en `rowgaps(layer)` captures the gaps at the time of the query. `gapvars(layer, :row)` returns nodes that follow layout updates. Use `[]` to read a node’s current value.

snapshot = rowgaps(layer)
live = gapvars(layer, :row)
live.widths[]    # [0.5, 0.5, 1.0, 0.5, 1.0, 0.0]
live.levels[][1] # :team
nothing # hide

# ### 用颜色区分间距的来源
#en ### Show which field sets each gap
#
# 给每个字段选一种颜色。`line_colors` 里面的 `map` 逐个查颜色，外面的 `map` 在字段名更新时重新调用 `line_colors`。把 `live.centers` 直接交给 `hlines!`，线就会跟随间隙移动。
#en Choose a color for each field. Inside `line_colors`, `map` looks up each color. The outer `map` calls `line_colors` again when the fields change. Pass `live.centers` directly to `hlines!` so the lines move with the gaps.

palette = Dict(:region => "#88421D", :campus => "#22625E",
               :team => "#6640AD", nothing => "#525862")

function line_colors(fields)
    return map(field -> palette[field], fields)
end

colors = map(line_colors, live.levels)
hlines!(main, live.centers; color=colors, linewidth=2,
    xautolimits=false, yautolimits=false)
chart
nothing # hide

# ### 在右侧写出字段名
#en ### Label each line on the right
#
# 用 `marginalaxis` 添加与主图对齐的右轴。`nothing` 表示三个字段都相同，图里写作 `same`。把文字的 y 坐标也接到 `live.centers` 上。
#en Use `marginalaxis` to align a right axis with the main plot. Label `nothing` as `same` when all three fields agree. Use `live.centers` for the label positions too.

side = marginalaxis(chart[1, 2], layer, :row)
colsize!(chart.layout, 2, 85)
xlims!(side, 0, 1)
hidedecorations!(side)
hidespines!(side)

function line_labels(fields)
    names = replace(fields, nothing => :same)
    return map(string, names)
end

function label_positions(centers)
    return map(y -> Point2d(0, y), centers)
end

labels = map(line_labels, live.levels)
positions = map(label_positions, live.centers)
text!(side, positions; text=labels, color=colors, align=(:left, :center),
    xautolimits=false, yautolimits=false)
chart
save("gap-team.png", chart); # hide

# ![矩阵右侧逐条标明间隔来源，第一条紫色分隔线标为 team](gap-team.png)
#en ![Labels identify each gap. The top purple line marks a change of team.](../../../../generated/guide/axes/gap-team.png)
#
# ### 改 S6 的校区，观察第一条线
#en ### Change S6’s campus and watch the first line
#
# 复制原始校区向量，只改第 6 项。S6 和 S1 现在分属不同校区。第一条线从紫色变为绿色，文字从 team 变为 campus。两种间距都是 0.5，位置保持不变。
#en Copy the input campus vector and change only entry 6. S6 and S1 are now on different campuses. The first line turns from purple to green and its label changes from team to campus. Both widths are 0.5, so the line stays in place.

campus = copy(schools.campus)
campus[6] = 2
updatemeta!(layer; rowdata=(campus=campus,))

snapshot[1].level  # :team
live.levels[][1]   # :campus
chart
save("gap-campus.png", chart); # hide

# ![第一条线变为绿色，文字改成 campus，其余五处和矩阵位置不变](gap-campus.png)
#en ![The first line turns green and reads campus. All other separators and cells stay in place.](../../../../generated/guide/axes/gap-campus.png)
#
# ### 改 S8 的地区，观察第二和第三道间隙
#en ### Change S8’s region and watch gaps 2 and 3
#
# S8 改到 west 后，与上面的 S1 相隔一整行，与下面的 S3 紧挨着。仍有六道边界，其中四道有宽度。
#en Move S8 to the west. A full row now separates it from S1 above, and it touches S3 below. Six boundaries remain, four with positive width.

region = copy(schools.region)
region[8] = :west
updatemeta!(layer; rowdata=(region=region,))

live.widths[]  # [0.5, 1.0, 0.0, 0.5, 1.0, 0.0]
chart
save("gap-region.png", chart); # hide

# ![S8 改为 west 后第二条带变宽，第三条归零，只剩四条正宽带](gap-region.png)
#en ![Moving S8 west widens gap two and closes gap three. Four positive widths remain.](../../../../generated/guide/axes/gap-region.png)
#
# `LevelGaps` 跟踪列出的字段和分组。像 `group_gap` 这样的函数会随同轴任一命名字段的更新而重新计算。如果只改了函数读取的外部变量，需要重建并提交布局。原地修改向量后，见[元数据通知](updates.md)。
#en `LevelGaps` tracks the listed fields and grouping. A function such as `group_gap` runs again when any named field on the same axis changes. If only an external variable used by the function changes, rebuild and submit the layout. After editing a vector in place, [notify the metadata change](updates.md).
#
# | 查询 | 每项对应 | 更新 |
# |---|---|---|
# | `axisvars` | 一行或一列 | 响应式 |
# | `rowgaps / colgaps` | 一道边界 | 查询时的快照 |
# | `gapvars(p, :row)` 或 `gapvars(p, :col)` | 一道边界 | 响应式 |
#en | Query | One entry per | Updates |
#en |---|---|---|
#en | `axisvars` | Row or column | Reactive |
#en | `rowgaps / colgaps` | Boundary | Snapshot |
#en | `gapvars(p, :row)` or `gapvars(p, :col)` | Boundary | Reactive |
#
# `gapvars` 的 `lo`、`hi`、`centers`、`widths`、`rects`、`before`、`after` 和 `levels` 都按边界编号排列，包含宽度为 0 的项。
#en The `gapvars` nodes `lo`, `hi`, `centers`, `widths`, `rects`, `before`, `after` and `levels` all follow boundary order, including zero widths.
#
# ## 复现页首的分类色带
#en ## Recreate the opening figure
#
# ### 在热图两侧各加一条轴
#en ### Add an axis on each side
#
# 用最初的 `samples` 和子图 D 的 `grouped` 重新建图。左边按行写分类，右边按边界写间距。
#en Reuse the original `samples` and the `grouped` layout from panel D. Label each row on the left and each gap on the right.

levels = Figure(size=(920, 560), fontsize=16)
core = Axis(levels[1, 2])
p = matrixplot!(core, samples; layout=grouped, matrixticks=true,
    colormap=:RdBu, encode=heat, gridvisible=true, gridcolor=:white)
tightlimits!(core)

categories = marginalaxis(levels[1, 1], p, :row)  # Left: one label per row
colsize!(levels.layout, 1, 285)
xlims!(categories, 0.5, 4.5)
hidedecorations!(categories)
hidespines!(categories)
categories.xticks = (1:4, ["group", "region", "campus", "team"])
categories.xticklabelsvisible = true
categories.xaxisposition = :top

notes = marginalaxis(levels[1, 3], p, :row)  # Right: one label per gap
colsize!(levels.layout, 3, 125)
xlims!(notes, 0, 1)
hidedecorations!(notes)
hidespines!(notes)
nothing # hide

# ### 左侧按行对齐
#en ### Align the left labels with rows
#
# `axisvars` 给出行的位置，`axismeta` 按显示顺序读出某一列分类。每列占左轴宽度的四分之一。用 `unique` 列出这一列有哪些类别，`indexin` 找出每一行对应的颜色编号。
#en `axisvars` supplies row positions. `axismeta` reads a field in display order. Each category column takes a quarter of the left axis. `unique` lists its distinct values and `indexin` finds each row’s color index.

y = axisvars(p, :row)
shades = ["#CAE7E4", "#F8DDB4", "#DFD8F5", "#BAD9F0", "#F2C8D0", "#D3E5C4"]

function category_column!(axis, field, column)
    items = axismeta(string, y, field)[]
    ids = indexin(items, unique(items))
    hspan!(axis, y.lo[], y.hi[];
        xmin=(column - 1) / 4, xmax=column / 4,
        color=shades[ids], strokecolor=:white, strokewidth=1,
        xautolimits=false, yautolimits=false)
    text!(axis, fill(column, length(items)), y.centers[];
        text=items, align=(:center, :center),
        xautolimits=false, yautolimits=false)
end

category_column!(categories, :group, 1)
category_column!(categories, :region, 2)
category_column!(categories, :campus, 3)
category_column!(categories, :team, 4)
levels
nothing # hide

# ### 右侧按边界对齐
#en ### Align the right labels with gaps
#
# 用 `rowgaps(p)` 取出六道间隙。文字放在每道间隙中心。回看页首图，最后一行 `same   0` 就标在 S2 和 S4 的交界处。
#en Get all six gaps with `rowgaps(p)` and place a label at each center. In the opening figure the last label, `same   0`, sits on the boundary between S2 and S4.

function gap_label(gap)
    if isnothing(gap.level)
        return "same   0"
    end
    return string(gap.level, "   ", gap.width)
end

strips = rowgaps(p)
centers = map(gap -> gap.center, strips)
captions = map(gap_label, strips)
text!(notes, zeros(length(strips)), centers; text=captions,
    align=(:left, :center), xautolimits=false, yautolimits=false)
levels
save("gap-levels.png", levels); # hide

# 对照[主图与边图](marginals.md)、[等宽与多级树图](../../cases/layout/trees.md)和[更新失败后的恢复](updates.md)。
#en Compare [linked margins](marginals.md), [uniform and hierarchical tree spacing](../../cases/layout/trees.md) and [recovery after a rejected update](updates.md).
#
# API 速查　[`MatrixLayout`](@ref) · [`LevelGaps`](@ref) · [`rowgaps`](@ref) · [`colgaps`](@ref) · [`gapat`](@ref) · [`gapvars`](@ref) · [`cellat`](@ref)
#en API reference　[`MatrixLayout`](@ref) · [`LevelGaps`](@ref) · [`rowgaps`](@ref) · [`colgaps`](@ref) · [`gapat`](@ref) · [`gapvars`](@ref) · [`cellat`](@ref)
