function check_projection(a,b,L,k)
    x,y = a.scene.viewport[],b.scene.viewport[]
    @test x.origin[k] == y.origin[k] && Makie.widths(x)[k] == Makie.widths(y)[k]
    @test minimum(a.finallimits[])[k] == minimum(b.finallimits[])[k]
    @test maximum(a.finallimits[])[k] == maximum(b.finallimits[])[k]
    axis = k == 1 ? L.x : L.y
    project(ax,u) = Makie.project(ax.scene,Point2d(u,u))[k] + ax.scene.viewport[].origin[k]
    errors = [abs(project(a,u)-project(b,u)) for u in [axis.centers;axis.lo;axis.hi]]
    @test maximum(errors) < 0.001
    return maximum(errors)
end

@testset "5.3a Synchronized geometry, metadata and statistics" begin
    (;Dg,L,A) = metacells()
    fig = Figure()
    ax = Axis(fig[2,2])
    p = matrixplot!(ax,Dg;layout=L)
    q = matrixplot!(p)
    h = matrixplot!(p,2A)
    x,y = axisvars(p,:col),axisvars(p,:row)
    for (a,side) in ((x,L.x),(y,L.y)), field in (:centers,:widths,:lo,:hi,:perm,:blocks,:limits)
        @test a[field][] == getproperty(side,field)
    end
    @test_throws ArgumentError axisvars(p,:bad)
    @test_throws ArgumentError axismeta(y,:bad)
    @test_throws ArgumentError axisstat(sum,x,:bad)
    calls = Ref(0)
    stat = axisstat(v -> (calls[]+=1; sum(v)),x,:value)
    @test stat[] == [15,33,6,24] && calls[] == 4
    Makie.update!(p.context[].graph;geometry=MatrixLayout(Dg))
    @test stat[] == [6,15,24,33] && calls[] == 4
    Makie.update!(p.context[].graph;geometry=L)
    @test stat[] == [15,33,6,24] && calls[] == 4
    @test axisstat(sum,y,:value)[] == [30,22,26]
    @test axismeta(x,:group)[] == [:X,:X,:Y,:Y] && axismeta(y,:group)[] == [:A,:B,:A]
    @test axisstat(sum,x,:group)[] == stat[] .+ 300
    @test axisstat(sum,axisvars(h,:col),:value)[] == 2stat[]
    colors = axismeta(v -> v == :A ? :red : :blue,y,:group)
    top = Axis(fig[1,2])
    left = Axis(fig[2,1])
    b = barplot!(top,x.centers,stat;width=x.widths,gap=0.1)
    s = hspan!(left,y.lo,y.hi;color=colors)
    traces = [NTuple{3,Int}[],NTuple{3,Int}[]]
    for (plot,log,attr) in ((b,traces[1],:width),(s,traces[2],:color))
        map!(plot,[:arg1,:arg2,attr],:lengths) do args...
            dims = length.(args)
            push!(log,dims)
            dims
        end
        Makie.ComputePipeline.get_observable!(plot.lengths)
    end
    @test last.(traces) == [(4,4,4),(3,3,3)]
    notifydata!(p,:group)
    updatemeta!(p;rowdata=(group=[:B,:B,:A],),rowweights=:area)
    Makie.update!(p;mask=Upper)
    Makie.resize!(fig,720,480)
    Makie.colorbuffer(fig)
    @test calls[] == 4
    updatedata!(p;value=copy(A))
    @test stat[] == [15,33,6,24] && calls[] == 8
    delete!(ax,p)
    @test_throws ArgumentError axisvars(p,:col)
    notifydata!(q,:value)
    @test stat[] == [15,33,6,24] && calls[] == 12
    M = reshape(1:15,5,3)
    D = MatrixData((value=M,group=M,rowdata=M);rowdata=(name=1:5,group=fill(:A,5),importance=1:5,area=1:5),
                   coldata=(name=1:3,group=fill(:X,3)),colweights=ones(3),rowweights=:area)
    new = MatrixLayout(D;rowperm=5:-1:1,colperm=[2,3,1],rowgroups=:group)
    updatedata!(q=>D,h=>2M;layout=new)
    Makie.colorbuffer(fig)
    @test stat[] == [40,65,15] && calls[] == 15
    @test last.(traces) == [(3,3,3),(5,5,5)] && all(allequal,Iterators.flatten(traces))
    old = deepcopy(traces)
    @test_throws DimensionMismatch updatemeta!(q;rowweights=ones(3))
    @test traces == old
    delete!(ax,q)
    @test_throws ArgumentError axisstat(sum,x,:value)
    updatedata!(h,3M)
    @test calls[] == 15 && stat[] == [40,65,15]
    delete!(ax,h)
    Makie.colorbuffer(fig)
    @test b in top.scene.plots && s in left.scene.plots
