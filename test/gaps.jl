include("gap_fixture.jl")

function same_gap_geometry(L, ref)
    for (a,b) in ((L.x,ref.x),(L.y,ref.y)), k in
        (:groups,:blocks,:perm,:lo,:hi,:centers,:widths,:limits,:uniform)
        @test getproperty(a,k) == getproperty(b,k)
    end
end

@testset "Gaps 1. Boundary rules in display order" begin
    D, order, ref = gap_fixture()
    calls = []
    function rule(e)
        a,b = e.before,e.after
        @test a.index == e.index && b.index == e.index + 1
        @test last(a.indices) + 1 == first(b.indices) && !hasproperty(a,:lo)
        push!(calls,(e.axis,e.index,a.originalindices,b.originalindices))
        a.group == :X && return 0.5
        return (a.group,b.group) == (:A,:B) ? 0.25 : 0.75
    end
    L = MatrixLayout(D;order...,rowgap=rule,colgap=rule)
    same_gap_geometry(L,ref)
    @test calls == [(:col,1,[2,4],[1,3]),(:row,1,[3],[1]),(:row,2,[1],[2])]
    empty!(calls)
    T = MatrixData(permutedims(D.value);rowdata=D.coldata,coldata=D.rowdata,
                   rowweights=D.colweights,colweights=D.rowweights)
    tr = (;rowperm=order.colperm,colperm=order.rowperm,rowgroups=:group,colgroups=:group)
    same_gap_geometry(MatrixLayout(T;tr...,rowgap=rule,colgap=rule),
                      MatrixLayout(T;tr...,rowgap=[0.5],colgap=[0.25,0.75]))
    @test calls == [(:col,1,[3],[1]),(:col,2,[1],[2]),(:row,1,[2,4],[1,3])]
    for (groups,w) in (([:A,:B,:C],0.25), ([:A,:C,:B],0.75))
        @test first(MatrixLayout(D;rowgroups=groups,rowgap=rule).y.gap) == w
    end
    @test MatrixLayout(D;order...,rowgap=e -> e.data.area[first(e.after.originalindices)]/4).y.gap == [0.5,0.25]
    @test MatrixLayout(D;order...,rowgap=e -> e.index/2).y.gap == [0.5,1]
    never(_) = error("no internal boundary")
    for dims in ((1,1),(1,3),(3,1),(3,3))
        M = MatrixData(ones(dims))
        single = MatrixLayout(M;rowgroups=ones(dims[1]),rowgap=never,colgap=never)
        @test single.x.uniform && single.y.uniform
    end
    M = MatrixData(ones(4,4))
    @test MatrixLayout(M;rowgroups=1:4,rowgap=_ -> 0).y.uniform
    @test !MatrixLayout(M;rowgroups=1:4,rowgap=e -> e.index == 1 ? 1 : 0).y.uniform
    for bad in (-1,true,"x",nothing,missing,[1],NaN,Inf,big"1e500",big"1e-500")
        seen = Int[]
        f = e -> (push!(seen,e.index); e.index == 2 ? bad : 1)
        @test_throws "row gap at boundary 2" MatrixLayout(M;rowgroups=1:4,rowgap=f)
        @test seen == [1,2]
    end
    @test_throws "user failure" MatrixLayout(M;colgroups=1:4,
        colgap=e -> e.index == 2 ? error("user failure") : 1)
    @test_throws "col gap at boundary 1" MatrixLayout(M;colgroups=1:4,colgap=_ -> eps()/2)
    @test_throws "row gap at boundary 1" MatrixLayout(M;rowgroups=1:4,rowgap=_ -> eps())
    @test_throws ArgumentError MatrixLayout(M;colgroups=1:4,colgap=_ -> floatmax(Float64))
    @test MatrixLayout(M;rowgroups=1:4,rowgap=eps()/2).y.limits == (0,4)
end

