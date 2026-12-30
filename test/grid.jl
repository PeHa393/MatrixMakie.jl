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

@testset "5.2d Block coordinates and logical selection" begin
    function selected_ids(L, mask)
        m = MatrixMakie.checked_blockmask(L,mask)
        return [(b.row,b.col) for b in MatrixMakie.selected_blocks(matrixblocks(L),m)]
    end
    L = blocklayout(metacells().Dg)
    @test selected_ids(L,Diag) == [(1,1),(2,2)]
    @test selected_ids(L,Upper) == [(1,2)]
    @test selected_ids(L,Lower) == [(2,1),(3,1),(3,2)]
    @test selected_ids(L,[(3,Int8(2)),(1,1),(3,2)]) == [(3,2),(1,1)]
    @test isempty(selected_ids(L,[]))
    @test isempty(selected_ids(L,Where(_ -> false) & Where(_ -> error("unreachable"))))
    @test length(selected_ids(L,!Where(_ -> missing))) == 6
    @test_throws ArgumentError selected_ids(L,Where(_ -> 0))
    for bad in (1, (1,1), [1], [(1,)], [(1,1,1)], [(1.0,2)], [(true,2)], [(1,false)],
                [(0,1)], [(2,-1)], [(4,1)], [(1,3)], [(big(2)^80,2)], Nonzero(:value),
                Where(Nonzero(:value)), Where(_ -> true) | !Nonzero(:value))
        @test_throws ArgumentError selected_ids(L,bad)
    end
    D = MatrixData(ones(3,3))
    @test selected_ids(MatrixLayout(D),Where(b -> isnothing(b.rowgroup))) == [(1,1)]
    g = [:A,:B,:A]
    M = MatrixLayout(D;rowgroups=g,colgroups=g)
    same = Where(b -> b.rowgroup == b.colgroup)
    @test selected_ids(M,Diag) == [(1,1),(2,2),(3,3)]
    @test selected_ids(M,same) == [(1,1),(3,1),(2,2),(1,3),(3,3)]
    @test selected_ids(M,Upper & same) == [(1,3)]
end

@testset "5.2e Exact block edges, shared sides and gaps" begin
    L = MatrixLayout(MatrixData(ones(2,2));rowgroups=1:2,colgroups=1:2)
    lines(L,m) = MatrixMakie.block_segments(L,MatrixMakie.checked_blockmask(L,m))
    tl = [(1,0,1),(1,1,1),(2,1,0),(2,2,0)]
    tr = [(1,1,1),(1,2,1),(2,1,1),(2,2,1)]
    br = [(1,1,0),(1,2,0),(2,0,1),(2,1,1)]
    bl = [(1,0,0),(1,1,0),(2,0,0),(2,1,0)]
    for (m,expected) in (([],[]), ([(1,1)],tl), ([(1,2),(1,1),(1,1)],union(tl,tr)),
                         (Diag,union(tl,br)), (Where(_->true),union(tl,tr,bl,br)),
                         (nothing,union(tl,tr,bl,br)))
        @test sort(expanded_edges(lines(L,m))) == sort(expected)
    end
    function segments(points)
        return sort([(Tuple(points[k]),Tuple(points[k+1])) for k in 1:2:length(points)])
    end
    box(x,X,y,Y) = [((x,y),(x,Y)),((X,y),(X,Y)),((x,y),(X,y)),((x,Y),(X,Y))]
    for gap in (0.5,eps(1.0))
        M = MatrixLayout(MatrixData(ones(1,2));colgroups=1:2,colgap=gap)
        @test segments(lines(M,[(1,1),(1,2)])) == sort([box(0,1,0,1);box(1+gap,2+gap,0,1)])
    end
    skip = MatrixLayout(MatrixData(ones(1,3));colgroups=1:3)
    @test segments(lines(skip,[(1,3),(1,1)])) == sort([box(0,1,0,1);box(2,3,0,1)])
    weighted = blocklayout(metacells().Dg;rowgap=[0.25,0.75])
    @test segments(lines(weighted,Diag)) == sort([box(0,3,4,5);box(3.5,5.5,2.75,3.75)])
    _,M,_,_ = clustered_example()
    edges = expanded_edges(lines(M,Diag))
    @test length(edges) == 44
    @test segments(lines(M,Diag)) == sort([((0,6),(0,11)),((5,0),(5,11)),((11,0),(11,6)),
                                           ((0,11),(5,11)),((0,6),(11,6)),((5,0),(11,0))])
