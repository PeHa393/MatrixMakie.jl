using Test, CairoMakie, MatrixMakie

@testset "Relocated legend rules" begin
    for glyph in (Bar(), Lollipop())
        f, _, p = matrixplot([-10 30]; glyph, encode=(height=:value => Scale(range=(-0.1,0.3)),))
        k = matrixlegend(f[1,2], p; preset=:signed)
        @test [x.params.height for x in k.entries] ≈ [-0.1,0,0.3]
        Makie.update!(k; nsamples=3)
        @test [x.params.height for x in k.entries] ≈ [-0.1,0.1,0.3]
        deletematrix!(p)
    end

    colors = (color=:value => Levels(1=>:red,2=>:blue),)
    f, _, p = matrixplot([1 2]; glyph=Tile(), encode=colors)
    k = matrixlegend(f[1,2], p; preset=:swatches)
    Makie.update!(p; encode=(color=:value => Scale(),))
    @test isempty(k.entries) && !k.axis.scene.visible[]
    Makie.update!(p; encode=colors)
    @test k.axis.scene.visible[] && [e.params.color for e in k.entries] == [:red,:blue]
    deletematrix!(p)

    f, _, p = matrixplot([1 2; 3 4]; glyph=Bubble(), encode=(size=:value => Scale(by=:row),))
    k = matrixlegend(f[1,2], p; preset=:size_range)
    @test length(k.entries) == 4
    @test length(matrixlegend(f[1,3], p; channel=:size).entries) == 3
    deletematrix!(p)
end
