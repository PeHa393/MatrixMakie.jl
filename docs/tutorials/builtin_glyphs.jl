# # 图元选型图鉴
#en # Choosing a glyph
#
# 把同一组有符号的数排成 8 行，每行只换一种图元。先看中间的零值，再沿同一列向下读。需要查精确数值时看文字，比较方向时看柱形或指针。
#en Read one series of signed values in eight different ways. Start at zero in the middle and read down a column. Text gives exact values, while bars and needles emphasize direction.
#
# ## 八种内置图元
#en ## Eight built-in glyphs
#
# ![八行图元对照，负值红色、正值蓝色，零值列的柱形只剩零线，仪表指针朝上](atlas.png)
#en ![Eight rows of glyphs with red negatives and blue positives. At zero the bar shows its baseline and the needle points up.](../../generated/atlas.png)
#
# | 图元 | 适合读什么 | 主要通道 |
# |:---|:---|:---|
# | [`Tile()`](guide/glyphs/tiles.md) | 连续场的高低、区域分布 | `color` |
# | [`NumberGlyph()`](guide/glyphs/tiles.md) | 数值、单位和标签 | `text`、`fontsize`、`align`、`color` |
# | [`Bubble()`](guide/glyphs/markers.md) | 计数、绝对值 | `size`、`color`、`strokecolor` |
# | [`Marker(:diamond)`](guide/glyphs/markers.md) | 类别、方位 | `marker`、`size`、`rotation` |
# | [`Sector()`](guide/glyphs/sectors.md) | 比例与进度 | `fraction`、`radius`、`startangle`、`clockwise` |
# | [`Bar()`](guide/glyphs/bars.md) | 相对基准的正负差值 | `height`、`width`、`direction` |
# | [`Lollipop()`](guide/glyphs/bars.md) | 距离零点的位置 | `height`、`direction`、`marker`、`dotsize` |
# | [`Dial()`](guide/glyphs/sectors.md) | 有上下限的读数 | `angle`、`radius`、`startangle`、`endangle` |
#en | Glyph | Useful for | Main channels |
#en |:---|:---|:---|
#en | [`Tile()`](guide/glyphs/tiles.md) | Spatial patterns and intensity | `color` |
#en | [`NumberGlyph()`](guide/glyphs/tiles.md) | Exact values, units and labels | `text`, `fontsize`, `align`, `color` |
#en | [`Bubble()`](guide/glyphs/markers.md) | Counts and magnitudes | `size`, `color`, `strokecolor` |
#en | [`Marker(:diamond)`](guide/glyphs/markers.md) | Categories and orientation | `marker`, `size`, `rotation` |
#en | [`Sector()`](guide/glyphs/sectors.md) | Proportions and progress | `fraction`, `radius`, `startangle`, `clockwise` |
#en | [`Bar()`](guide/glyphs/bars.md) | Signed differences from a reference | `height`, `width`, `direction` |
#en | [`Lollipop()`](guide/glyphs/bars.md) | Endpoint relative to zero | `height`, `direction`, `marker`, `dotsize` |
#en | [`Dial()`](guide/glyphs/sectors.md) | Bounded readings | `angle`, `radius`, `startangle`, `endangle` |
#
# 上表列出主要通道。需要描边、基线或方向等选项，见[完整通道表](guide/glyphs/encoding.md)。要组合自己的形状，见[图元与 Pen](guide/glyphs/custom_glyphs.md)。
#en The table highlights the main channels. See the [full channel list](guide/glyphs/encoding.md) for outlines, baselines and direction, or [draw a custom glyph with Pen](guide/glyphs/custom_glyphs.md).
#
# ## 让每一行使用不同图元
#en ## Choose a different glyph for each row
#
# `Where` 按原始行号选格。每个 `matrixplot!` 都复用第一层的矩阵、标签和网格。气泡和扇形都用面积表示绝对值，颜色保留正负号。
#en `Where` selects cells by original row. Every `matrixplot!` call reuses the first layer’s matrix, labels and grid. Bubbles and sectors encode magnitude by area and keep the sign in color.

using CairoMakie, MatrixMakie