@testset "Gaps 2. Strips and complementary data coordinates" begin
    D, order, L = gap_fixture()
    y,x = rowgaps(L),colgaps(L)
    @test y[1].rect == Rect2d(0,3.75,5.5,0.25)
    @test y[2].rect == Rect2d(0,2,5.5,0.75)
    @test only(x).rect == Rect2d(3,0,0.5,5)
    for (gs,bs,dim,mid) in ((y,rowblocks(L),:row,[3.875,2.375]),(x,colblocks(L),:col,[3.25]))
        @test_throws BoundsError gs[0]
        @test_throws BoundsError gs[length(gs)+1]
        for (k,g) in enumerate(gs)
            @test g.before === bs[k] && g.after === bs[k+1]
            @test (g.index,g.axis,g.level,g.center) == (k,dim,nothing,mid[k])
            @test g.width == g.hi - g.lo
        end
    end
    @test isempty(rowgaps(MatrixLayout(D)))
    for (pt,ri,ci) in (((0.5,3.75),1,0),((0.5,2),2,0),((3,4.5),0,1),
                       ((3.25,3.875),1,1),((3.25,2.5),2,1),((3.25,5),0,1),((5.5,3.875),1,0))
        hit = gapat(L,pt)
        @test hit.row === (ri == 0 ? nothing : y[ri])
        @test hit.col === (ci == 0 ? nothing : x[ci])
    end
    for pt in ((0.5,4),(0.5,2.75),(3.5,4.5),(5.5,5),(0,0),(-1,3.875),(3.25,6),(NaN,2),(3,Inf))
        @test isnothing(gapat(L,pt...))
    end
    zero = MatrixLayout(D;order...,rowgap=[0,0.75],colgap=0.5)
    @test rowgaps(zero)[1].lo == rowgaps(zero)[1].hi == 3.75
    @test isnothing(gapat(zero,0.5,3.75))
    frac = MatrixData(D.value;rowweights=[0.1,0.2,0.3],colweights=[0.3,0.1,0.1,0.3])
    F = MatrixLayout(frac;rowgroups=1:3,colgroups=1:4,rowgap=[0.1,0.3],colgap=0.1)
    rule = MatrixLayout(D;order...,rowgap=e -> (0.25,0.75)[e.index],colgap=_ -> 0.5)
    probes(a,gs) = unique([f(v) for v in [a.lo;a.hi;a.centers;[g.center for g in gs]]
                           for f in (prevfloat,identity,nextfloat)])
    linear(gs,t) = findfirst(g -> g.lo <= t < g.hi,gs)
    indexof(g) = isnothing(g) ? nothing : g.index
    for (data,M) in ((D,L),(D,zero),(D,rule),(frac,F))
        _,ax,p = matrixplot(data;layout=M,mask=Where(_ -> false))
        ys,xs = rowgaps(p),colgaps(p)
        for visible in (true,false)
            matrixvisible!(p,visible)
            for u in probes(M.x,xs), v in probes(M.y,ys)
                inside = 0 <= u <= last(M.x.limits) && 0 <= v <= last(M.y.limits)
                hit = gapat(p,Point2d(u,v))
                ij = isnothing(hit) ? (nothing,nothing) : (indexof(hit.row),indexof(hit.col))
                @test ij == (inside ? (linear(ys,v),linear(xs,u)) : (nothing,nothing))
                @test (!isnothing(cellat(p,u,v)) + !isnothing(hit)) == inside
            end
        end
        M === zero && @test cellat(p,0.5,3.75).row == 1
        delete!(ax,p)
        for f in (rowgaps,colgaps,p -> gapat(p,1,1))
            @test_throws ArgumentError f(p)
        end
        @test first(ys).rect == first(rowgaps(M)).rect
    end
end

function category_fixture()
    fields = (group= [:g1,:g3,:g5,:g1,:g1,:g2,:g4,:g6],
              region=[:A, :A, :B, :A, :A, :A, :B, :A],
              campus=[:E, :W, :E, :E, :E, :E, :W, :E],
              team=  [:u, :v, :u, :u, :u, :v, :v, :u])
    perm = [4,1,6,2,7,3,5,8]
    return fields, perm
end

