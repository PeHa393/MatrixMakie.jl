module Phase7
using Test, MatrixMakie, SparseArrays, CairoMakie
const MM = MatrixMakie
const S = sparse([1,2,1,2],[1,1,2,2],[2,5,10,0],2,3)
const T = dropzeros!(copy(S))
const nz = Nonzero(:value)
bounds(p) = MM.domain(p.rules[].color.prepared)

@testset "7.3a Visible intervals versus exhaustive overlap" begin
    D = MatrixData(S;rowweights=[2,1],colweights=[1,2,1])
    for order in (1:3,[2,3,1]), gap in (0,0.5)
        L = MatrixLayout(D;colperm=order,colgroups=[:a,:b,:b],colgap=gap)
        for (axis,rev) in ((L.x,false),(L.y,true))
            @test (@inferred MM.visible_intervals(axis,-1.,10.,rev)) == 1:length(axis.perm)
            edges = [axis.lo;axis.hi]
            points = [-1.;edges;prevfloat.(edges);nextfloat.(edges);0.2;0.8;0.9;1.1;1.4;1.6;9.]
            for lo in points, hi in points
                expected = findall(i->max(lo,axis.lo[i])<min(hi,axis.hi[i]),eachindex(axis.lo))
                @test MM.visible_intervals(axis,lo,hi,rev) == expected
            end
        end
    end
end

@testset "7.2a Nonzero candidates in display order" begin
    for A in (S,T,Matrix(S)), B in (sparse([1 0 2;0 0 0]), [1 0 2;0 0 0])
        D = MatrixData(value=A,other=B)
        L = MatrixLayout(D; rowperm=[2,1], colperm=[3,1,2])
        function ids(mask)
            result = MM.encode_cells(Bubble(),D.matrices,D.metadata,L,mask,(;))
            [MM.original_index(L,Tuple(pos)...) for pos in result.cells]
        end
        alt = Nonzero(:other)
        @test ids(nz) == ids(Where(c->!iszero(c.value))) == [2,1,3]
        @test ids(Upper & nz) == ids(nz & Upper) == [2,3]
        @test ids(nz | Upper) == [2,1,4,3]
        @test ids(!nz) == [6,5,4]
        @test ids(nz | alt) == ids(alt | nz) == [5,2,1,3]
        @test ids(nz & alt) == [1]
        @test ids((nz | Diag) & !alt) == [6,2,3]
        @test ids(nz & Where(_->missing)) == []
        @test ids(nz & Where(c->iszero(c.value) ? error("short circuit") : true)) == [2,1,3]
        @test ids(Where(_->true) | nz) == [6,5,2,1,4,3]
        @test_throws ArgumentError ids(Diag & Nonzero(:unknown))
    end
    _,_,p = matrixplot([0.0 -0.0 NaN Inf -Inf missing 2.0]; mask=nz, glyph=Bubble(),
                        encode=c->(c.value==2 || error("unselected"); (;)))
    @test p.index_map[] == [7]
    @test_throws "Nonzero requires numeric" matrixplot!(p,fill("x",1,7); glyph=Bubble(),mask=nz)
    @test_throws ArgumentError matrixgrid!(p; gridmask=nz)
    deletematrix!(p)
    @test nnz(S)==4 && nnz(T)==3
    # The sparse iterator must handle empty slices and non-native CSC index sizes.
    M = SparseMatrixCSC{Float64,Int32}(sparse([0. 1.; NaN 0.; Inf 2.; 3. -0.]))
    D = MatrixData(M)
    for perm in (Makie.automatic,[4,2,3,1]), rows in (1:1,2:3,3:4,1:4)
        L = MatrixLayout(D;rowperm=perm)
        pos = MM.encode_cells(Bubble(),D.matrices,D.metadata,L,nz,(;),rows,1:2).cells
        @test pos == [CartesianIndex(r,j) for j in 1:2 for r in rows
                     if isfinite(M[L.y.perm[r],j]) && !iszero(M[L.y.perm[r],j])]
    end
