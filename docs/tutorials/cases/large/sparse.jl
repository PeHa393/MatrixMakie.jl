# # 稀疏关联矩阵的非零筛选、局部浏览与性能
#en # Filtering nonzeros, exploring regions and measuring performance in sparse matrices
#
# 在[分组首页](../large.md)的两行小表里，燕鸻和黄尾鸲全年各有 9 份记录。现在从 14,305 份完整清单出发，在两百多万个格子中找到这两个 9，再比较七个地点的四季分布。
#en In the [opening example](../large.md), the Oriental Pratincole and Daurian Redstart each appeared on nine checklists. Start with 14,305 complete checklists, locate those two nines among more than two million cells and compare seasons at seven localities.
#
# 在[快速上手](../../start/first_heatmap.md)的仓库环境中按顺序执行。本页使用随仓库提供的汇总表，无需下载原始档案。页末说明数据来源和重建方法。
#en Run the blocks in order in the [getting started environment](../../start/first_heatmap.md). The repository includes the aggregated tables. See the end of this page for attribution and instructions to rebuild them.
#
# ## 从清单构造稀疏矩阵
#en ## Build sparse matrices from checklists
#
# 一份完整清单列出观鸟者在一次活动中报告的所有鸟种。同一种鸟无论看到多少只，在这份清单里只计一次。`examples/bird_observations.jl` 读取 `examples/data/birds/` 中的三张表。
#en A complete checklist reports all species detected on one outing. A species counts once per checklist regardless of the number of individuals. `examples/bird_observations.jl` reads three tables in `examples/data/birds/`.
#
# | 表 | 读出的数据 | 含义 |
# |:---|:---|:---|
# | `species.tsv` | `rows` | 每行一个学名，附所属目和原始中文名 |
# | `sites.tsv` | `cols` | 每列一个年份与地点的组合，`surveys` 是春夏秋冬的完整清单总数 |
# | `counts.tsv` | `I, J, counts` | 第 `k` 条记录位于 `(I[k], J[k])`，四个计数分别是当季报告过该鸟种的清单数 |
#en | Table | Variables | Meaning |
#en |:---|:---|:---|
#en | `species.tsv` | `rows` | One scientific name per row, with taxonomic order and source label |
#en | `sites.tsv` | `cols` | One year and locality per column. `surveys` gives the number of complete checklists in spring, summer, autumn and winter |
#en | `counts.tsv` | `I, J, counts` | Entry `k` belongs at `(I[k], J[k])`. Four counts give the number of checklists reporting that species in each season |

using CairoMakie, MatrixMakie, SparseArrays

include(pkgdir(MatrixMakie, "examples", "bird_observations.jl"))
I, J, counts, rows, cols = bird_observations()
m, n = length(rows.sci), length(cols.name)
annual = sparse(I, J, sum(values(counts)), m, n)
seasons = map(v -> sparse(I, J, v, m, n), counts)
@assert size(annual) == (486, 4624)
@assert nnz(annual) == length(I) == 108_995
@assert sum(sum, cols.surveys) == 14_305 && sum(annual) == 239_764 # hide

# `sparse` 直接用行号、列号和值建表。显式传入 `m, n`，即使末尾有整行或整列没有记录，尺寸也不变。全年矩阵的 2,247,264 个位置中只有 108,995 个有记录，约 **95.15%** 的位置为零。
#en `sparse` builds each matrix from row indices, column indices and values. Passing `m, n` preserves even trailing empty rows and columns. Only 108,995 of 2,247,264 cells have annual reports. About **95.15%** are zero.
#
# ## 只画有记录的位置
#en ## Plot only nonzero cells
#
# `nnz` 数的是存储项。四季矩阵沿用全年坐标，因此夏季没有记录的格子也可能显式存了一个零。先数一下，再用 `dropzeros!` 释放这些位置。清理前后，`Nonzero(:summer)` 都只会选中 20,447 个格子。
#en `nnz` counts stored entries. The seasonal matrices reuse the annual coordinates, so summer can have an explicit zero at a cell with reports in other seasons. Count the positives and remove stored zeros with `dropzeros!`. Either way, `Nonzero(:summer)` selects 20,447 cells.