@testset "Gaps 3. First changed field at each existing boundary" begin
    fields, perm = category_fixture()
    widths = [0.125,0.5,1,0.5,1,0]
    names = [:team,:campus,:region,:campus,:region,nothing]
    standard = LevelGaps(:region=>1,:campus=>0.5,:team=>0.125)
    function custom(e)
        i,j = last(e.before.originalindices), first(e.after.originalindices)
        f = e.data
        f.region[i] != f.region[j] && return 1
        f.campus[i] != f.campus[j] && return 0.5
        return f.team[i] != f.team[j] ? 0.125 : 0
    end
    for row in (true,false)
        data(f) = row ? MatrixData(ones(8,2);rowdata=f) : MatrixData(ones(2,8);coldata=f)
        layout(w,f=fields) = row ? MatrixLayout(data(f);rowgroups=:group,rowperm=perm,rowgap=w) :
                                   MatrixLayout(data(f);colgroups=:group,colperm=perm,colgap=w)
        gaps = row ? rowgaps : colgaps
        blocks = row ? rowblocks : colblocks
        hit(M,g) = row ? gapat(M,1,g.center).row : gapat(M,g.center,1).col
        ref = layout(widths)
        for w in (standard,custom,widths)
            m = layout(w)
            same_gap_geometry(m,ref)
            @test [g.rect for g in gaps(m)] == [g.rect for g in gaps(ref)]
            @test [g.level for g in gaps(m)] == (w === standard ? names : fill(nothing,6))
            @test [b.originalindices for b in blocks(m)] == [[4,1],[6],[2],[7],[3],[5],[8]]
        end
        for v in (0,0.1)
            config = LevelGaps(:region=>1,:campus=>0.5,:team=>0.125;fallback=v)
            m = layout(config)
            @test [g.width for g in gaps(m)] ≈ [0.125,0.5,1,0.5,1,v]
            @test isnothing(last(gaps(m)).level)
            v > 0 && @test hit(m,last(gaps(m))).index == 6
            f = merge(fields,(region=copy(fields.region),))
            f.region[2] = :B
            changed = layout(config,f)
            @test [g.width for g in gaps(changed)] ≈ [0.125,1,v,0.5,1,v]
            @test last((row ? changed.y : changed.x).limits) ≈ 10.625 + 2v
        end
        for (opts,w,name) in (((:campus=>0.0625,:team=>0.75),0.0625,:campus),
                              ((:campus=>0,:team=>0.75),0,:campus),
                              ((:team=>0.75,:campus=>0),0.75,:team))
            g = gaps(layout(LevelGaps(opts...;fallback=0.1)))[4]
            @test (g.width,g.level) == (w,name)
        end
        eq = LevelGaps(:region=>1,:campus=>0.5,:team=>0.5)
        f = merge(fields,(campus=copy(fields.campus),))
        f.campus[1] = :W
        for (m,level) in ((layout(eq),:team),(layout(eq,f),:campus))
            same_gap_geometry(m,layout([0.5,0.5,1,0.5,1,0]))
            g = first(gaps(m))
            @test g.level == hit(m,g).level == level
        end
        for (labels,w) in (([:A,:B,:B,:B],0), ([:A,:B,:B,:A],0), ([:A,:B,:A,:A],0.8),
                           ([1,missing,missing,2],0), ([1,NaN,NaN,2],0), ([1,-0.,0.,2],0.8))
            F = (region=labels,)
            M = MatrixData(ones(4,4);rowdata=F,coldata=F)
            cfg = LevelGaps(:region=>0.8)
            m = MatrixLayout(M;rowgroups=[1,1,2,2],colgroups=[1,1,2,2],rowgap=cfg,colgap=cfg)
            @test only(gaps(m)).width ≈ w
        end
    end
    for opts in ((),(:a=>1,:a=>0),("a"=>1,),(:a,),(:a=>1,:b=>-1))
        @test_throws ArgumentError LevelGaps(opts...)
    end
    for bad in (true,nothing,missing,-1,NaN,Inf)
        @test_throws ArgumentError LevelGaps(:region=>bad)
        @test_throws ArgumentError LevelGaps(:region=>1;fallback=bad)
    end
    D = MatrixData(ones(8,2);rowdata=fields)
    @test isempty(rowgaps(MatrixLayout(D;rowgap=standard)))
    @test_throws ArgumentError MatrixLayout(D;colgap=standard)
    @test_throws "typo" MatrixLayout(D;rowgap=LevelGaps(:region=>1,:typo=>0))
    @test_throws "typo" MatrixLayout(D;rowgroups=fields.region,rowgap=LevelGaps(:region=>1,:typo=>0))
end