v = collect(-1.0:0.2:1.0)
names8 = ["Tile", "NumberGlyph", "Bubble", "Marker", "Sector", "Bar", "Lollipop", "Dial"]
D = MatrixData(repeat(v', 8, 1); rownames=names8, colnames=string.(v))
atrow(i) = Where(c -> c.i == i)
ink = Source(:value, sign) => Levels(-1 => :firebrick3, 0 => :gray50, 1 => :steelblue4)
extent = :value => Scale(domain=(-1, 1), range=(-0.4, 0.4))

fig, ax, p = matrixplot(D; glyph=Tile(), mask=atrow(1),
    encode=(color=:value => Scale(domain=(-1, 1)),), colormap=:RdBu,
    gridvisible=true, gridcolor=:gray86, axis=(xaxisposition=:top,),
    figure=(size=(810, 500), figure_padding=22))
matrixplot!(p; glyph=NumberGlyph(), mask=atrow(2),
    encode=(text=c -> string(c.value), color=ink))
matrixplot!(p; glyph=Bubble(), mask=atrow(3),
    encode=(size=Source(:value, abs) => Scale(sqrt; range=(0, 0.8)), color=ink))
matrixplot!(p; glyph=Marker(:diamond), mask=atrow(4),
    encode=(marker=Source(:value, sign) => Levels(-1=>:dtriangle, 0=>:diamond, 1=>:utriangle),
            size=0.55cs, color=ink))
matrixplot!(p; glyph=Sector(), mask=atrow(5),
    encode=(fraction=c -> abs(c.value), color=ink))
matrixplot!(p; glyph=Bar(), mask=atrow(6), encode=(height=extent, color=ink))
matrixplot!(p; glyph=Lollipop(), mask=atrow(7),
    encode=(direction=:x, height=extent, color=ink))
matrixplot!(p; glyph=Dial(), mask=atrow(8),
    encode=(angle=:value => Scale(domain=(-1, 1), range=(π, 0)), color=ink))
fig
save("atlas.png", fig); # hide
@assert cellat(p, cellcenter(p, 8, 6)).value == 0 # hide

# ## 用四种图元读月度偏差
#en ## Compare four glyphs on monthly deviations
#
# 两个风场各有 12 个月的模拟发电量偏差，以计划值的百分比表示。每组四行重复同一风场的记录。扇形满圆对应偏差绝对值 30%，柱形向上表示超额，水平棒棒糖向右表示超额，仪表盘从左到右覆盖 −30% 到 +30%。
#en Simulate monthly generation deviations from plan for two wind farms. Each four-row block repeats one farm’s readings. A full disk means a magnitude of 30%. Positive deviations point up for bars and right for horizontal lollipops. Dials sweep from −30% on the left to +30% on the right.

months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
coast = [-18, -9, 0, 6, 16, 22, 11, 4, -7, -14, -25, -12]
ridge = [12, 21, 15, 4, -8, -19, -28, -16, 0, 9, 23, 30]
A = [repeat(coast', 4, 1); repeat(ridge', 4, 1)]
farm = repeat(["Coast", "Ridge"], inner=4)
D2 = MatrixData(A; rownames=farm .* " " .* repeat(names8[5:8], 2), colnames=months)
L = MatrixLayout(D2; rowgroups=farm, rowgap=0.35)
everyfour(k) = Where(c -> mod1(c.i, 4) == k)
span = :value => Scale(domain=(-30, 30), range=(-0.4, 0.4))
fig2, ax2, pie = matrixplot(D2; layout=L, glyph=Sector(), mask=everyfour(1),
    encode=(fraction=Source(:value, abs) => Scale(domain=(0, 30)), color=ink),
    gridvisible=true, gridcolor=:gray87, axis=(xaxisposition=:top,),
    figure=(size=(950, 510), figure_padding=24))
bar = matrixplot!(pie; glyph=Bar(), mask=everyfour(2),
    encode=(height=span, color=ink))
stick = matrixplot!(pie; glyph=Lollipop(), mask=everyfour(3),
    encode=(height=span, color=ink), style=(glyph=(direction=:x,),))
dial = matrixplot!(pie; glyph=Dial(), mask=everyfour(4),
    encode=(angle=:value => Scale(domain=(-30, 30), range=(π, 0)),))
key = matrixlegend(fig2[1, 2], dial, :value;
    values=[-30, 0, 30], title="Δ (%)", cellsize=48)
fig2
save("glyphs.png", fig2); # hide

# ![两个风场逐月对照，沿海风场三月偏差为零，山脊风场十二月达到正 30%](glyphs.png)
#en ![Coast meets plan in March and Ridge is 30% over plan in December.](../../generated/glyphs.png)
#
# `matrixlegend` 的第三个位置参数 `:value` 指定原始偏差。图例沿用 `dial` 的角度映射，三个指针依次向左、向上、向右。保留返回的 `key`，下一步就能单独放大图例。
#en The third argument to `matrixlegend`, `:value`, selects raw deviations. The angle mapping on `dial` points the three needles left, up and right. Keep the returned `key` to enlarge the legend in the next step.
#
# ## 改变方向与描边
#en ## Change direction and outlines
#
# 给扇形加深灰外圈，缺口仍透明。把柱形改为水平、棒棒糖改为竖直，隐藏棒棒糖的零线并固定端点直径。换向后数值长度沿新方向计算，显式的 `12px` 保持不变。
#en Give the sectors dark outlines while keeping the gaps transparent. Switch to horizontal bars and vertical lollipops. Hide the lollipop baselines and fix the dot diameter. Numeric heights follow the new direction while `12px` stays fixed.

Makie.update!(pie; style=(glyph=(strokecolor=:gray30,),))
Makie.update!(bar; style=(glyph=(direction=:x,),))
Makie.update!(stick; style=(glyph=(direction=:y, baselinewidth=0,
                                   linecolor=:gray35, dotsize=12px),))
Makie.update!(key; cellsize=60)
fig2
save("glyphs-horizontal.png", fig2); # hide

# ![相同月度数据换成水平柱形、竖直棒棒糖和深灰扇形轮廓](glyphs-horizontal.png)
#en ![Horizontal bars, vertical lollipops and dark sector outlines on the same monthly data.](../../generated/glyphs-horizontal.png)
#
# 需要逐格换向时，在 `rowdata` 中准备 `dir` 向量，把 `direction=c -> c.rowdata.dir` 写入 `encode`。这种映射依赖行字段，可用 `matrixlegend(fig2[1, 3], bar; cells=[(2, 1)])` 取柱形层的实际单元格作图例。
#en For different directions by row, add a `dir` field to `rowdata` and use `direction=c -> c.rowdata.dir` in `encode`. Since that rule needs row metadata, sample a real cell from the bar layer with `matrixlegend(fig2[1, 3], bar; cells=[(2, 1)])`.
#
# API 速查　[`Tile`](@ref) · [`NumberGlyph`](@ref) · [`Bubble`](@ref) · [`Marker`](@ref) · [`Sector`](@ref) · [`Bar`](@ref) · [`Lollipop`](@ref) · [`Dial`](@ref)
#en API reference　[`Tile`](@ref) · [`NumberGlyph`](@ref) · [`Bubble`](@ref) · [`Marker`](@ref) · [`Sector`](@ref) · [`Bar`](@ref) · [`Lollipop`](@ref) · [`Dial`](@ref)
