@testset "5.2a Context grid, ticks and layering" begin
    _,D,L = sixcells()
    fig = Figure()
    ax = Axis(fig[1,1],limits=(0,6,0,3),xticks=[1.0])
    line = lines!(ax,[0,1],[0,0])
    baseline = subscriptions(ax)
    for _ in 1:2
        with_theme(Theme(MatrixPlot=(style=(grid=(visible=true,color=:yellow,linewidth=3),),))) do
            f,a,p = matrixplot(D; glyph=Bubble(), layout=L, gridwidth=1.5,style=(grid=(color=:blue,),))
            grid,block = p.context[].grid.plots
            @test a.scene.plots == [grid,block,p]
            @test grid.visible[] && grid.color[] == Makie.to_color(:blue) && grid.linewidth[] == 1.5
            @test a.xticks[] == ([0.5,2,4],["3","1","2"])
            deletematrix!(p)
        end
        p = matrixplot!(ax,D;layout=L, gridvisible=true, matrixticks=true,gridcolor=:red,
                        style=(grid=(color=:blue,),block=(visible=true,color=:green,)))
        ctx = p.context[]
        grid,block = ctx.grid.plots
        @test !ax.xgridvisible[] && !ax.ygridvisible[] && grid.color[] == Makie.to_color(:red)
        @test block.visible[] && block.color[] == Makie.to_color(:green)
        @test length(grid[1][]) == 14 && length(block[1][]) == 8
        @test ax.xticks[] == [1.] && ax.yticks[] == ([0.5,1.5],["1","2"])
        q = matrixplot!(p; glyph=NumberGlyph(),encode=(text="H",))
        @test ax.scene.plots == [line,p,grid,block,q]
        @test_throws ArgumentError matrixplot!(q;gridwidth=1)
        @test_throws ArgumentError matrixplot!(q;style=(block=(visible=false,),))
        Makie.update!(p; visible=false)
        matrixgrid!(q; gridwidth=2,blockvisible=false)
        @test grid.visible[] && !block.visible[] && grid.linewidth[] == 2
        matrixvisible!(q,false)
        @test !grid.visible[]
        matrixvisible!(p,true)
        @test grid.visible[] && !p.layer_visible[]
        delete!(ax,p)
        new = matrixplot!(q;glyph=Bubble())
        @test ax.scene.plots == [line,grid,block,q,new]
        updatemeta!(new; rownames=["i","j"],rowweights=[2,1])
        @test ax.yticks[] == ([1,2.5],["i","j"])
        @test ax.finallimits[] == Makie.Rect2d(0,0,6,3)
        ax.yticks = [2.]
        other = matrixplot!(ax,ones(2,2);gridvisible=true)
        deletematrix!(q)
        @test !ax.xgridvisible[] && ax.yticks[] == [2.]
        delete!(ax,other)
        @test ax.xgridvisible[] && ax.ygridvisible[] && ax.scene.plots == [line]
        ax.yticks = Makie.automatic
        @test subscriptions(ax) == baseline
        @test_throws ArgumentError matrixplot!(ax,D;gridwidth=-1)
        @test_throws "invalid bubble diameter" matrixplot!(ax,D;gridvisible=true,glyph=Bubble(),encode=(size=-1,))
        @test subscriptions(ax) == baseline && ax.scene.plots == [line]
    end
    f,a,p = matrixplot(D;gridvisible=false,style=(grid=(visible=true,),))
    @test a.scene.plots == [p]
    matrixgrid!(p;gridvisible=true)
    @test length(a.scene.plots) == 3
    deletematrix!(p)
end

module RegionExamples
include("../examples/phase5_regions.jl")
end