@assert nnz(seasons.summer) == 108_995
@assert count(!iszero, nonzeros(seasons.summer)) == 20_447
foreach(dropzeros!, seasons)
@assert nnz(seasons.summer) == 20_447
A = (; value=annual, seasons...)
D = MatrixData(A; rowdata=rows, coldata=cols, rownames=:name, colnames=:name);

# 先问哪些位置有记录。`Nonzero(:value)` 可以沿稀疏列找有限非零值。关闭逐格刻度和网格，轴上只留少量索引。`0.60cs` 让点径随格子短边变化，额外的 `1px` 让缩小后的点仍能看见。
#en First ask which cells have reports. `Nonzero(:value)` can use stored positions in sparse columns to find finite nonzeros. Keep just a few index ticks and omit the grid. The diameter tracks the short side through `0.60cs`. An extra `1px` keeps the dots visible at low magnification.

dots = Layer(Bubble(); mask=Nonzero(:value), encode=(size=0.60cs + 1px, color="#198987"))
fig, ax, p = matrixplot(D, dots; matrixticks=false, figure=(size=(1000, 540),),
    axis=(xaxisposition=:top, xgridvisible=false, ygridvisible=false,
          xticksvisible=false, yticksvisible=false, backgroundcolor="#F1F7F7",
          title="Species reports   /   2005–2007", titlealign=:left))
hidespines!(ax)
rowids = [1, 100, 200, 300, 400, m]
colids = [1, 1000, 2000, 3000, 4000, n]
ax.yticks = ([cellcenter(p, i, 1)[2] for i in reverse(rowids)], string.(reverse(rowids)))
ax.xticks = ([cellcenter(p, 1, j)[1] for j in colids], string.(colids))
fig
save("nonzero.png", fig); # hide

# ![三年观鸟清单的非零点阵，密集的横带与几条较深的竖带相交。](nonzero.png)
#en ![Annual nonzero cells form horizontal bands crossed by a few dense columns.](../../../../generated/cases/large/nonzero.png)
#
# 一个点只说明至少有一份清单报告了这种鸟。空白表示没有相应记录。观测次数少和没有检出都可能留下空白。全图中相邻的点还可能重叠，要读取单格数值可以放大或查格。
#en Each dot indicates at least one report. Blank cells have no corresponding record. Limited survey effort and nondetection can both leave blanks. Adjacent dots may overlap at this scale. Zoom in or query a cell to read its value.
#
# ## 让颜色表示清单数
#en ## Encode report counts with color
#
# 掩膜决定画哪些格子，`Source` 的 `scope` 决定自动尺度考虑哪些值。默认 `:all` 包含隐式零，`:stored` 包含所有存储项，`:nonzero` 连显式零也排除。这里让下限取最小非零值 1。全年最大值为 196，为了看清低值之间的差异，把 20 及以上的格子统一画成最深色。
#en The mask selects cells to draw. The `scope` of a `Source` controls which values enter automatic scale statistics. The default `:all` includes implicit zeros, `:stored` takes all stored entries and `:nonzero` also skips explicit zeros. Let the lower bound follow the smallest positive count, one. The maximum is 196. To distinguish smaller counts, give every count of 20 or more the darkest color.

reports = Source(:value; scope=:nonzero)
encoding = (size=0.60cs + 1px, color=reports => Scale(domain=(nothing, 20)))
palette = ["#73B6B9", "#219C92", "#126977", "#0E3E54"]
Makie.update!(p; encode=encoding, colormap=palette)
matrixlegend(fig[1, 2], p; channel=:color, title="Checklists",
    values=[1, 5, 10, 15, 20], labels=["1", "5", "10", "15", "20+"])
@assert extrema(nonzeros(annual)) == (1, 196) # hide
nothing # hide

