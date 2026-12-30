# # 单通道图元图例
#en # Single-channel glyph legends
#
# 看一个转运中心的月度记录，先问发出了多少包裹，再问主要靠哪种方式运输。每次只解释一个通道，就能分别给出大小和形状的读法。
#en For each hub and month, ask how many parcels shipped and which mode carried the most. Explain size and shape separately with one key per channel.
#
# ## 连续尺寸和样本标签
#en ## Continuous sizes and sample labels
#
# 模拟 8 个转运中心一年的包裹量、主要运输方式和延误率。包裹量用件数存储，延误率用百分数存储。`channel=:size` 把给定的代表值送进主图的尺寸尺度。
#en Simulate monthly parcel counts, dominant transport modes and delay percentages for eight hubs. `channel=:size` passes representative counts through the main plot’s size scale.

using CairoMakie, MatrixMakie, Random

rng = Xoshiro(162)
months = split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec")
base = [1600, 2300, 3100, 3700, 4700, 5600, 6500, 7300]
season = [0.8, 0.7, 1.1, 1.0, 1.1, 1.2, 0.9, 0.8, 1.0, 1.1, 1.3, 1.4]
parcels = round.(Int, base .* season' .* (0.85 .+ 0.30 .* rand(rng, 8, 12)))
mode = rand(rng, [:road, :road, :rail, :air], 8, 12)
late = round.(0.5 .+ 7 .* rand(rng, 8, 12).^2; digits=1)
D = MatrixData((value=parcels, mode=mode, late=late);
    rownames=string.("Hub ", 1:8), colnames=months)
area = Scale(sqrt; domain=(0, 12000), range=(0, 0.84))
fig, ax, p = matrixplot(D; glyph=Bubble(), encode=(size=:value => area,),
    style=(glyph=(color=:teal,),), gridvisible=true, gridcolor=:gray90,
    axis=(xaxisposition=:top,), figure=(size=(860, 460),))
key = matrixlegend(fig[1, 2], p; channel=:size, values=[1000, 4000, 9000],
    labels=["1,000", "4,000", "9,000"], title="Parcels", cellsize=48)
@assert [e.params.size for e in key.entries] ≈ 0.84 .* sqrt.([1, 4, 9] ./ 12) # hide
fig
save("counts.png", fig); # hide

# ![八个转运中心的月度包裹量。右侧三个圆分别代表一千、四千、九千件，直径之比为一比二比三](counts.png)
#en ![Monthly parcel volumes for eight hubs. The samples for one, four and nine thousand parcels have diameters in the ratio one to two to three.](../../../../generated/guide/legends/counts.png)
#
# 三个圆的面积比为 1∶4∶9。最大样本是 9,000 件，上限仍是主图的 12,000 件。改变 `values` 只会选择别的代表值。省略它时，普通连续尺寸通常取输入域的两端和中点。
#en The areas are in the ratio 1 to 4 to 9. The largest sample is 9,000 parcels but the domain still ends at 12,000. Changing `values` selects other examples. With ordinary continuous sizes, omitting it typically uses both endpoints and the midpoint.
#
# `cellsize` 是图例中每个正方形样本格的边长，默认 32 个逻辑像素，必须是有限正数。这里 4,000 件的圆直径为 `48 × 0.84 × √(4000 / 12000) ≈ 23.3` 像素。用 `Makie.update!(key; cellsize=36)` 缩小图例，主图不变。显式写成 `12px` 的尺寸则保持 12 个逻辑像素。
#en `cellsize` is the side of a square sample cell. It defaults to 32 logical pixels and must be positive and finite. The 4,000-parcel sample has diameter `48 × 0.84 × √(4000 / 12000) ≈ 23.3` pixels. `Makie.update!(key; cellsize=36)` shrinks the key alone. An explicit `12px` stays at 12 logical pixels.
#
# ## 选定件数，还是等分量程？
#en ## Fixed counts or evenly spaced inputs?
#
# 上面的 `values` 选了三个方便比较面积的件数。改用 `nsamples=4`，把 0 到 12,000 等分成三段，得到四个件数。零件对应零直径，仍有标签。平方根变换后，直径的增量逐渐变小。
#en The three counts in `values` make areas easy to compare. With `nsamples=4`, three equal intervals from 0 to 12,000 give four counts. Zero has a label and zero diameter. The square root makes each successive increase in diameter smaller.

strip = Figure(size=(500, 120))
even = matrixlegend(strip[1, 1], p; channel=:size, nsamples=4,
    labels=["0", "4,000", "8,000", "12,000"],
    vertical=false, cellsize=48, gap=32, title="Parcels")
@assert [e.params.size for e in even.entries] ≈ 0.84 .* sqrt.((0:3) ./ 3) # hide
strip
save("even_counts.png", strip); # hide

# ![横排四个件数，零件处只见标签，四千、八千和一万二千件的圆依次增大](even_counts.png)
#en ![A row with a label at zero and growing circles for four, eight and twelve thousand parcels.](../../../../generated/guide/legends/even_counts.png)
#
# 两种取样只能选一种。`nsamples` 至少为 2，按来源变换后的输入域取值。两者都省略时保留对数或自定义尺度的推荐刻度。想随数据变化调整代表值，见[气泡尺寸与端点标签](../legend_presets/bubbles.md)。
#en Choose one sampling method. The integer `nsamples` must be at least 2 and uses the input domain after the source transform. Omit both options to keep recommended logarithmic or custom ticks. See [Bubble sizes and endpoint labels](../legend_presets/bubbles.md) for samples that follow changing data.
#
# ## 类别控制形状，分箱控制大小
#en ## Categories for shapes and bins for sizes
#
# 用 `Levels` 把公路、铁路和航空映射到圆、方块和三角形。包裹量改用 `Bins` 分为三档。给形状和大小各放一个图例，可以避免逐一列出九种组合。
#en Map road, rail and air to circles, squares and triangles with `Levels`. Use `Bins` for three volume bands. Two separate legends avoid listing all nine combinations.

shapes = Levels(:road => :circle, :rail => :rect, :air => :utriangle)
bands = Bins([3000, 6000], [0.30, 0.51, 0.76])
fig2, ax2, symbols = matrixplot(D; glyph=Marker(:circle),
    style=(glyph=(size=0.64cs, color=:steelblue4),),
    encode=(marker=:mode => shapes, size=:value => bands),
    axis=(xaxisposition=:top,), gridvisible=true, gridcolor=:gray90,
    figure=(size=(925, 465),))
keys = GridLayout(fig2[1, 2])
modes = matrixlegend(keys[1, 1], symbols; channel=:marker, source=:mode,
    labels=["Road", "Rail", "Air"], title="Mode", cellsize=39)
volumes = matrixlegend(keys[2, 1], symbols; channel=:size,
    labels=["< 3,000", "3,000 – 5,999", "≥ 6,000"], title="Parcels", cellsize=44)
@assert bands(3000) == 0.51 && bands(6000) == 0.76
@assert all(e -> e.params.size == 0.64cs, modes.entries) # hide
@assert all(e -> e.params.marker === :circle, volumes.entries) # hide
fig2
save("modes.png", fig2); # hide

# ![右上图例固定尺寸，只改变运输方式的形状。右下图例固定为圆，只改变三个包裹量档位的尺寸](modes.png)
#en ![The top key varies shape at one size. The lower key uses circles to show three volume bands.](../../../../generated/guide/legends/modes.png)
#
# 单通道图例只重放选中的映射，其他通道使用图元的默认值和 `style.glyph`。因此形状图例统一用 `0.64cs`，尺寸图例统一用构造时的 `:circle`。希望样本也采用主图中的固定颜色时，把颜色放在样式里。另一个 `encode` 字段里的常量不会自动进入这个样本。
#en A single-channel key replays only the selected mapping. Other channels use glyph defaults and `style.glyph`. The shape key uses `0.64cs` throughout, while the size key uses the constructor’s `:circle`. Put a common color in the style to share it with the key. Constants in other `encode` fields are not replayed.
#
# 若要看 4,000 件空运包裹在矩阵里是什么样，可以用 `matrixlegend(pos, symbols, :value; values=[4000], fixed=(mode=:air,))`。这次同时计算大小和形状，得到一个中号三角形。
#en To see how 4,000 air parcels look in the matrix, use `matrixlegend(pos, symbols, :value; values=[4000], fixed=(mode=:air,))`. This evaluates both size and shape, giving a medium triangle.
#
# - `Levels` 按声明顺序列出类别。`Bins` 按阈值从低到高列出各档，等于阈值的值进入右侧一档。两者按规则列举，掩膜不会删掉暂时没画出的类别。
# - 离散映射用 `labels` 逐项改名，数量须和类别或区间数相同。省略时默认使用类别名或区间条件。离散图例无需 `values`，也不接受 `nsamples`。
#en - `Levels` follows declaration order. `Bins` follows increasing thresholds, with equality assigned to the higher bin. The rules define the list, so masking cells does not prune categories.
#en - For discrete mappings, supply one entry in `labels` per category or interval. Otherwise the key shows category names or interval conditions. Discrete keys need no `values` and reject `nsamples`.
#
# 用同样的 `Levels` 或 `Bins` 把类别映射到具体颜色时，`channel=:color` 也会生成一列图元样本。数值经连续尺度映射到颜色时，才会得到[连续颜色条](colorbars.md)。
#en When `Levels` or `Bins` maps categories to colors, `channel=:color` also produces individual glyph samples. A continuous numeric color mapping gives a [continuous colorbar](colorbars.md).
#
# ## 从文字图例到整组参数
#en ## From a text key to complete parameter sets
#
# 把延误率转成三个等级。第一张图只映射文字，图例自动写出分箱条件。注意 2% 属于 B，5% 属于 C。
#en Convert delay percentages to grades. Map text alone first and let the key describe each interval. Exactly 2% is B and 5% is C.

grades = Bins([2, 5], ["A", "B", "C"])
fig3, ax3, letters = matrixplot(D; glyph=NumberGlyph(),
    encode=(text=:late => grades,), style=(glyph=(fontsize=18,),),
    gridvisible=true, gridcolor=:gray90, axis=(xaxisposition=:top,),
    figure=(size=(865, 425),))
textkey = matrixlegend(fig3[1, 2], letters; channel=:text, title="Late (%)")
fig3
save("letters.png", fig3); # hide

# ![每格显示延误等级 A、B 或 C，右侧文字图例自动列出三个区间](letters.png)
#en ![Each cell shows A, B or C. The text key lists the corresponding intervals automatically.](../../../../generated/guide/legends/letters.png)
#
# 若等级同时决定文字和颜色，让每一档返回一个命名元组。把它直接传给 `encode`，图例用 `channel=:encode` 重放整组。这里先删去旧的文字图例，复用相同的布局位置。
#en To vary text and color together, return a named tuple for each bin and map the entire `encode`. Use `channel=:encode` to replay it. Remove the old text key before reusing its layout slot.

delete!(textkey)
colored = Bins([2, 5], [(text="A", color=:teal), (text="B", color=:darkgoldenrod),
                        (text="C", color=:firebrick3)])
Makie.update!(letters; encode=:late => colored)
whole = matrixlegend(fig3[1, 2], letters; channel=:encode, title="Late (%)",
    labels=["Under 2%", "2% to < 5%", "5% and over"])
@assert [e.params.text for e in whole.entries] == ["A", "B", "C"] # hide
fig3
save("grades.png", fig3); # hide

# ![蓝绿色 A、深黄色 B 和红色 C 同时出现在矩阵与图例中](grades.png)
#en ![Teal A, golden B and red C appear together in both the matrix and the key.](../../../../generated/guide/legends/grades.png)
#
# 若文字和颜色来自不同矩阵，或由普通函数读取行列信息，改用[多通道图例](samples.md)提供输入。单通道图例需要可取样的映射规则。
#en When text and color depend on different matrices or a function reads row or column metadata, provide inputs with a [multichannel legend](samples.md). A single-channel key needs a mapping it can sample.
#
# API 速查　[`matrixlegend`](@ref) · [`Scale`](@ref) · [`Levels`](@ref) · [`Bins`](@ref) · [`Marker`](@ref) · [`NumberGlyph`](@ref)
#en API reference　[`matrixlegend`](@ref) · [`Scale`](@ref) · [`Levels`](@ref) · [`Bins`](@ref) · [`Marker`](@ref) · [`NumberGlyph`](@ref)
