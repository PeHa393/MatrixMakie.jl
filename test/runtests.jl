using MatrixMakie
using Test
import Makie
include("../examples/correlation.jl")

struct OffsetRows <: AbstractMatrix{Int} end
Base.size(::OffsetRows) = (2, 3)
Base.axes(::OffsetRows) = (0:1, 1:3)

function sixcells()
    A = [1 2 3; 4 5 6]
    D = MatrixData(A; colweights=[2, 2, 1])
    L = MatrixLayout(D; rowperm=[2, 1], colperm=[3, 1, 2])
    return A, D, L
end

@testset "1.1 Data and layout" begin
    A, D, L = sixcells()
    @test D.value === A
    V = view(A, :, 1:2)
    @test MatrixData(V).value === V
    @test L.x.centers == [0.5, 2, 4]
    @test L.y.centers == [1.5, 0.5]
    @test L.x.widths == [1, 2, 2]
    @test L.x.limits == (0, 5) && L.y.limits == (0, 2)
    @test L.x.blocks == [1:3] && L.y.blocks == [1:2]
    for row in 1:2, col in 1:3
        c = MatrixMakie.CellContext(D, L, row, col)
        @test (c.row, c.col) == (row, col)
        @test (c.i, c.j) == ((2, 1)[row], (3, 1, 2)[col])
        @test c.value == c.data.value == [6 4 5; 3 1 2][row, col]
        @test c.width == c.colweight == (1, 2, 2)[col]
        @test c.height == c.rowweight == 1
        @test Tuple(cellcenter(L, row, col)) == ((0.5, 2, 4)[col], (1.5, 0.5)[row])
        @test cellrect(L, row, col) == Makie.Rect2d((0, 1, 3)[col], 2-row, c.width, 1)
        @test cellcenter(L, c.i, c.j; index=:original) == cellcenter(L, row, col)
    end
    @test MatrixLayout(MatrixData(A; rowweights=[1, 2]); rowperm=[2, 1]).y.centers == [2, 0.5]
    fractional = MatrixData(A; rowweights=[0.1, 0.2], colweights=[0.1, 0.2, 0.3])
    layout = MatrixLayout(fractional)
    for axis in (layout.x, layout.y)
        @test axis.widths == axis.hi .- axis.lo
    end
    @test MatrixMakie.check_layout(fractional, layout) === nothing
    for M in (zeros(1, 3), fill(missing, 2, 1), ones(1, 1))
        layout = MatrixLayout(MatrixData(M))
        @test Tuple(cellcenter(layout, 1, 1)) == (0.5, size(M, 1) - 0.5)
    end
    for M in (zeros(0, 1), zeros(1, 0), OffsetRows(), [1, 2])
        @test_throws ArgumentError MatrixData(M)
    end
    for w in (0, -1, missing, Inf, -Inf, NaN)
        @test_throws ArgumentError MatrixData(A; rowweights=[1, w])
    end
    @test_throws ArgumentError MatrixLayout(MatrixData(A; rowweights=[1e30, 1]))
    @test_throws ArgumentError MatrixLayout(D; rowperm=[2, 2])
    @test_throws ArgumentError MatrixLayout(D; colperm=[2, 3, 4])
    @test_throws DimensionMismatch MatrixData(A; rowweights=[1])
    @test_throws DimensionMismatch MatrixLayout(D; colperm=[1, 2])
    @test_throws BoundsError cellcenter(L, 0, 1)
    @test_throws BoundsError cellrect(L, 1, 4)
end

include("bubbles.jl")
include("layers.jl")
include("metadata.jl")
include("scales.jl")
include("sources.jl")
include("encoding.jl")
include("glyphs.jl")
include("builtin_glyphs.jl")
include("tiles.jl")
include("legend.jl")
include("heatmaps.jl")
include("masks.jl")
include("symbols.jl")
include("partitions.jl")
include("corrplot.jl")
include("glyphlegends.jl")
include("legend_layouts.jl")
include("legend_presets.jl")
include("blocks.jl")
include("gaps.jl")
include("grid.jl")
include("marginals.jl")
include("interaction.jl")
include("phase6.jl")
include("phase6s.jl")
include("phase7.jl")
include("public_api.jl")