@testset "5.2b Repeated groups, gap pixels, C7 and E7" begin
    ex = RegionExamples
    D = ex.correlations()
    zeroL = MatrixLayout(D;rowgroups=:group,colgroups=:group)
    gaps = MatrixLayout(D;rowgroups=:group,colgroups=:group,rowgap=[0.5,0.25,0.75],colgap=[0.2,0.8,0.4])
    f,a,p = matrixplot(D;layout=zeroL,gridvisible=true,blockvisible=true,legend=Makie.automatic,
                       figure=(size=(840,780),))
    grid,block = p.context[].grid.plots
    @test zeroL.x.blocks == zeroL.y.blocks == [1:3,4:7,8:9,10:11]
    @test length(block[1][]) == 20 && length(grid[1][]) == 48 && p.index_map[] == 1:121
    matrixgrid!(p;blockwidth=3,blockvisible=false)
    @test matrixlayout(p) === zeroL && !block.visible[]
    matrixgrid!(p;blockvisible=true)
    updatedata!(p=>D;layout=gaps)
    @test last(gaps.x.limits) ≈ 12.4 && last(gaps.y.limits) ≈ 12.5
    @test length(grid[1][]) == 2*2*15*4 && length(block[1][]) == 2*2*8*4
    img = Makie.colorbuffer(f;px_per_unit=1)
    function background(x,y)
        i,j = floor.(Int,Makie.project(a.scene,Point2d(x,y)) .+ a.scene.viewport[].origin)
        RGBf(img[end-j,i+1]) == RGBf(1,1,1) && isnothing(cellat(p,x,y))
    end
    xs,ys = [3.1,7.6,10.2],[9.25,4.875,2.375]
    @test all(background(x,y) for x in xs, y in [ys;gaps.y.centers;gaps.y.lo[1:end-1]])
    @test all(background(x,y) for x in [gaps.x.centers;gaps.x.hi[1:end-1]], y in ys)
    band = Where(c->abs(c.row-c.col)<=1)
    same = Where(c->c.rowgroup == c.colgroup)
    b = [1,1,1,2,2,2,2,3,3,4,4]
    group = ex.groups
    ids(f) = [i+11(j-1) for j in 1:11 for i in 1:11 if f(i,j)]
    rules = p.rules[]
    cb = only(filter(x -> x isa Colorbar,f.content))
    state = (cb.ticks[],grid[1][],block[1][],a.xticks[],a.yticks[],a.finallimits[])
    for (m,n,expected) in ((band,31,ids((i,j)->abs(i-j)<=1)),(same,45,ids((i,j)->group[i]==group[j])),
          (Where(c->b[c.row]==b[c.col]),33,ids((i,j)->b[i]==b[j])),
          (band & same,25,ids((i,j)->abs(i-j)<=1 && group[i]==group[j])),
          (band | same,51,ids((i,j)->abs(i-j)<=1 || group[i]==group[j])),
          (Where(c->(c.row,c.col) in ((1,11),(4,2),(8,9))),3,[15,96,111]),
          (Upper & same & Where(c->abs(c.value)>=0.7),7,[12,23,24,60,70,79,80]),
          (Where(_->false),0,Int[]),(nothing,121,1:121))
        Makie.update!(p;mask=m)
        Makie.colorbuffer(f)
        @test sort(p.index_map[]) == expected && length(expected) == n
        @test p.rules[] === rules && MatrixMakie.domain(rules.color.prepared) == (-0.87,1.0)
        @test state == (cb.ticks[],grid[1][],block[1][],a.xticks[],a.yticks[],a.finallimits[])
        @test cellat(p,cellcenter(p,1,1)).value == 1 && isnothing(cellat(p,3.1,2))
    end
    Makie.update!(p;mask=same)
    ordered = MatrixLayout(D;rowgroups=:group,colgroups=:group,rowperm=ex.q5,colperm=ex.q4)
    updatedata!(p=>D;layout=ordered)
    @test sort(p.index_map[]) == ids((i,j)->group[i]==group[j])
    updatemeta!(p;rowdata=(group=fill('C',11),))
    @test sort(p.index_map[]) == 100:121
end

function expanded_edges(points)
    edges = Tuple{Int,Int,Int}[]
    for k in 1:2:length(points)
        a,b = points[k],points[k+1]
        d = a[1]==b[1] ? 1 : 2
        for j in Int(min(a[3-d],b[3-d])):Int(max(a[3-d],b[3-d]))-1
            push!(edges,(d,a[d],j))
        end
    end
    return edges
end

@testset "5.2c All six region figures, staircase edges and label updates" begin
    ex = RegionExamples
    for id in (1,3,4,5,6,7)
        f,a,p = ex.region(id)
        Makie.colorbuffer(f)
        L = matrixlayout(p)
        order = id in (1,3) ? (1:11) : id == 4 ? ex.q4 : ex.q5
        @test L.x.perm == L.y.perm == order
        @test a.xticks[][2] == reverse(a.yticks[][2]) == ex.labels[order]
        expected = Set{Tuple{Int,Int,Int}}()
        for i in 1:11,j in 1:11
            (id==4 && i<=j || id==5 && i>j) && continue
            union!(expected,[(1,j-1,11-i),(1,j,11-i),(2,11-i,j-1),(2,12-i,j-1)])
        end
        grid = first(p.context[].grid.plots)
        edges = expanded_edges(grid[1][])
        @test Set(edges) == expected && length(edges) == (id==4 ? 130 : id==5 ? 154 : 264)
        @test length(p.index_map[]) == (id in (1,3) ? 121 : id == 6 ? 110 : 55)
        if id != 6
            cb = only(filter(x -> x isa Colorbar,f.content))
            @test cb.vertical[] == (id != 4) && cb.ticks[][2][[1,end]] == ["−1.0","1.0"]
        end
        if id in (4,5)
            t = filter(x -> x isa Makie.Text,a.scene.plots)
            @test length(t) == (id==4 ? 2 : 1)
            @test t[1].text[] == ex.labels[order][(id==4 ? 2 : 1):end]
            if id==4
                @test t[2].text[] == ex.labels[order][1:10]
                @test t[2][1][] == [cellanchor(L,j+1,j,:top) for j in 1:10]
            else
                @test t[1][1][] == [cellanchor(L,i,i,:left) for i in 1:11]
            end
            Makie.update!(p;mask=Where(_->false))
            @test isempty(p.index_map[]) && expanded_edges(grid[1][]) == edges
            D = ex.correlations()
            updatedata!(p=>D; layout=MatrixLayout(D))
            updatemeta!(p;rowdata=(name=string.(1:11),))
            xlims!(a,-1,10)
            Makie.colorbuffer(f)
            @test t[1].text[] == string.((id==4 ? 2 : 1):11)
            matrixgrid!(p;gridmask=nothing)
            @test length(expanded_edges(grid[1][])) == 264
        end
        deletematrix!(p)
    end
end
