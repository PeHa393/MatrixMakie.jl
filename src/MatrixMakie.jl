"""Draw, layer and update matrix glyphs on Makie axes. Start with [`matrixplot`](@ref)."""
module MatrixMakie

import Makie
using SparseArrays: SparseMatrixCSC, nnz, nonzeros, nzrange, rowvals

export MatrixData, MatrixLayout, cellcenter, cellrect, cellanchor, cellat
export rowblocks, colblocks, matrixblocks, blockanchor
export LevelGaps, rowgaps, colgaps, gapat
export Source, Scale, Levels, Bins, Layer, GlyphLegend
export Upper, Lower, Diag, Where, Nonzero, NumberGlyph
export Bubble, Marker, Tile, cw, ch, cs, px, matrixlayout
export Sector, Bar, Lollipop, Dial
export updatedata!, notifydata!, matrixvisible!, deletematrix!
export updatemeta!, notifymeta!
export matrixlegend, matrixgrid!
export axisvars, gapvars, axismeta, axisstat, marginalaxis
export mousecell, pickcell

# Qualified hooks for local glyphs and user-defined scales.
public resolve, prepare, domain, outputrange, get_ticks, get_ticklabels

include("layout.jl")
include("scales.jl")
include("glyphs.jl")
include("glyphs/bubble.jl")
include("glyphs/marker.jl")
include("glyphs/tile.jl")
include("glyphs/numberglyph.jl")
include("glyphs/sector.jl")
include("glyphs/signed.jl")
include("glyphs/bar.jl")
include("glyphs/lollipop.jl")
include("glyphs/dial.jl")
const BuiltinGlyph = Union{Bubble,Tile,Marker,NumberGlyph,Sector,Bar,Lollipop,Dial}

include("masks.jl")
include("encoding.jl")
include("batches.jl")
include("paths.jl")
include("recipe.jl")
include("grid.jl")
include("marginals.jl")
include("updates.jl")
include("interaction.jl")
include("legend.jl")
include("glyphlegends.jl")

end
