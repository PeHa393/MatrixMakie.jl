module CorrplotTriangles
using Test
include("../examples/corrplot/triangles.jl")

@testset "A8 and A5 reference triangles" begin
    @test labels[q5] == split("gear am drat mpg vs qsec wt disp cyl hp carb")
    ids = LinearIndices(R)[q5, q5]
    # Blank cells read from figure 11, independent of the chosen cutoff.
    blanks = [(5,1),(5,2),(6,1),(6,2),(6,3),(7,6),(10,1),(10,2),(11,1),(11,2),(11,3)]
    for lower in (true, false)
        fig, p, overlay, bar = correlation_triangle(lower)
        @test size(Makie.colorbuffer(fig; px_per_unit=1)) == (672,672)
        @test bar.vertical[] == !lower
        @test parse.(Float64, bar.ticks[][2]) == collect(-1:0.2:1)
        @test matrixlayout(p).x.perm == matrixlayout(p).y.perm == q5
        cells = p.index_map[]
        sizes = only(p.plots).markersize[]
        if lower
            @test cells == overlay.index_map[] == [ids[i,j] for j in 1:11 for i in j+1:11 if (i,j) ∉ blanks]
            @test only(overlay.plots).input_text[] == [@sprintf("%.2f", R[k]) for k in cells]
            @test length(sizes) == 44
            @test all(s -> s[1] == s[2], sizes)
            area_ratio = first.(sizes).^2 ./ abs.(R[cells])
            @test area_ratio ≈ fill(first(area_ratio), 44) rtol=1e-5
        else
            @test cells == [ids[i,j] for j in 1:11 for i in 1:j-1]
            @test overlay.index_map[] == [ids[i,i] for i in 1:11]
            @test length(sizes) == 55
            @test only(p.batches[]).rotations ≈ fill(π/4, 55)
            @test sum.(abs2, sizes) ≈ fill(sum(abs2, first(sizes)), 55)
            @test [(a^2-b^2)/(a^2+b^2) for (a,b) in sizes] ≈ R[cells] rtol=1e-5
        end
    end
end
end
