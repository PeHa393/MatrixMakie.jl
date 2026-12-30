# API reference

| Task | API and arguments | Guides and examples |
|---|---|---|
| Organize and read data | [`MatrixData`](@ref) · [`MatrixLayout`](@ref) · [`MatrixPlot`](@ref) · [`cellat`](@ref) | [Layers and bindings](generated/guide/contexts/objects.md) · [Cell fields](generated/guide/contexts/metadata.md) · [Data sources](generated/guide/contexts/sources.md) |
| Draw a glyph | `glyph` · [`MatrixMakie.resolve`](@ref) · [`cs`](@ref) | [Makie, SVG and Pen](generated/guide/glyphs/custom_glyphs.md) · [Gallery](generated/builtin_glyphs.md) · [Double arc](generated/cases/custom/glyphs.md) |
| Select cells | `mask` · [`Upper`](@ref) · [`Lower`](@ref) · [`Diag`](@ref) · [`Nonzero`](@ref) · [`Where`](@ref) | [Masks](generated/guide/glyphs/masks.md) · [Combine conditions](generated/cases/custom/masks.md) |
| Map parameters | `encode` · [`Source`](@ref) | [Syntax and channels](generated/guide/glyphs/encoding.md) · [Custom mappings](generated/cases/custom/mappings.md) |
| Choose a scale | [`Scale`](@ref) · [`Levels`](@ref) · [`Bins`](@ref) · [`MatrixMakie.prepare`](@ref) | [Built-in scales](generated/guide/glyphs/scales.md) · [Custom scales](generated/guide/glyphs/custom_scales.md) |
| Locate blocks | [`rowblocks`](@ref) · [`colblocks`](@ref) · [`matrixblocks`](@ref) · [`blockanchor`](@ref) | [Queries](generated/guide/axes/blocks.md) · [Families](generated/cases/layout/blocks.md) · [Subsets](generated/cases/layout/annotations.md) |
| Choose outlines | [`matrixplot`](@ref) · [`matrixgrid!`](@ref) (`blockvisible`, `blockmask`) · [`Where`](@ref) | [Grids](generated/guide/axes/grid.md) · [Block predicates](generated/guide/axes/blocks.md) · [Cells](generated/guide/glyphs/masks.md) |
| Set spacing | [`MatrixLayout`](@ref) (`rowgap`, `colgap`) · [`LevelGaps`](@ref) | [Layout](generated/guide/axes/layout.md) · [Categories](generated/guide/axes/gaps.md) · [Trees](generated/cases/layout/trees.md) |
| Find gaps | [`rowgaps`](@ref) · [`colgaps`](@ref) · [`gapat`](@ref) · [`cellat`](@ref) | [Strips](generated/guide/axes/gaps.md) · [Coordinates](generated/guide/axes/cells.md) · [Picking](generated/guide/axes/picking.md) |
| Align and update | [`gapvars`](@ref) · [`axisvars`](@ref) · [`updatemeta!`](@ref) · [`notifymeta!`](@ref) | [Margins](generated/guide/axes/marginals.md) · [Updates](generated/guide/axes/updates.md) · [Wind](generated/cases/interaction/picking.md) |

Choose a layer and channel in [Legends and colorbars](generated/guide/legends.md). See [Legend presets](generated/guide/legend_presets.md) to [label the endpoints of a bubble key](generated/guide/legend_presets/bubbles.md) or [customize legends for eight glyphs](generated/guide/legend_presets/gallery.md).

Look up arguments and return values here. The correlation examples show how to [layer the triangles](generated/triangles.md), [draw stepped grids and ellipses](generated/cases/correlation/staircase.md) and [bin correlation strengths and p-values](generated/cases/correlation/significance.md).

The layout examples show how to [set weights and block gaps](generated/cases/layout/blocks.md), [align strips and marginal bars](generated/cases/layout/annotations.md) and [position dendrogram leaves](generated/cases/layout/trees.md).

The transfer examples show how to [read fields from a matrix of records](generated/cases/data/flows.md), [share a scale between two arrows](generated/cases/data/intervals.md) and [combine glyph keys with a rate colorbar](generated/cases/data/relations.md).

The weather examples show how to [resize wind and rain matrices together](generated/cases/interaction/layers.md), then [adjust a gust threshold, pick glyphs and link station curves](generated/cases/interaction/picking.md).

The bird checklist example shows how to [filter nonzeros, zoom in, draw seasonal petals and compare redraw costs](generated/cases/large/sparse.md).

The lake survey shows how to [draw a double arc and needle](generated/cases/custom/glyphs.md), [map three correlations](generated/cases/custom/mappings.md), [lay out a key with real cells](generated/cases/custom/legends.md) and [highlight sign reversals](generated/cases/custom/masks.md).

```@raw html
<!--@include: zh/api.md#api-->
```
