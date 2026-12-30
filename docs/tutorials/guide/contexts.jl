# # 矩阵数据与上下文
#en # Matrix data and contexts
#
# South 在 Q3 的 3 笔订单，为什么能同时画成一个数字、一个色块和一个表示 75% 的气泡？从同一张六格表出发，先找到图层，再查一个格子，最后决定交给图元哪个值。
#en How can three orders in South during Q3 appear as a label, a colored tile and a bubble showing 75%? Follow the same entry in a six-cell table. Find the layer, inspect the cell, then choose a value for the glyph.
#
# 1. [从矩阵到图层](contexts/objects.md)　`D` 装数据，`L` 排位置，`p` 是画出的图层。叠加一张退单表，看看哪些层一起更新。
# 2. [单元格与行列元数据](contexts/metadata.md)　用 `cellat` 取得单元格 `c`。换行后，订单数、地区名和季度目标还能对上吗？
# 3. [数据源与上下文](contexts/sources.md)　从 `c.value` 读到 3，用 `Source` 算出 `3 / 4`，再把达成率换成直径。
#en 1. [From a matrix to plot layers](contexts/objects.md)　`D` holds data, `L` places the cells and `p` is a plot layer. Add a returns table to see which layers update together.
#en 2. [Cells and row and column metadata](contexts/metadata.md)　Use `cellat` to get a cell `c`. Follow the count, region and target through a change of row order.
#en 3. [Data sources and contexts](contexts/sources.md)　Read 3 from `c.value`, compute `3 / 4` with a `Source` and map that fraction to a diameter.
#
# 每篇都可以独立运行。最后用一份 8 行 10 列的样本数据，试试权重、分组和稀疏矩阵。
#en Each page runs independently. Finish with an example using weights, groups and a sparse matrix of 8 samples by 10 features.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./contexts/objects.html"><img src="./contexts/order_layers.png" alt="底色和数字表示订单数，橙圈标出有退单的位置">从矩阵到图层</a>
#   <a href="./contexts/metadata.html"><img src="./contexts/order_positions.png" alt="调换两行，橙框仍圈住 South 在 Q3 的 3 笔订单">单元格与行列元数据</a>
#   <a href="./contexts/sources.html"><img src="./contexts/order_progress.png" alt="气泡直径表示订单数占地区目标的比例">数据源与上下文</a>
#   <a href="./axes/data.html"><img src="./axes/metadata.png" alt="按样本和指标重排气泡，白字标出偏差大的格子">实例 · 行列元数据与稀疏矩阵</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./contexts/objects.html"><img src="../../../generated/guide/contexts/order_layers.png" alt="Fill and numbers show orders. Orange rings mark returns.">From a matrix to plot layers</a>
#en   <a href="./contexts/metadata.html"><img src="../../../generated/guide/contexts/order_positions.png" alt="When rows swap, the orange outline follows the three orders in South during Q3.">Cells and row and column metadata</a>
#en   <a href="./contexts/sources.html"><img src="../../../generated/guide/contexts/order_progress.png" alt="Bubble diameters show orders as a fraction of each region’s target.">Data sources and contexts</a>
#en   <a href="./axes/data.html"><img src="../../../generated/guide/axes/metadata.png" alt="Reordered bubbles with large deviations labeled in white.">Example · Metadata and sparse matrices</a>
#en </div>
#en ```