# ## 按年份分块
#en ## Group columns by year
#
# 表中已按年份排列，每年内按完整清单总数从多到少排序。`colgroups=:year` 在年份交界处分块，`colgap` 给相邻块留出间隔。用 `updatedata!` 同时提交原数据和新布局，在每段的中点标上年份。行仍按分类目和学名排列。
#en Columns already run in year order, with the most surveyed localities first within each year. `colgroups=:year` splits consecutive years and `colgap` separates them. Pass the same data with a new layout to `updatedata!` and label each block at its midpoint. Rows still follow taxonomic order and scientific name.

L = MatrixLayout(D; colgroups=:year, colgap=70)
updatedata!(p => D; layout=L)
blocks = colblocks(p)
years = [b.group for b in blocks]
centers = [b.center for b in blocks]
@assert years == [2005, 2006, 2007]
@assert [length(b.indices) for b in blocks] == [1595, 1652, 1377]
@assert centers == [797.5, 2491, 4075.5]
ax.xticks = (centers, string.(years))
ax.title = "Annual reports   /   Most surveyed localities first"
fig
save("years.png", fig); # hide

# ![2005、2006、2007 年的三个分块各自左侧较密，颜色在 20 份清单处饱和。](years.png)
#en ![Three blocks for 2005, 2006 and 2007, each denser at the left. The color saturates at 20 checklists.](../../../../generated/cases/large/years.png)
#
# 每块左端更密，那里也有更多清单。直接比较颜色容易把调查次数的差异看成鸟种分布的差异。稍后把各季的记录数除以相应的清单总数。
#en The denser left edges also have more checklists. Survey effort can affect these colors. We will divide each seasonal count by the corresponding checklist total.
#
# ## 放大乌溪南岸
#en ## Zoom in on Wuxi
#
# 按 2006 年乌溪南岸的记录数降序排列鸟种，让两个 9 靠在一起。只取一列做排序，五张矩阵仍共用原始行列号。`index=:original` 让 `cellcenter` 按原始行号找位置，`cellat` 返回的 `row` 是重排后的显示行号。
#en Sort species by decreasing report count at Wuxi in 2006 to place the two nines together. Only one column supplies the sort key. All five matrices retain their original indices. Pass `index=:original` to `cellcenter` to look up a source row. The `row` returned by `cellat` gives its new display position.

j = only(findall((cols.year .== 2006) .& (cols.name .== "彰化烏溪南岸")))
order = sortperm(collect(annual[:, j]); rev=true)
sorted = MatrixLayout(D; rowperm=order, colgroups=:year, colgap=70)
updatedata!(p => D; layout=sorted)
i = only(findall(==("Glareola maldivarum"), rows.sci))
bird = cellat(p, cellcenter(p, i, j; index=:original))
@assert (bird.i, bird.j, bird.row, bird.value) == (93, 1638, 41, 9)
nextbird = cellat(p, cellcenter(p, bird.row + 1, j))
@assert nextbird.rowdata.sci == "Phoenicurus auroreus" && nextbird.value == 9

# 取显示行 38–45、列 1631–1645。用左下格和右上格的外角设置范围，年份间隙已包含在坐标中。矩阵的行号向下增加，所以左下角取最后一行。平移时可以换两段索引，再调用 `limits!`。
#en Show display rows 38–45 and columns 1631–1645. Use opposite outer corners to set the limits, including any offsets from block gaps. Rows increase downward, so the bottom left uses the last row. Change the ranges and call `limits!` again to pan.

rr, cc = (bird.row - 3):(bird.row + 4), (j - 7):(j + 7)
x1, y1 = cellanchor(p, last(rr), first(cc), :bottomleft)
x2, y2 = cellanchor(p, first(rr), last(cc), :topright)
limits!(ax, x1, x2, y1, y2)
ax.xticks = ([cellcenter(p, 1, k)[1] for k in cc],
             [k == j ? "Wuxi" : string(k) for k in cc])
ax.yticks = ([cellcenter(p, r, j)[2] for r in reverse(rr)], rows.sci[order[reverse(rr)]])
ax.xticklabelsize = 13
ax.title = "2006   /   Rows sorted by reports at Wuxi"
fig
save("window.png", fig); # hide