end

@testset "5.3b Actual viewport, links and lifetime" begin
    fig = Figure(size=(980,400))
    main = Axis(fig[2,2]; aspect=DataAspect())
    native = Axis(fig[1,2])
    p = matrixplot!(main,ones(3,4))
    q = matrixplot!(p)
    linkxaxes!(main,native)
    xlims!(main,0.5,3)
    Makie.colorbuffer(fig)
    @test Makie.widths(main.scene.viewport[])[1] != Makie.widths(native.scene.viewport[])[1]
    before = main.finallimits[]
    active = subscriptions(main)
    @test_throws ArgumentError marginalaxis(fig[2,1],p,:row;yreversed=true)
    @test_throws ArgumentError marginalaxis(fig[2,1],p,:col;limits=(0,4,0,1))
    for _ in 1:2
        early = marginalaxis(fig[2,1],p,:row)
        delete!(early)
        @test isempty(main.yaxislinks) && subscriptions(main) == active
    end
    early = marginalaxis(fig[2,1],p,:col)
    top = marginalaxis(fig[0,2],p,:col)
    second = marginalaxis(fig[-1,2],p,:col)
    delete!(early)
    @test all(a -> !(early in a.xaxislinks),(main,native,top,second))
    right = marginalaxis(fig[2,3],p,:row)
    barplot!(top,1:4,1:4)
    @test main.finallimits[] == before
    ylims!(top,2,5)
    xlims!(top,1,3.5)
    ylims!(right,0.4,2.5)
    delete!(main,p)
    for aspect in (nothing,DataAspect()), sz in ((950,450),(510,780))
        main.aspect = aspect
        Makie.resize!(fig,sz...)
        Makie.colorbuffer(fig)
        for (a,k) in ((top,1),(second,1),(right,2))
            check_projection(main,a,matrixlayout(q),k)
        end
        @test minimum(top.finallimits[])[2] == 2 && minimum(main.finallimits[]) == Vec2d(1,0.4)
    end
    deletematrix!(q)
    @test main.xaxislinks == [native] && native.xaxislinks == [main] && isempty(main.yaxislinks)
    @test isempty(top.xaxislinks) && isempty(second.xaxislinks) && isempty(right.yaxislinks)
    xlims!(main,1.2,2.8)
    @test minimum(native.finallimits[])[1] == 1.2 && minimum(top.finallimits[])[1] == 1
end

module MarginExample
include("../examples/phase5_marginals.jl")
end
module TreeExample
include("../examples/phase5_tree.jl")
end

