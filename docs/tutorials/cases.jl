# # 综合案例
#en # Examples
#
# 点击成图进入案例。每篇从准备数据开始，逐步加上图层、标注和图例。复用其中一段代码时，可以从页末的 API 速查链接查看参数。
#en Choose a plot to open a collection. Each example starts with data and builds up the layers, annotations and legends. Follow the API links at the end of each page to look up arguments.
#
# ```@raw html
# <div class="start-plots glyph-plots">
#   <a href="./cases/correlation.html"><img src="./cases/correlation/upper_ellipses.png" alt="汽车指标相关矩阵，红蓝椭圆沿上三角排列，对角线为蓝色斜线">相关矩阵</a>
#   <a href="./cases/layout.html"><img src="./cases/layout/tree-blocks.png" alt="汽车指标热图按聚类树分块，树叶、分类色带和横柱与非等宽行列对齐">布局与对齐</a>
#   <a href="./cases/data.html"><img src="./cases/data/duplex.png" alt="每对存储与计算节点用两支蓝色单边箭头表示读写量和传输速率">多类型数据</a>
#   <a href="./cases/interaction.html"><img src="./cases/interaction/day.png" alt="七个气象站的全天风场，箭头、阵风环与水滴叠在风速色块上">更新与交互</a>
#   <a href="./cases/large.html"><img src="./cases/large/seasons.png" alt="六种鸟在七个地点的四季花瓣图，黄色底色标出乌溪南岸的两条记录">大规模矩阵</a>
#   <a href="./cases/custom.html"><img src="./cases/custom/reversals.png" alt="八项水质指标的双弧表盘，浅黄色标出五对分季与合并相关方向相反的指标">自定义</a>
# </div>
# ```
#en ```@raw html
#en <div class="start-plots glyph-plots">
#en   <a href="./cases/correlation.html"><img src="../../generated/cases/correlation/upper_ellipses.png" alt="Red and blue ellipses above blue diagonal lines in a matrix of vehicle correlations">Correlation matrices</a>
#en   <a href="./cases/layout.html"><img src="../../generated/cases/layout/tree-blocks.png" alt="A clustered heatmap of vehicle variables with tree leaves, strips and bars aligned to unequal cells">Layout and alignment</a>
#en   <a href="./cases/data.html"><img src="../../generated/cases/data/duplex.png" alt="Paired blue arrows show the volume and rate of reads and writes between storage and compute nodes">Different data types</a>
#en   <a href="./cases/interaction.html"><img src="../../generated/cases/interaction/day.png" alt="Arrows, gust rings and rain drops over wind tiles at seven weather stations">Updates and interaction</a>
#en   <a href="./cases/large.html"><img src="../../generated/cases/large/seasons.png" alt="Seasonal petals for six birds at seven localities with two Wuxi records highlighted">Large matrices</a>
#en   <a href="./cases/custom.html"><img src="../../generated/cases/custom/reversals.png" alt="Double arcs for eight lake measurements with five sign reversals in yellow">Customization</a>
#en </div>
#en ```
#
# 用 11 项汽车指标画[气泡和数值](triangles.md)，把它们合到[阶梯网格](cases/correlation/staircase.md)里，再用两张表分别标出[相关强度和 p 值](cases/correlation/significance.md)。
#en Plot 11 vehicle variables with [bubbles and numbers](triangles.md), combine them on a [stepped grid](cases/correlation/staircase.md), then use two tables to show [correlation strength and p-values](cases/correlation/significance.md).
#
# 同一张表还可以按指标用途[分块并描边](cases/layout/blocks.md)，放大 Road 并[重算边缘统计](cases/layout/annotations.md)，再按[聚类树的叶序](cases/layout/trees.md)重排。
#en Use the same table to [outline blocks by family](cases/layout/blocks.md), zoom into Road to [recompute marginal counts](cases/layout/annotations.md) and reorder the matrix to [align with a dendrogram](cases/layout/trees.md).
#
# 一格也可以存两条传输记录。先用气泡比较[行列占比](cases/data/flows.md)，再用[两支单边箭头](cases/data/intervals.md)分开读写，最后用[蓝色深浅](cases/data/relations.md)比较传输速率。
#en A cell can hold two transfer records. Compare [row and column shares](cases/data/flows.md) with bubbles, separate reads and writes with [paired arrows](cases/data/intervals.md), then compare rates with [shades of blue](cases/data/relations.md).
#
# 跟踪东堤站 14:00 的观测，先[订正阵风、补入雨量并扩展到全天](cases/interaction/layers.md)，再[拖动阈值滑块，点选图元查看站点曲线](cases/interaction/picking.md)。
#en Follow East Pier at 14:00. [Correct the gust, fill in rainfall and complete the day](cases/interaction/layers.md), then [adjust the threshold and click a glyph to see the station’s curves](cases/interaction/picking.md).
#
# 乌溪南岸的燕鸻和黄尾鸲各出现在 9 份清单中。从三年的[稀疏观鸟矩阵](cases/large/sparse.md)找到这两格，用四片花瓣比较季节分布，再测量全图和局部窗口的绘制开销。
#en The pratincole and redstart each appear on nine checklists at Wuxi. Find both cells in a [sparse matrix of three years of bird records](cases/large/sparse.md), compare seasons with four petals and measure the cost of full and zoomed views.
#
# 浊度与叶绿素 a 在枯水期和丰水期都呈负相关，合并后却呈正相关。用[双弧表盘](cases/custom/glyphs.md)和[角度映射](cases/custom/mappings.md)比较三个读数，在[图例里放大真实格子](cases/custom/legends.md)，再[筛选方向反转的指标对](cases/custom/masks.md)。
#en Turbidity and chlorophyll a correlate negatively in each season but positively when pooled. Compare the three readings with [a double arc](cases/custom/glyphs.md) and [angular mappings](cases/custom/mappings.md), [enlarge cells in a legend](cases/custom/legends.md) and [highlight sign reversals](cases/custom/masks.md).