end

@testset "7.2b Sparse global and grouped extrema" begin
    for A in (S,T,sparse([NaN 4 3; 1 2 5]),spzeros(2,3),sparse([1 2 3;4 5 6])),
        scope in (:all,:stored,:nonzero), by in (:global,:row,:col,:rowgroup,:colgroup)
        D = MatrixData(A)
        L = MatrixLayout(D;rowperm=[2,1],colperm=[3,1,2],rowgroups=[:x,:x],colgroups=[:a,:b,:a])
        seen = Float64[]
        src = Source(:value,x->(push!(seen,x);x+1);scope)
        scale = Scale(;by)
        b = MM.DataBinding(0,D.matrices,(value=0,))
        stats = Dict{Any,Tuple}()
        MM.add_extrema!(stats,scale,src,b,MM.MetadataState(D),L)
        truth = Dict{Any,Vector{Float64}}()
        for j in 1:3, i in 1:2
            key = by===:row ? i : by===:col ? j : by===:rowgroup ? :x :
                  by===:colgroup ? (j==2 ? :b : :a) : nothing
            v = get!(truth,key,Float64[])
            scope !== :all && !(i in rowvals(A)[nzrange(A,j)]) && continue
            x = A[i,j]
            isfinite(x) && !(scope===:nonzero && iszero(x)) && push!(v,x+1)
        end
        @test stats == Dict(k=>(isempty(v) ? () : extrema(v)) for (k,v) in truth)
        @test length(seen) <= nnz(A) + (scope===:all ? length(truth) : 0)
    end
    fixed = Scale(domain=(1,2),share=:s)
    _,_,p = matrixplot(S;mask=Where(_->false),encode=(color=Source(:value,error)=>fixed,))
    @test bounds(p) == (1,2)
    deletematrix!(p)
    @test_throws DomainError matrixplot(T;glyph=Bubble(),mask=nz,encode=(color=:value=>Scale(log10;share=:s),))
end

@testset "7.2c Storage changes, independent bindings and empty domains" begin
    A = copy(S)
    rule(scope) = (color=Source(:value;scope)=>Scale(share=:test),)
    f,a,p = matrixplot(A; glyph=Bubble(),mask=nz,encode=rule(:stored))
    cb = matrixlegend(f[1,2],p)
    q = matrixplot!(p,copy(T);glyph=Bubble(),mask=nz,encode=rule(:nonzero),visible=false)
    allcells = matrixplot!(p;glyph=Bubble(),encode=(color=Source(:value;scope=:nonzero)=>identity,))
    @test length(allcells.index_map[])==6 && bounds(allcells)==(2,10)
    for (rev,B) in enumerate((T,A,copy(S)))
        updatedata!(p,B)
        @test p.binding[].versions.value==rev && q.binding[].revision==0
        @test p.index_map[]==[1,2,3] && isempty(q.index_map[])
        @test bounds(p)==bounds(q)==(B===T ? (2,10) : (0,10))
        @test first(p.marker_colors[]) == (B===T ? 0 : 0.2)
        @test parse(Float64,first(last(cb.ticks[])))==bounds(p)[1]
    end
    dropzeros!(p.binding[].data.value)
    notifydata!(p,:value)
    @test bounds(p)==bounds(q)==(2,10)
    before = p.binding[]
    @test_throws DimensionMismatch updatedata!(p,ones(3,4))
    @test p.binding[]===before && p.index_map[]==[1,2,3]
    updatedata!(q,2T)
    @test bounds(p)==(2,20)
    delete!(a,q)
    @test bounds(p)==(2,10)
    deletematrix!(p)

    A = sparse([2],[2],[0],2,3)
    f,a,p = matrixplot(A;glyph=Bubble(),mask=Where(c->c.i==c.j==2),
                       encode=(color=Source(:value;scope=:stored)=>identity,))
    @test p.index_map[]==[4]
    updatedata!(p,dropzeros!(copy(A)))
    @test isempty(p.index_map[]) && isnothing(bounds(p))
    updatedata!(p,A)
    @test p.index_map[]==[4]
    deletematrix!(p)

    B = copy(T)
    f,a,p = matrixplot((value=S,other=B);glyph=Bubble(),mask=Nonzero(:other))
    initial = p.channels[]
    notifydata!(p,:value)
    @test p.channels[] === initial
    B[1,1] = 0
    B[2,3] = 8
    notifydata!(p,:other)
    @test p.index_map[]==[2,3,6]
    updatemeta!(p;rownames=["a","b"])
    D = MatrixData(value=S,other=B)
    updatedata!(p=>D;layout=MatrixLayout(D;rowperm=[2,1],colperm=[3,1,2]))
    @test p.index_map[]==[6,2,3]
    deletematrix!(p)