# ![乌溪南岸列居中，燕鸻和黄尾鸲对应两个颜色相同的相邻气泡。](window.png)
#en ![The middle Wuxi column has adjacent bubbles of the same color for the pratincole and redstart.](../../../../generated/cases/large/window.png)
#
# 第 1639 列在燕鸻这一行留白。放大没有改变数据或掩膜，仍能查到这个零值。在线性 Axis 上，这里的 `Bubble()` 使用有界尺寸、命名数值源和 `Nonzero`，包可以只处理视口附近的候选格。任意 `Where` 谓词、函数映射或自定义图元不保证有同样的裁剪效果。
#en The pratincole row is blank in column 1639. Zooming leaves the data and mask intact, so you can still query that zero. On a linear Axis, this `Bubble()` uses a bounded size, a named numeric source and `Nonzero`. MatrixMakie can restrict candidates to the vicinity of the viewport. Arbitrary `Where` predicates, function mappings and custom glyphs do not guarantee that optimization.

@assert cellat(p, cellcenter(p, bird.row, j + 1)).value == 0
@assert bird.coldata.surveys == (6, 6, 6, 6)

# ## 选出四季都有调查的地点
#en ## Select localities surveyed in all four seasons
#
# 现在要跨地点比较，先选 2006 年每季至少有 6 份完整清单的七个地点。没有调查的季节缺少分母，不能把它的报告比例记成零。按学名选六行，按原始地名选七列，给五张矩阵取相同的切片。这样只有 42 格需要自定义绘制。
#en To compare localities, choose seven with at least six complete checklists in every season of 2006. A season without surveys has no denominator and no reporting rate. Select six rows by scientific name and seven columns by their source labels. Slice all five matrices with the same original indices. Only 42 cells now need custom drawing.

names = ["Glareola maldivarum", "Phoenicurus auroreus", "Egretta garzetta",
         "Tringa nebularia", "Bubulcus ibis", "Ardea cinerea"]
places = ["台北關渡", "台北華江橋", "新竹港南", "彰化烏溪南岸", "彰化漢寶", "嘉義鰲鼓", "宜蘭塭底"]
R = [only(findall(==(s), rows.sci)) for s in names]
C = [only(findall((cols.year .== 2006) .& (cols.name .== s))) for s in places]
@assert all(k -> minimum(cols.surveys[k]) >= 6, C)
detail = MatrixData(map(a -> a[R, C], A);
    rownames=["Oriental Pratincole", "Daurian Redstart", "Little Egret",
              "Common Greenshank", "Cattle Egret", "Grey Heron"],
    colnames=["Guandu", "Huajiang", "Gangnan", "Wuxi", "Hanbao", "Aogu", "Wendi"],
    coldata=(surveys=cols.surveys[C],));

# 先画浅黄色底色，标出第四列的前两行。叠上全年清单数，检验窗口中的两个 9 是否仍在原来的记录上。这里的空白表示全年没有报告。
#en Highlight the first two rows of column four in pale yellow. Overlay annual counts to verify that both nines still refer to the same records as in the zoomed view. A blank here means no reports that year.

f, b, focus = matrixplot(detail; glyph=Tile(), mask=Where(c -> c.col == 4 && c.row <= 2),
    encode=(color="#FFF1CE",), gridvisible=true, gridcolor="#DCE7EC", gridwidth=1,
    axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
          xticklabelsize=14, title="2006   /   Checklists reporting each species", titlealign=:left),
    figure=(size=(1000, 560),))
hidespines!(b)
numbers = matrixplot!(focus; glyph=NumberGlyph(), mask=Nonzero(:value),
    encode=(text=c -> string(c.value), fontsize=20, color="#155364"))
@assert cellat(numbers, cellcenter(numbers, 1, 4)).data == bird.data
@assert cellat(numbers, cellcenter(numbers, 2, 4)).data == nextbird.data
f
save("counts.png", f); # hide

