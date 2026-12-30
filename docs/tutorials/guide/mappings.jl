# # 掩膜、映射与尺度
#en # Masks, mappings and scales
#
# 读一张气泡图时，先选一个格子。它为什么空着？如果有气泡，是什么决定了它的大小和颜色？
#en Pick a cell in a bubble chart. Why is it empty? If it has a bubble, what determines its size and color?
#
# 1. [哪些格子参与绘制？](glyphs/masks.md) 用 `mask` 选择本层的格子，例如只画非零订单。
# 2. [哪个参数读什么数据？](glyphs/encoding.md) 用 `encode` 把订单数交给气泡的 `size`，把颜色固定为青色。
# 3. [订单数怎么换成直径？](glyphs/scales.md) 用 `Scale` 把计数换成格子短边的比例。要按全表排名着色，试试[自定义尺度](glyphs/custom_scales.md)。
#en 1. [Which cells should appear?](glyphs/masks.md) Use `mask` to select cells for this layer, such as those with nonzero orders.
#en 2. [Which data feeds each parameter?](glyphs/encoding.md) Use `encode` to map counts to bubble `size` and set a fixed teal fill.
#en 3. [How does a count become a diameter?](glyphs/scales.md) Use `Scale` to convert counts into fractions of the shorter cell side. For colors based on rank across the table, try a [custom scale](glyphs/custom_scales.md).
#
# 隐藏零订单后，0 仍可以是色板起点。自动尺度从数据源取样，掩膜只筛选要逐格绘制的位置。对照[同一张表上的两种统计范围](glyphs/encoding.md)。
#en Zero can still anchor the palette after you hide zero orders. Automatic scales use the source sample. The mask selects the cells to draw. Compare [two statistical scopes on the same table](glyphs/encoding.md).
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./glyphs/masks.html"><img src="./glyphs/masks.png" alt="传感器相关矩阵上三角标数值，下三角画气泡">掩膜 · 选择哪些格子</a>
#   <a href="./glyphs/encoding.html"><img src="./glyphs/occupancy.png" alt="气泡面积表示载客率，颜色表示晚点分钟数">映射 · 读懂 encode</a>
#   <a href="./glyphs/scales.html"><img src="./glyphs/shared.png" alt="门店的实际销量和目标圈共用尺度">内置尺度 · 如何选和用</a>
#   <a href="./glyphs/custom_scales.html"><img src="./glyphs/rank.png" alt="服务响应延迟按经验排名着色">自定义尺度 · 从函数到经验排名</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./glyphs/masks.html"><img src="../../../generated/guide/glyphs/masks.png" alt="Sensor correlations as numbers above and bubbles below the diagonal">Masks and cell selection</a>
#en   <a href="./glyphs/encoding.html"><img src="../../../generated/guide/glyphs/occupancy.png" alt="Bus occupancy by area and delay by color">Mappings with encode</a>
#en   <a href="./glyphs/scales.html"><img src="../../../generated/guide/glyphs/shared.png" alt="Sales and target rings with a shared scale">Choosing a built-in scale</a>
#en   <a href="./glyphs/custom_scales.html"><img src="../../../generated/guide/glyphs/rank.png" alt="Service latencies colored by empirical rank">Custom scales and empirical ranks</a>
#en </div>
#en ```