function check_gap_nodes(v, strips)
    @test all(n -> length(n[]) == length(strips),v)
    for g in strips
        i = g.index
        @test (v.lo[][i],v.hi[][i],v.widths[][i],v.centers[][i]) == (g.lo,g.hi,g.width,g.center)
        @test v.rects[][i] == g.rect && v.levels[][i] === g.level
        @test v.before[][i] === g.before && v.after[][i] === g.after
    end
end

@testset "Gaps 4. Shared rules, validation and lifetime" begin
    D, order, _ = gap_fixture()
    old = MatrixLayout(D;order...,rowgap=[0.5,0.25],colgap=0.5)
    f,ax,p = matrixplot(D;layout=old,gridvisible=true,gridmask=Upper,blockvisible=true,blockmask=[(3,1)])
    q = matrixplot!(p;glyph=Bubble())
    h = matrixplot!(q,2 .* D.value;visible=false)
    legend = matrixlegend(f[1,2],q,GlyphLegend(;cells=[(3,4)]))
    ctx = p.context[]
    r,c = gapvars(p,:row),gapvars(h,:col)
    @test r === gapvars(h,:row) && c === gapvars(q,:col)
    @test_throws ArgumentError gapvars(p,:x)
    @test_throws ArgumentError matrixplot!(q;rowgap=0)
    line = hlines!(ax,r.centers;xautolimits=false,yautolimits=false)
    traces = []
    graph = Makie.ComputeGraph()
    map!(graph,collect(values(r)),:trace) do args...
        push!(traces,args)
        return length(traces)
    end
    Makie.ComputePipeline.get_observable!(graph.trace)
    function state()
        return (p.binding[],h.binding[],q.metadata[],matrixlayout(h),ctx.graph.gridpoints[],
                ctx.graph.blockpoints[],legend.entries,rowgaps(p),line.arg1[],length(traces),
                map(n -> n[],r),q.index_map[],p.rectangle_indices[],cellat(p,cellcenter(q,1,1)).value)
    end
    function unchanged(action, ex)
        prior = state()
        @test_throws ex action()
        @test state() === prior
    end
    reduce_groups() = updatemeta!(h;rowdata=(group=fill(:A,3),))
    unchanged(reduce_groups,DimensionMismatch)
    rows,cols = Int[],Int[]
    function rule(e)
        push!(rows,e.index)
        v = e.data.area[first(e.after.originalindices)]
        v === :fail && error("bad area")
        return v isa Real && !(v isa Bool) ? v/4 : v
    end
    new = MatrixLayout(D;order...,rowgap=rule,colgap=e -> (push!(cols,e.index); 0.5))
    updatedata!(p=>D;layout=new)
    @test rows == [1,2,1,2] && cols == [1,1]
    @test matrixlayout(q) === new && r.widths[] == [0.5,0.25]
    unchanged(reduce_groups,ArgumentError)
    snap = rowgaps(q)
    area = [4,1,3]
    updatemeta!(q;rowdata=(;area))
    @test r.widths[] == [1,0.25] && only(c.rects[]).widths[2] == 5.25 && snap[1].width == 0.5
    area[2] = 2
    notifymeta!(h;rowdata=(:area,))
    @test r.widths[] == [1,0.5] && cols == [1,1]
    check_gap_nodes(r,rowgaps(h))
    empty!(rows)
    updatemeta!(q;rowdata=(area=copy(area),))
    notifymeta!(p;rowdata=(:area,))
    updatemeta!(p;colweights=ones(4))
    @test first(r.rects[]).widths[1] == 4.5
    notifymeta!(q;coldata=(:group,))
    notifydata!(p)
    Makie.colorbuffer(f)
    @test rows == [1,2,1,2] && length(cols) == 4
    for bad in (-1,missing,"x",Inf,NaN,:fail)
        badD = MatrixData(3 .* D.value;rowdata=(group=D.rowdata.group,area=Any[2,bad,3]))
        unchanged(() -> updatedata!(p,badD),bad === :fail ? ErrorException : ArgumentError)
        updatemeta!(p;rowdata=(area=copy(area),))
        @test r.widths[] == [1,0.5]
    end
    mismatch = MatrixData(D.value;D.sources...,rowdata=(group=D.rowdata.group,area=area))
    unchanged(() -> updatedata!(p=>mismatch;layout=new),ArgumentError)
    matrixgrid!(p;blockmask=Diag)
    small = MatrixData(ones(2,4);rowdata=(group=[:a,:b],area=1:2),rowweights=ones(2))
    sl = MatrixLayout(small;rowgroups=:group,rowgap=rule)
    unchanged(() -> updatedata!(p=>small;layout=sl),DimensionMismatch)
    unchanged(() -> updatedata!(p=>small,h=>small.value;layout=sl),BoundsError)
    reduce_groups()
    @test isempty(r.lo[]) && eltype(r.rects[]) === Rect2d
    @test eltype(r.levels[]) === Union{Nothing,Symbol} && length(c.lo[]) == 1
    check_gap_nodes(c,colgaps(q))
    delete!(ax,p)
    @test_throws ArgumentError gapvars(p,:row)
    updatemeta!(h;rowdata=(group=D.rowdata.group,))
    check_gap_nodes(r,rowgaps(q))
    @test length(rowgaps(h)) == 2 && !isempty(traces)
    for (lo,hi,mid,width,rects,a,b,levels) in traces
        @test allequal(length.((lo,hi,mid,width,rects,a,b,levels)))
        @test lo == getproperty.(b,:hi) && hi == getproperty.(a,:lo) && mid == lo .+ width ./ 2
    end
    @test 0 in [length(t[1]) for t in traces]
    @test ctx.graph.gridpoints[] == MatrixMakie.grid_segments(matrixlayout(q),false,Upper)
    oldcenters = r.centers[]
    deletematrix!(q)
    @test isempty(ctx.variables) && line.arg1[] == oldcenters
    fresh = matrixplot!(ax,D)
    @test gapvars(fresh,:row).centers !== r.centers && line.arg1[] == oldcenters
    deletematrix!(fresh)