# ![六种鸟在七个地点的记录数，乌溪南岸高亮的两个格子都写着 9。](counts.png)
#en ![Annual counts for six species at seven localities. Both highlighted Wuxi cells read nine.](../../../../generated/cases/large/counts.png)
#
# ## 用花瓣比较四季
#en ## Compare seasons with petals
#
# 关渡的春季有 44 份完整清单，乌溪南岸只有 6 份。对每个季节，分子取自 `c.data` 中报告该鸟种的清单数，分母取自 `c.coldata.surveys` 中的完整清单总数。乌溪南岸的两行可以直接对照[分组首页](../large.md)。
#en Guandu has 44 spring checklists and Wuxi has six. For each season, divide the report count from `c.data` by the complete checklist count in `c.coldata.surveys`. Compare the two Wuxi rows with the [opening example](../large.md).

function reporting_rates(c)
    x = c.data
    return (x.spring, x.summer, x.autumn, x.winter) ./ c.coldata.surveys
end

@assert reporting_rates(bird) == (4, 4, 1, 0) ./ 6
@assert reporting_rates(nextbird) == (2, 0, 2, 5) ./ 6

# 从格心向上画春季，顺时针依次是夏、秋、冬。`petal` 用两段贝塞尔曲线勾出一个闭合轮廓。先把四个方向的轮廓做好，画每格时只改变比例。参见[自定义图元](../../guide/glyphs/custom_glyphs.md)。
#en Spring points up. Summer, autumn and winter follow clockwise. Two Bézier curves form one closed outline. Build all four orientations once and scale them for each cell. See [custom glyphs](../../guide/glyphs/custom_glyphs.md).

function petal(dx, dy)
    point(u, v) = (u * dx - v * dy, u * dy + v * dx)
    Makie.BezierPath([
        Makie.MoveTo(0, 0),
        Makie.CurveTo(point(0.38, 0.42)..., point(1, 0.44)..., point(1, 0)...),
        Makie.CurveTo(point(1, -0.44)..., point(0.38, -0.42)..., 0, 0),
        Makie.ClosePath()
    ])
end

petals = (petal(0, 1), petal(1, 0), petal(0, -1), petal(-1, 0))
inks = ("#1C9E73", "#ECA826", "#DC5739", "#4D66C4")
function flower!(pen; rates)
    for (path, rate, color) in zip(petals, rates, inks)
        iszero(rate) && continue
        Makie.poly!(pen, path; scale=0.44sqrt(rate) * cs, color)
    end
    Makie.scatter!(pen, 0, 0; markersize=0.066cs, color="#142F42")
end
nothing # hide

# 花瓣长和宽都乘以报告比例的平方根，面积就与比例成正比。比例为零时跳过那一瓣。删除数字层，保留底色和网格。用 `GlyphLegend` 的 `samples` 依次让一个季节达到 100%，展示方向和最大面积。
#en Multiplying both dimensions by the square root of the reporting rate makes area proportional to that rate. Skip zero petals. Remove the numbers but keep the background and grid. Each `GlyphLegend` sample sets one season to 100% to show its direction and maximum area.

delete!(b, numbers)
flowers = matrixplot!(focus; glyph=flower!, mask=Nonzero(:value),
    encode=(rates=reporting_rates,))
samples = [(rates=ntuple(k -> k == s ? 1.0 : 0.0, 4),) for s in 1:4]
key = GlyphLegend(; samples, labels=["Spring", "Summer", "Autumn", "Winter"], title="100%")
matrixlegend(f[1, 2], flowers, key; cellsize=58)
b.title = "2006   /   Share of complete checklists by season"
@assert all(cellat(flowers, cellcenter(flowers, r, k)).data == # hide
            cellat(p, cellcenter(p, R[r], C[k]; index=:original)).data # hide
            for r in eachindex(R), k in eachindex(C)) # hide
f
save("seasons.png", f); # hide