@testset "5.3c C5 to C10, 44 spans and 22 bars" begin
    ex = MarginExample
    t = ex.margins()
    (;f,a,p,top,col,row,right,plots) = t
    D = ex.correlations()
    means = [774,800,782,706,628,733,525,658,560,542,530] ./ 1100
    function verify()
        Makie.colorbuffer(f)
        L = matrixlayout(p)
        meta = p.metadata[].values
        for (k,ax,band,side,fields) in ((1,top,col,L.x,meta.coldata),(2,right,row,L.y,meta.rowdata))
            check_projection(a,ax,L,k)
            check_projection(a,band,L,k)
            bars = plots[k]
            @test bars in ax.scene.plots
            rects = first(bars.plots)[1][]
            @test length(rects)==11
            for (i,j) in enumerate(side.perm)
                @test Makie.widths(rects[i])[3-k] ≈ means[j] atol=1e-6
                @test Makie.widths(rects[i])[k] ≈ 0.9side.widths[i] atol=1e-6
                @test (minimum(rects[i])[k]+maximum(rects[i])[k])/2 ≈ side.centers[i] atol=1e-6
            end
            for (span,colors) in ((plots[2k+1],ex.groupcolor.(fields.group)),(plots[2k+2],ex.typecolor.(fields.datatype)))
                @test span in band.scene.plots && length(span.rects[])==11
                @test Makie.to_color.(span.color[]) == Makie.to_color.(colors[side.perm])
                @test [minimum(r)[k] for r in span.rects[]] ≈ side.lo
                @test [maximum(r)[k] for r in span.rects[]] ≈ side.hi
            end
        end
    end
    verify()
    @test cellat(p,0.5,10.5).value == -0.49
    for (rp,cp) in ((1:11,ex.q4),(1:11,1:11),(ex.q5,ex.q4))
        updatedata!(p=>D;layout=MatrixLayout(D;rowperm=rp,colperm=cp))
        verify()
    end
    D10 = ex.correlations(true)
    L = ex.gapped(D10)
    updatedata!(p=>D10;layout=L)
    @test length(L.x.blocks) == length(L.y.blocks) == 8
    @test last(L.x.limits) ≈ 19.5 && last(L.y.limits) ≈ 18.1
    verify()
    updatemeta!(p;coldata=(datatype=.!D10.coldata.datatype,))
    verify()
    updatemeta!(p;rowdata=(importance=reverse(ex.weights),))
    verify()
    bubbles = matrixplot!(p;glyph=Bubble(),encode=ex.bubble_area)
    layout,rules = matrixlayout(p),bubbles.rules[]
    for aspect in (nothing,DataAspect())
        a.aspect = aspect
        xlims!(a,1,15)
        ylims!(right,2,16)
        verify()
        xlims!(top,4,17)
        Makie.resize!(f,1020,720)
        verify()
        @test matrixlayout(p) === layout && bubbles.rules[] === rules
        scale = Makie.widths(a.scene.viewport[]) ./ Makie.widths(a.finallimits[])
        cropped = copy(Makie.colorbuffer(f))
        @test length(bubbles.index_map[]) == 72
        # Compare the linked view with all 121 bubbles and check every original diameter.
        Makie.update!(bubbles.attributes;allow_culling=false)
        @test length(bubbles.index_map[]) == length(ex.R) && Makie.colorbuffer(f) == cropped
        for (k,idx) in enumerate(bubbles.index_map[])
            i,j = Tuple(CartesianIndices(ex.R)[idx])
            d = 0.8sqrt(abs(ex.R[idx])) * min(layout.x.widths[layout.x.inverse[j]]*scale[1],
                                                layout.y.widths[layout.y.inverse[i]]*scale[2])
            @test bubbles.diameters[][k] ≈ Vec2f(d)
        end
        Makie.update!(bubbles.attributes;allow_culling=true)
    end
end

@testset "5.3d C6 fixed merges and 22 projected leaves" begin
    ex = TreeExample
    (;f,p,a,top,left,g) = ex.trees()
    D = ex.correlations(true)
    for stage in 1:4
        stage==2 && updatedata!(p=>D;layout=ex.ordered(D))
        stage==3 && updatedata!(p=>D;layout=ex.gapped(D))
        if stage==4
            xlims!(top,2,15)
            ylims!(a,1,13)
        end
        Makie.colorbuffer(f)
        L = matrixlayout(p)
        for (k,ax,side,order,steps) in ((1,top,L.x,ex.q4,g.col[]),(2,left,L.y,ex.q5,g.row[]))
            @test length(steps)==60 && side.perm==order
            @test [abs(steps[i][3-k]) for i in 2:6:60] == [1,1,1,1,1,2,2,2,3,4]
            leaves = sort([pt[k] for pt in steps if iszero(pt[3-k])];rev=k==2)
            @test leaves == side.centers
            for (i,x) in enumerate(leaves)
                c = k==1 ? cellat(p,x,L.y.centers[1]) : cellat(p,L.x.centers[1],x)
                @test (k==1 ? c.colname : c.rowname) == ex.labels[order[i]]
            end
            check_projection(a,ax,L,k)
        end
    end
end