end

@testset "5.2f Shared block selection, redraws and cleanup" begin
    D,L,Ds,Ls = clustered_example()
    f = Figure()
    ax = Axis(f[1,1])
    control = lines!(ax,[0,1],[0,0])
    baseline = subscriptions(ax)
    for immediate in (true,false)
        @test_throws ArgumentError matrixplot!(ax,D;layout=L,blockmask=[(3,1)])
        @test_throws ArgumentError matrixplot!(ax,D;blockmask=Diag | Nonzero(:value))
        @test_throws "Bool or missing" matrixplot!(ax,D;blockvisible=true,blockmask=Where(_ -> 1))
        @test ax.scene.plots == [control] && subscriptions(ax) == baseline
        p = matrixplot!(ax,D;layout=L,gridvisible=immediate,blockvisible=immediate,blockmask=Diag)
        ctx = p.context[]
        calls = Ref(0)
        q = matrixplot!(p;glyph=Bubble(),mask=!Diag,encode=(size=c -> (calls[]+=1; 0.5),))
        h = matrixplot!(p,Ds.value;visible=false)
        @test_throws ArgumentError matrixplot!(q;blockmask=nothing)
        if !immediate
            @test isempty(ctx.grid.plots) && !haskey(ctx.graph,:blockpoints)
            old = ctx.grid.options
            @test_throws "Bool or missing" matrixgrid!(q;blockvisible=true,blockmask=Where(_ -> 1))
            @test isempty(ctx.grid.plots) && !haskey(ctx.graph,:blockmask)
            @test ctx.grid.options === old && ax.xgridvisible[] && ax.ygridvisible[]
            matrixgrid!(h;gridvisible=true,blockvisible=true)
        end
        grid,block = ctx.grid.plots
        @test ax.scene.plots == [control,p,grid,block,q,h]
        @test !block.inspectable[] && !block.xautolimits[] && !block.yautolimits[]
        @test length(expanded_edges(block[1][])) == 44
        @test length(q.index_map[]) == 110
        before = (grid[1][],q.index_map[],q.rules[],q.batches[],calls[],ax.finallimits[])
        @test_throws "Bool or missing" matrixgrid!(h;blockmask=Where(_ -> 1))
        list = [(1,2)]
        matrixgrid!(q;blockmask=list)
        list[1] = (2,1)
        @test ctx.grid.options.blockmask == [(1,2)]
        @test extrema(first,block[1][]) == (5,11) && extrema(last,block[1][]) == (6,11)
        visits, row = Ref(0), Ref(2)
        m = Where(b -> (visits[]+=1; b.row == row[]))
        matrixgrid!(h;blockmask=m)
        @test extrema(last,block[1][]) == (0,6) && visits[] == 4
        matrixgrid!(p;gridvisible=false,blockvisible=false,blockcolor=:red,blockwidth=3)
        matrixgrid!(p;blockvisible=true,gridvisible=true)
        @test visits[] == 4 && ctx.grid.plots == [grid,block]
        row[] = 1
        matrixgrid!(p;blockmask=m)
        @test extrema(last,block[1][]) == (6,11) && visits[] == 8
        @test block.color[] == Makie.to_color(:red) && block.linewidth[] == 3
        @test before === (grid[1][],q.index_map[],q.rules[],q.batches[],calls[],ax.finallimits[])
        @test cellat(q,cellcenter(p,1,6)).value == D.value[11,7]
        matrixgrid!(q;gridmask=Diag)
        Makie.update!(q;mask=Upper)
        @test visits[] == 8 && length(q.index_map[]) == 55 && grid[1][] != first(before)
        matrixgrid!(h;blockmask=[])
        @test isempty(block[1][]) && block.visible[]
        matrixgrid!(p;blockmask=nothing)
        @test block[1][] == MatrixMakie.grid_segments(L,true)
        Makie.update!(p;visible=false)
        @test block.visible[]
        matrixvisible!(h,false)
        @test !block.visible[] && !grid.visible[]
        matrixvisible!(p,true)
        delete!(ax,p)
        for fun in (rowblocks,colblocks,matrixblocks)
            @test_throws ArgumentError fun(p)
        end
        @test size(matrixblocks(h)) == (2,2) && rowblocks(q)[1].indices == 1:5
        matrixgrid!(h;blockmask=Diag)
        @test length(expanded_edges(block[1][])) == 44
        other = matrixplot!(ax,ones(2,2);blockvisible=true)
        deletematrix!(q)
        @test isempty(ctx.grid.plots) && !ax.xgridvisible[] && other in ax.scene.plots
        delete!(ax,other)
        @test ax.xgridvisible[] && ax.ygridvisible[] && ax.scene.plots == [control]
        @test subscriptions(ax) == baseline
    end