# ![乌溪南岸的燕鸻以向上和向右的绿、黄色花瓣为主，黄尾鸲向左的蓝色冬季花瓣最大。](seasons.png)
#en ![At Wuxi, spring and summer dominate the pratincole glyph. The redstart has its largest petal on the left, in winter.](../../../../generated/cases/large/seasons.png)
#
# 乌溪南岸的燕鸻在春夏分别有 4/6 的清单提到它，冬季没有记录。黄尾鸲在冬季有 5/6，夏季没有记录。小白鹭在这里四季都是 6/6，可作为满瓣的参照。每瓣都有自己的分母，四个比例无需加到 100%。
#en At Wuxi the pratincole appears on 4/6 checklists in both spring and summer and none in winter. The redstart appears on 5/6 in winter and none in summer. The Little Egret provides a reference with 6/6 in every season. Each petal has its own denominator, so the four rates need not sum to 100%.
#
# ## 只看冬季报告比例过半的格子
#en ## Keep cells reported on more than half of winter checklists
#
# 用 `Nonzero(:winter)` 先选冬季有记录的位置，再用 `Where` 比较冬季清单数。掩膜决定整朵花是否保留，入选的格子仍显示四季。移除黄色提示，避免把高亮误读为筛选结果。
#en Start with `Nonzero(:winter)` and use `Where` to compare reports with the winter total. The mask selects whole flowers, keeping the other seasons for comparison. Hide the yellow cue so it cannot be mistaken for a match.

frequent = Nonzero(:winter) & Where(c -> 2 * c.data.winter > c.coldata.surveys[4])
Makie.update!(focus; visible=false)
Makie.update!(flowers; mask=frequent)
b.title = "2006   /   Reported on more than half of winter checklists"
@assert cellat(flowers, cellcenter(flowers, 1, 4)).value == 9
f
save("winter.png", f); # hide
#md deletematrix!(flowers); # hide

# ![冬季报告比例过半的格子保留整朵花，乌溪南岸的燕鸻消失，黄尾鸲仍在。](winter.png)
#en ![All petals remain for qualifying cells. At Wuxi the pratincole disappears while the redstart remains.](../../../../generated/cases/large/winter.png)
#
# 燕鸻这一格现在是空白，`cellat` 仍返回全年合计 9。要恢复原图，给 `flowers` 重新设置 `mask=Nonzero(:value)`，再把 `focus` 的 `visible` 设回 `true`。
#en The pratincole cell is now blank but `cellat` still returns the annual total of nine. Restore `mask=Nonzero(:value)` on `flowers` and set `visible=true` on `focus` to return to the previous view.
#
# ## 比较建图和重绘开销
#en ## Compare construction and redraw costs
#
# 先数清三个范围内的数据。乌溪南岸窗口有 120 格，按全年记录数排序后有 60 个非零值。这是落在窗口内的格子数，边缘气泡也可能从窗口外伸进来。
#en Count the data in each region first. After sorting, the 120-cell Wuxi window has 60 nonzero cells. These counts refer to cells inside the window. Bubbles from just outside may also reach its edges.

one_year = annual[:, cols.year .== 2006]
@assert (nnz(one_year), nnz(annual), nnz(annual[order[rr], cc])) == (38_569, 108_995, 60)
#md deletematrix!(p); # hide

# | 输入 | 显示范围 | 输入存储项 | 范围内非零格 |
# |:---|:---|---:|---:|
# | 2006 年 | 486 × 1,652 | 38,569 | 38,569 |
# | 三年 | 486 × 4,624 | 108,995 | 108,995 |
# | 同一份三年数据 | 8 × 15 | 108,995 | 60 |
#en | Input | Visible region | Stored entries | Nonzero cells in region |
#en |:---|:---|---:|---:|
#en | 2006 | 486 × 1,652 | 38,569 | 38,569 |
#en | Three years | 486 × 4,624 | 108,995 | 108,995 |
#en | Same three years | 8 × 15 | 108,995 | 60 |
#
# 在本机用 `@timed` 分两次测量。第一次只建图。随后先画一帧，再用 `notifydata!` 通知相同的数据，连同 `colorbuffer` 生成下一帧一起计时。这样可以重复触发更新，又不用修改清单。统一使用全年矩阵、相同画布和气泡层，省去刻度与图例。第三组沿用前面算出的窗口坐标，因此保留相同的行序和年份间隙。
#en Use `@timed` for two separate measurements. First construct the plot. Render an initial frame, then notify the unchanged matrix with `notifydata!` and include the next `colorbuffer` in the redraw measurement. This exercises updates without editing the records. Use only the annual matrix, the same canvas and bubble layer, and no tick labels or legends. The third case reuses the earlier window coordinates, so keep the same row order and year gaps.
#