end

include("../examples/correlation.jl")
include("../examples/phase7_viewport.jl")

@testset "7.3b Cold pan, cache invalidation and fallback" begin
    f,a,p,bar = viewport7(; limits=e1frames.a)
    img() = copy(Makie.colorbuffer(f;px_per_unit=1))
    img()
    rules = p.rules[]
    @test bounds(p)==(-0.87,1)
    @test p.channels[].work.resident==25
    for (frame,calls,hits) in ((:b,10,15),(:a,0,25))
        Makie.limits!(a,e1frames[frame]...)
        img()
        w = p.channels[].work
        println(frame," ",w)
        @test (w.calls,w.hits,w.resident) == (calls,hits,35)
        @test p.rules[] === rules
    end
    current = p.channels[]
    Makie.update!(p;colormap=:plasma)
    Makie.resize!(f,880,610)
    img()
    @test p.channels[] === current
    R = copy(p.binding[].data.value)
    R[1,6] = NaN
    updatedata!(p,R)
    @test p.channels[].work.resident == 25
    Makie.limits!(a,e1frames.b...)
    img()
    @test 56 ∉ p.index_map[] && p.channels[].work.calls==10
    R[1,6] = 0.25
    notifydata!(p,:value)
    @test p.encoded[].sizes[findfirst(==(56),p.index_map[])] ≈ 0.4
    exact = img()
    Makie.update!(p.attributes;allow_culling=false)
    @test length(p.index_map[]) == 121 && img()==exact
    Makie.update!(p.attributes;allow_culling=true)
    a.xreversed = a.yreversed = true
    @test length(p.index_map[])==25
    a.xreversed = a.yreversed = false
    Makie.limits!(a,15,20,6,11)
    @test isempty(p.index_map[]) && isempty(only(p.batch_indices[]))
    @test Makie.widths(Makie.data_limits(p))[1:2] == [11,11]
    @test cellat(p,0.5,10.5).value==1
    Makie.limits!(a,e1frames.b...)
    @test length(p.index_map[])==25 && p.channels[].work.calls==0
    calls = Ref(0)
    q = matrixplot!(p;glyph=Bubble(),encode=(size=c->(calls[]+=1;0.4),))
    Makie.limits!(a,e1frames.a...)
    @test length(q.index_map[])==calls[]==121
    @test MM.bubble_window(p.geometry[],a.finallimits[],Vec2d(0,1),nothing,p.rules[],p.glyph_style[]) == (1:0,1:0)
    old = p.context[].graph
    previous = length(old.axis_limits.parent.dependents)
    for _ in 1:3
        r = matrixplot!(p;glyph=Bubble(),encode=(size=0.8cs+3px,strokewidth=2))
        @test length(r.index_map[])==25
        delete!(a,r)
        @test length(old.axis_limits.parent.dependents)==previous
    end
    deletematrix!(p)
end
end