end

@testset "5.2g Candidate block indices and layout snapshots" begin
    (;Dg,rows) = metacells()
    L = blocklayout(Dg;rowgap=0)
    f,ax,p = matrixplot(Dg;layout=L,matrixticks=false,blockmask=[(3,1)],blockvisible=true)
    B = matrixblocks(p)
    ctx = p.context[]
    block = last(ctx.grid.plots)
    notices = zeros(Int,4)
    for (i,node) in enumerate((p.binding,p.metadata,p.geometry,ctx.graph.blockpoints))
        on(_ -> notices[i]+=1,node)
    end
    state() = (ctx.grid.options,p.binding[],p.metadata[],matrixlayout(p),block[1][])
    before = state()
    @test_throws ArgumentError matrixgrid!(p;blockmask=[(1,1)],blockwidth=-1)
    @test_throws ArgumentError matrixgrid!(p;blockmask=[(4,1)],blockcolor=:red)
    @test_throws ArgumentError matrixgrid!(p;gridmask=Where(_ -> true),blockvisible=false)
    @test_throws ArgumentError updatemeta!(p;rowdata=(group=fill(:A,3),))
    @test_throws ArgumentError updatedata!(p=>Dg;layout=MatrixLayout(Dg))
    @test state() === before && all(iszero,notices)
    matrixgrid!(p;blockmask=Diag)
    g = fill(:A,3)
    updatemeta!(p;rowdata=(group=g,))
    @test size(matrixblocks(p)) == (1,2) && size(B) == (3,2)
    @test B[2,1].rowgroup == :B && rowblocks(p)[1].indices == 1:3
    @test extrema(last,block[1][]) == (0,4)
    g[1] = :B
    notifymeta!(p;rowdata=(:group,))
    @test size(matrixblocks(p)) == (3,2)
    @test block[1][] == MatrixMakie.block_segments(L,Diag)
    L2 = blocklayout(Dg;rowgroups=rows.group,rowperm=[1,2,3],rowgap=0)
    updatedata!(p=>Dg;layout=L2)
    updatemeta!(p;rowdata=(group=fill(:A,3),),rowweights=:area)
    @test size(matrixblocks(p)) == (2,2) && rowblocks(p)[2].width == 4
    @test B[1,1].originalrows == [3] && matrixblocks(p)[1,1].originalrows == [1]
    @test block[1][] == MatrixMakie.block_segments(matrixlayout(p),Diag)
    deletematrix!(p)

    D = MatrixData(ones(2,2))
    t = matrixplot!(ax,D;layout=MatrixLayout(D;rowgroups=1:2),blockmask=[(2,1)])
    old = t.binding[]
    @test_throws ArgumentError updatedata!(t=>ones(1,1);layout=MatrixLayout(MatrixData(ones(1,1))))
    @test t.binding[] === old && isempty(t.context[].grid.plots)
    matrixgrid!(t;blockmask=nothing)
    updatedata!(t=>ones(1,1);layout=MatrixLayout(MatrixData(ones(1,1))))
    @test size(matrixblocks(t)) == (1,1)
    deletematrix!(t)
end