function trial(data, layout, layer, bounds)
    build = @timed matrixplot(data, layer; layout, matrixticks=false,
        figure=(size=(1000, 540),), axis=(limits=bounds,))
    canvas, axis, plot = build.value
    hidedecorations!(axis)
    Makie.colorbuffer(canvas; px_per_unit=1)
    redraw = @timed begin
        notifydata!(plot, :value)
        Makie.colorbuffer(canvas; px_per_unit=1)
    end
    deletematrix!(plot)
    return (build_ms=1000 * build.time, redraw_ms=1000 * redraw.time,
            build_MiB=build.bytes / 2^20, redraw_MiB=redraw.bytes / 2^20)
end

function measure(args...)
    trial(args...)
    runs = [trial(args...) for _ in 1:3]
    return map((a, b, c) -> round(sort([a, b, c])[2]; digits=2), runs...)
end

layer = Layer(Bubble(); mask=Nonzero(:value), encode=encoding, colormap=palette)
single = MatrixData(one_year)
full = MatrixData(annual; coldata=(year=cols.year,))
whole = (nothing, nothing);

# 在本机依次运行三组计时。前两组使用自动坐标范围，最后一组直接从放大窗口开始。
#en Run these three measurements locally. The first two use automatic limits. The last starts in the zoomed window.
#
#md # ```julia
#md # @show measure(single, MatrixLayout(single; rowperm=order), layer, whole)
#md # @show measure(full, sorted, layer, whole)
#md # @show measure(full, sorted, layer, (x1, x2, y1, y2))
#md # ```
@show measure(single, MatrixLayout(single; rowperm=order), layer, whole) #src
@show measure(full, sorted, layer, whole) #src
@show measure(full, sorted, layer, (x1, x2, y1, y2)) #src
#
# 每组先预热一次，再逐项取三次测量的中位数。`ms` 是毫秒，`MiB` 是 Julia 分配量，不能据此推算峰值内存。前两组比较输入规模，后两组比较同一输入的视口。缩小视口后仍要准备全局颜色尺度、生成相同尺寸的图像，耗时不会按可见格数等比例缩小。这里测的是 CairoMakie 静态重绘，桌面拖动的帧率需要另测。
#en Warm up each case once and take the median of three runs per metric. Times are in milliseconds and MiB reports Julia allocations, which do not measure peak memory. Compare the first two cases for input size and the last two for viewport size. A smaller window still requires global color statistics and a full-size image, so elapsed time need not scale with visible cell count. These measurements cover CairoMakie redraws. Interactive frame rates require a separate test.
#
# 下表是一次本机运行的中位数（Windows，Julia 1.13.5，CairoMakie 0.15.17）。第二、三行的输入完全相同，局部重绘的分配量明显更小。建图计时不含首帧，不能用它估计读者要等多久才能看到图。换机器或后端时请重新测量。
#en These medians come from one run on Windows with Julia 1.13.5 and CairoMakie 0.15.17. The last two cases use identical data, with much lower redraw allocations for the window. Construction excludes the first frame, so its timing alone cannot predict time to first display. Measure again on a different machine or backend.
#
# | 范围 | 建图 (ms) | 重绘 (ms) | 建图分配 (MiB) | 重绘分配 (MiB) |
# |:---|---:|---:|---:|---:|
# | 2006 年 | 15.42 | 129.48 | 3.78 | 63.16 |
# | 三年全图 | 15.44 | 497.71 | 3.98 | 177.36 |
# | 乌溪南岸窗口 | 15.68 | 6.49 | 4.50 | 0.56 |
#en | View | Build (ms) | Redraw (ms) | Build allocations (MiB) | Redraw allocations (MiB) |
#en |:---|---:|---:|---:|---:|
#en | 2006 | 15.42 | 129.48 | 3.78 | 63.16 |
#en | Three years | 15.44 | 497.71 | 3.98 | 177.36 |
#en | Wuxi window | 15.68 | 6.49 | 4.50 | 0.56 |
#
# ## 数据来源与复现
#en ## Source and reproduction
#
# 数据来自 Taiwan Wild Bird Federation, Lin MM, Chen WJ, Lin DL, Ko CJ, Lin RS, Ding TS（2018），[Taiwan Wild Bird Federation Bird Records Database v1.6](https://ipt.taibif.tw/resource?r=cwbfbrd&v=1.6)，Taiwan Endemic Species Research Institute。[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。仓库的 `examples/data/birds/SOURCE.txt` 保留了署名、原始归档的 SHA-256 和处理说明。
#en Data adapted from Taiwan Wild Bird Federation, Lin MM, Chen WJ, Lin DL, Ko CJ, Lin RS, Ding TS (2018), [Taiwan Wild Bird Federation Bird Records Database v1.6](https://ipt.taibif.tw/resource?r=cwbfbrd&v=1.6), Taiwan Endemic Species Research Institute. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See `examples/data/birds/SOURCE.txt` for attribution, the archive SHA-256 and processing notes.
#
# 汇总时只取 2005–2007 年标记为完整的清单，用 `eventID` 关联物种记录。保留 `species` 级别，按清单和原始学名去重。每年按 3–5、6–8、9–11 月和同一日历年的 1、2、12 月分季。地名只清理了首尾空白和末尾的逗号、`NULL` 等标记，同名地点可能覆盖多条路线。报告比例受调查方式和观测条件影响，不能据此断言某种鸟在当地不存在。
#en The aggregation joins complete 2005–2007 checklists to observations by `eventID`. It retains `species` records and counts a scientific name once per checklist. The seasons cover March–May, June–August, September–November and January, February and December of the same calendar year. Locality labels lose surrounding whitespace, trailing commas and trailing `NULL`. One label can cover several routes. Survey methods and conditions affect reporting rates. A missing report cannot establish absence.
#
# 如需重新生成三张表，解压[原始归档](https://ipt.taibif.tw/archive.do?r=cwbfbrd&v=1.6)，在仓库根目录运行下方命令。将最后一个参数换成包含 `event.txt` 和 `occurrence.txt` 的目录。命令会覆盖仓库中的三张汇总表。
#en To regenerate the three tables, unpack the [source archive](https://ipt.taibif.tw/archive.do?r=cwbfbrd&v=1.6). Run the following command at the repository root with the directory containing `event.txt` and `occurrence.txt` as its last argument. This replaces the three bundled tables.
#
# ```sh
# julia --project=. examples/data/birds/prepare.jl path/to/extracted_archive
# ```
#en ```sh
#en julia --project=. examples/data/birds/prepare.jl path/to/extracted_archive
#en ```
#
# API 速查　[`MatrixData`](@ref) · [`Nonzero`](@ref) · [`Source`](@ref) · [`Scale`](@ref) · [`MatrixLayout`](@ref) · [`cellanchor`](@ref) · [`cellat`](@ref) · [`Where`](@ref) · [`GlyphLegend`](@ref) · [`notifydata!`](@ref)
#en API reference　[`MatrixData`](@ref) · [`Nonzero`](@ref) · [`Source`](@ref) · [`Scale`](@ref) · [`MatrixLayout`](@ref) · [`cellanchor`](@ref) · [`cellat`](@ref) · [`Where`](@ref) · [`GlyphLegend`](@ref) · [`notifydata!`](@ref)
