@testset "5.4b Projected cell geometry and pick ownership" begin
    _,D,L = sixcells()
    f,a,p = matrixplot(D; layout=L,axis=(aspect=DataAspect(),))
    q = matrixplot!(p,fill(9,2,3);glyph=Bubble())
    ctx = p.context[]
    for (sz,xs,ys) in (((900,450),(0,5),(0,2)),((400,720),(0.1,4.5),(0.2,1.8)))
        Makie.resize!(f,sz...)
        xlims!(a,xs...)
        ylims!(a,ys...)
        Makie.colorbuffer(f)
        v = a.scene.viewport[]
        @test all(v.origin .> 0)
        scale = Makie.widths(v) ./ Makie.widths(a.finallimits[])
        for r in 1:2,c in 1:3
            pt = cellcenter(p,r,c)
            localpoint = (pt .- minimum(a.finallimits[])) .* scale
            @test isapprox(cellcenter(p,r,c;space=:pixel),localpoint;atol=1e-4)
            @test isapprox(cellcenter(p,r,c;space=:figure),localpoint .+ v.origin;atol=1e-4)
            rect = cellrect(p,r,c;space=:figure)
            @test isapprox(maximum(rect),cellanchor(q,r,c,:topright;space=:figure);atol=1e-4)
        end
        events(f).mouseposition[] = Tuple(cellcenter(p,1,2;space=:figure))
        @test mousecell(p).value == 4 && mousecell(q).value == 9 && isnothing(pickcell(p))
        events(f).mouseposition[] = (0,0)
        @test isnothing(mousecell(p))
    end
    @test_throws ArgumentError cellcenter(p,1,1;space=:window)
    child = only(q.plots)
    @test MatrixMakie.picked_cell(ctx,child,1).cell.value == 9
    for i in (0,-1,7)
        @test isnothing(MatrixMakie.picked_cell(ctx,child,i))
    end
    delete!(a,q)
    @test isnothing(MatrixMakie.picked_cell(ctx,child,1))
    @test_throws ArgumentError mousecell(q)
    @test_throws ArgumentError pickcell(q)
    deletematrix!(p)
    @test isempty(ctx.picks)
end