end

@testset "Gaps 5. Metadata dependencies, equal widths and scales" begin
    fields, perm = category_fixture()
    fields = merge(fields,(other=ones(8),))
    equal = LevelGaps(:region=>1,:campus=>0.5,:team=>0.5)
    standard = LevelGaps(:region=>1,:campus=>0.5,:team=>0.125)
    A = reshape(1:64,8,8)
    D = MatrixData(A;rowdata=fields,coldata=fields)
    layout(data,w) = MatrixLayout(data;rowperm=perm,colperm=perm,rowgroups=:group,
                                  colgroups=:group,rowgap=w,colgap=w)
    L = layout(D,equal)
    for (dim,field,strips) in ((:row,:rowdata,rowgaps),(:col,:coldata,colgaps))
        side = dim == :row ? :y : :x
        old = strips(L)
        campus = copy(fields.campus)
        campus[1] = :W
        replacement = merge(fields,(;campus))
        wrong = MatrixData(A; D.sources..., field=>replacement)
        f = Figure()
        ax = Axis(f[1,1])
        initial = (copy(ax.scene.plots),ax.xticks[],ax.yticks[],ax.xgridvisible[])
        @test_throws "$dim gap level at boundary 1" matrixplot!(ax,wrong;layout=L,gridvisible=true)
        @test (ax.scene.plots,ax.xticks[],ax.yticks[],ax.xgridvisible[]) == initial
        by = dim == :row ? :rowgroup : :colgroup
        encode = (color=:value=>Scale(;by,share=:g),)
        p = matrixplot!(ax,D;layout=L,glyph=Bubble(),encode)
        q = matrixplot!(p,A .+ 64;glyph=Bubble(),encode)
        testregion(c) = (dim == :row ? c.rowdata : c.coldata).region == :B
        h = matrixplot!(p;mask=Where(testregion),glyph=Bubble(),
                        encode=(size=c -> testregion(c) ? 0.8 : 0.4,))
        v = gapvars(p,dim)
        viewaxis = axisvars(q,dim)
        shared = p.shared[]
        ids,colors = copy(p.index_map[]),copy(q.marker_colors[])
        for (key,s) in p.rules[].color.prepared.groups
            subset = fields.group .== key
            vals = dim == :row ? A[subset,:] : A[:,subset]
            @test MatrixMakie.domain(s) == (minimum(vals),maximum(vals)+64)
        end
        updatemeta!(p;field=>(other=zeros(8),))
        @test matrixlayout(q) === L
        @test_throws ArgumentError updatedata!(p=>wrong;layout=L)
        @test matrixlayout(q) === L && v.levels[][1] == :team
        for notify in (false,true)
            current = copy(fields.campus)
            updatemeta!(q;field=>(campus=current,))
            if notify
                current[1] = :W
                notifymeta!(q;field=>(:campus,))
            else
                updatemeta!(p;field=>(;campus))
            end
            @test first(old).level == :team && v.levels[][1] == :campus
            @test v.rects[] == [g.rect for g in old] && length(viewaxis.centers[]) == 8
            hit = dim === :row ? gapat(p,1,old[1].center) : gapat(p,old[1].center,1)
            @test hit[dim].level === :campus
            check_gap_nodes(v,strips(h))
        end
        @test p.shared[] === shared && p.index_map[] == ids && q.marker_colors[] == colors
        updatedata!(p=>D;layout=layout(D,standard))
        team = copy(fields.team)
        updatemeta!(p;field=>(;team))
        team[1] = :v
        notifymeta!(q;field=>(:team,))
        @test iszero(v.widths[][1]) && isnothing(v.levels[][1])
        updatemeta!(p;field=>(team=fields.team,))
        for (i,w) in ((4,[0.125,0.5,1,0.5,1,0]),(1,[1,0.5,1,0.5,1,0]),(2,[0.125,1,0,0.5,1,0]))
            region = copy(fields.region)
            region[i] = :B
            updatemeta!(h;field=>(;region))
            @test v.widths[] == w && viewaxis.perm[] == perm
            @test length(h.index_map[]) == 24 && all(x -> x ≈ 0.8f0,h.encoded[].sizes)
            @test p.index_map[] == ids && q.marker_colors[] == colors
            axis = getproperty(matrixlayout(q),side)
            @test axis.blocks == [1:2,3:3,4:4,5:5,6:6,7:7,8:8]
            @test axis.centers == getproperty(layout(D,w),side).centers
        end
        widths = v.widths[]
        updatedata!(p=>D;layout=layout(D,widths))
        @test all(isnothing,v.levels[]) && v.widths[] == widths
        deletematrix!(p)
    end
