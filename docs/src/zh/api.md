# API 速查

| 任务 | 接口与参数 | 教程与案例 |
|---|---|---|
| 取块和定位 | [`rowblocks`](@ref) · [`colblocks`](@ref) · [`matrixblocks`](@ref) · [`blockanchor`](@ref) | [块索引](generated/guide/axes/blocks.md) · [用途分组](generated/cases/layout/blocks.md) · [子表重算](generated/cases/layout/annotations.md) |
| 选框 | [`matrixplot`](@ref) · [`matrixgrid!`](@ref) (`blockvisible`, `blockmask`) · [`Where`](@ref) | [网格](generated/guide/axes/grid.md) · [块谓词](generated/guide/axes/blocks.md) · [单元格](generated/guide/glyphs/masks.md) |
| 设置距离 | [`MatrixLayout`](@ref) (`rowgap`, `colgap`) · [`LevelGaps`](@ref) | [布局](generated/guide/axes/layout.md) · [分类间距](generated/guide/axes/gaps.md) · [树](generated/cases/layout/trees.md) |
| 查空白带 | [`rowgaps`](@ref) · [`colgaps`](@ref) · [`gapat`](@ref) · [`cellat`](@ref) | [条带](generated/guide/axes/gaps.md) · [坐标](generated/guide/axes/cells.md) · [拾取](generated/guide/axes/picking.md) |
| 对齐与更新 | [`gapvars`](@ref) · [`axisvars`](@ref) · [`updatemeta!`](@ref) · [`notifymeta!`](@ref) | [边图](generated/guide/axes/marginals.md) · [更新](generated/guide/axes/updates.md) · [风场](generated/cases/interaction/picking.md) |

从[图例与颜色条](generated/guide/legends.md)选择图层和通道，或查阅[图例预设](generated/guide/legend_presets.md)，学习[只标气泡两端](generated/guide/legend_presets/bubbles.md)和[为八种图元调整图例](generated/guide/legend_presets/gallery.md)。

按名称查找参数与返回值。相关矩阵案例演示怎样[分区叠层](generated/triangles.md)、[绘制阶梯网格与椭圆](generated/cases/correlation/staircase.md)和[按相关强度与 p 值分档](generated/cases/correlation/significance.md)。

布局与对齐案例演示怎样[设置权重和块间隙](generated/cases/layout/blocks.md)、[对齐色带与边缘柱状图](generated/cases/layout/annotations.md)和[定位聚类树的叶子](generated/cases/layout/trees.md)。

多类型数据案例演示怎样[从结构体读取数据](generated/cases/data/flows.md)、[为读写箭头共享尺度](generated/cases/data/intervals.md)和[组合图元图例与速率颜色条](generated/cases/data/relations.md)。

更新与交互案例演示怎样[一起扩展风场与雨量矩阵](generated/cases/interaction/layers.md)，再[调节阵风阈值、拾取图元并联动站点曲线](generated/cases/interaction/picking.md)。

大规模矩阵案例用观鸟清单演示怎样[筛选非零值、放大局部、绘制四季花瓣并比较重绘开销](generated/cases/large/sparse.md)。

自定义案例用湖泊水质数据演示怎样[组合双弧和指针](generated/cases/custom/glyphs.md)、[映射三个相关系数](generated/cases/custom/mappings.md)、[排版真实格子的图例](generated/cases/custom/legends.md)和[高亮相关方向反转的指标对](generated/cases/custom/masks.md)。

```@raw html
<!-- #region api -->
```

```@autodocs
Modules = [MatrixMakie]
Private = false
```

```@raw html
<!-- #endregion api -->
```
