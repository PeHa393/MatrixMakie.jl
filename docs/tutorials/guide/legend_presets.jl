# # 图例预设
#en # Legend presets
#
# 给气泡图加一行黑色圆，只标最小和最大值。图层已经定义了直径怎样随数据变化，图例只需要选中这条映射。
#en Add a row of black circles with just the smallest and largest values labeled. The layer already defines how diameter changes with the data. The preset selects that mapping.

using CairoMakie, MatrixMakie

counts = [25 75 50 100]
fig, ax, p = matrixplot(counts; glyph=Bubble(),
    encode=(size=:value => Scale(sqrt; domain=(25, 100), range=(0.2, 0.9)),),
    figure=(size=(440, 205),))
key = matrixlegend(fig[2, 1], p; preset=:size_range)
@assert length(key.entries) == 4 # hide
fig
save("first_key.png", fig); # hide

# ![四个蓝色气泡下方是一行按直径递增的黑色气泡，两端标出 25 和 100](first_key.png)
#en ![Below four blue bubbles, a row of black circles grows in diameter from 25 to 100 with only the ends labeled.](../../../generated/guide/first_key.png)
#
# `fig[2, 1]` 把图例放到矩阵下方。`:size_range` 在这里取 25、50、75、100 四个输入值，经过同一条平方根尺度画圆。点击下图查看完整代码。
#en The position `fig[2, 1]` places the key below the matrix. Here `:size_range` samples 25, 50, 75 and 100 and draws circles using the same square-root scale. Choose a plot for the full example.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./legend_presets/bubbles.html"><img src="./legend_presets/range.png" alt="各线路的气泡矩阵下方并列着温差色条和载客率尺寸图例">气泡尺寸与端点标签</a>
#   <a href="./legend_presets/gallery.html"><img src="./legend_presets/gallery.png" alt="逐行比较八种图元的矩阵、默认图例和调整后的图例">内置图元预设图鉴</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./legend_presets/bubbles.html"><img src="../../../generated/guide/legend_presets/range.png" alt="A route matrix with a temperature bar and occupancy key side by side">Bubble sizes and endpoint labels</a>
#en   <a href="./legend_presets/gallery.html"><img src="../../../generated/guide/legend_presets/gallery.png" alt="Eight rows comparing matrix cells, default presets and customized legends">Built-in glyph legend presets</a>
#en </div>
#en ```
#
# ## 按图元选预设
#en ## Choose a preset by glyph
#
# | 图层的 `glyph` | 图例的 `preset` | 从 `encode` 读取的通道 |
# |:---|:---|:---|
# | `Bubble()` | `:size_range` | 连续尺寸 `:size` |
# | `Tile()` | `:swatches` | 离散填色 `:color` |
# | `Marker(:circle)` | `:shapes` | 形状 `:marker` |
# | `NumberGlyph()` | `:grades` | 文字 `:text` |
# | `Sector()` | `:fractions` | 占比 `:fraction` |
# | `Bar()`、`Lollipop()` | `:signed` | 正负高度 `:height` |
# | `Dial()` | `:angles` | 指针角度 `:angle` |
#en | Layer glyph | Preset | Channel in `encode` |
#en |:---|:---|:---|
#en | `Bubble()` | `:size_range` | Continuous `:size` |
#en | `Tile()` | `:swatches` | Discrete `:color` |
#en | `Marker(:circle)` | `:shapes` | Shape `:marker` |
#en | `NumberGlyph()` | `:grades` | Text `:text` |
#en | `Sector()` | `:fractions` | Share `:fraction` |
#en | `Bar()`, `Lollipop()` | `:signed` | Signed `:height` |
#en | `Dial()` | `:angles` | Needle `:angle` |
#
# 选中的通道始终由映射决定。其他参数先看图例调用中显式给出的值，再看预设、图层样式和图元默认值。比如加上 `color=:teal`，只有这组图例的圆变成蓝绿色。所有预设默认横排，`vertical=true` 改成纵排。可以同时写出匹配的 `channel` 或 `source` 核对来源。
#en The mapping determines the selected channel. For other parameters, explicit legend options take priority, followed by the preset, layer style and glyph defaults. Adding `color=:teal` changes only these sample circles. All presets start as rows. Use `vertical=true` for a column. You can supply a matching `channel` or `source` to check the mapping.
#
# 先读[选择与放置图例](legends/placement.md)了解随层声明。连续填色用[颜色条](legends/colorbars.md)，其他可取样映射用[单通道图例](legends/channels.md)。想让一个样本同时变化多个参数，或自己指定坐标，见[多通道与自定义图元图例](legends/samples.md)。
#en See [Choosing and placing legends](legends/placement.md) for declarations on a layer. Use a [colorbar](legends/colorbars.md) for continuous color or a [single-channel key](legends/channels.md) for other mappings. To vary several parameters together or set coordinates yourself, see [Multichannel and custom glyph legends](legends/samples.md).
#
# API 速查　[`matrixlegend`](@ref) · [`matrixplot`](@ref)
#en API reference　[`matrixlegend`](@ref) · [`matrixplot`](@ref)