end

@testset "Gaps 6. Reorder, resize and external state" begin
    data(n) = MatrixData(ones(n,n);rowdata=(id=1:n,other=zeros(n)),coldata=(id=1:n,))
    D = data(3)
    calls = Int[]
    offset = Ref(0.0)
    rule = e -> (push!(calls,e.index); offset[] + 0.5)
    L = MatrixLayout(D;rowgroups=:id,rowgap=rule,colgroups=:id,colgap=rule)
    f,ax,p = matrixplot(D;layout=L)
    h = matrixplot!(p,D.value;visible=false)
    r,c = gapvars(p,:row),gapvars(h,:col)
    empty!(calls)
    updatemeta!(p;rowdata=(other=ones(3),))
    @test calls == [1,2]
    updatemeta!(p;rowweights=fill(2,3))
    @test first(c.rects[]).widths[2] == 7 && calls == [1,2,1,2]
    offset[] = 0.25
    notifydata!(p)
    @test r.widths[] == [0.5,0.5] && rowgaps(h)[1].width == 0.5 && calls == [1,2,1,2]
    updatemeta!(p;rowweights=ones(3))
    reversed = MatrixLayout(D;rowperm=3:-1:1,colperm=3:-1:1,rowgroups=:id,rowgap=rule,
                             colgroups=:id,colgap=rule)
    updatedata!(p=>D;layout=reversed)
    @test r.widths[] == [0.75,0.75] && c.before[][1].originalindices == [3]
    updatemeta!(p;rowdata=(id=[:x,:y,:z],))
    @test r.before[][1].group == :z && r.after[][1].group == :y
    @test isempty(MatrixMakie.visible_intervals(reversed.x,1.1,1.6,false))
    @test isempty(MatrixMakie.visible_intervals(reversed.y,1.1,1.6,true))
    B = MatrixData(ones(4,4);rowdata=(id=1:4,other=zeros(4)),coldata=(id=1:4,),rowweights=ones(4))
    M = MatrixLayout(B;rowgroups=:id,rowgap=rule,colgroups=:id,colgap=0)
    updatedata!(p=>B,h=>B.value;layout=M)
    check_gap_nodes(r,rowgaps(M))
    check_gap_nodes(c,colgaps(M))
    @test length(c.levels[]) == 3 && all(iszero,c.widths[])
    deletematrix!(h)
end
