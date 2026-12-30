function blocklayout(D; kwargs...)
    MatrixLayout(D; rowperm=[3,1,2], colperm=[2,4,1,3], rowgroups=:group,
                 colgroups=:group, rowgap=[0.,0.], colgap=[0.5], kwargs...)
end

@testset "5.1a Ordered blocks, gaps and reuse" begin
    (; Dg, rows, cols, A, meta) = metacells()
    L = blocklayout(Dg)
    V = blocklayout(Dg; rowgroups=rows.group, colgroups=cols.group, rowgap=0, colgap=0.5)
    for (a,b) in ((L.x,V.x),(L.y,V.y)), key in (:perm,:inverse,:lo,:hi,:centers,:widths,:weights,:blocks,:groups,:limits)
        @test getproperty(a,key) == getproperty(b,key)
    end
    @test L.x.groups == [:X,:X,:Y,:Y] && L.x.blocks == [1:2,3:4]
    @test L.y.groups == [:A,:B,:A] && L.y.blocks == [1:1,2:2,3:3]
    @test L.x.lo == [0,1,3.5,5] && L.x.hi == [1,3,5,5.5] && L.x.limits == (0,5.5)
    @test L.y.lo == [3,2,0] && L.y.hi == [4,3,2] && L.y.limits == (0,4)
    @test L.x.centers == [0.5,2,4.25,5.25] && L.y.centers == [3.5,2.5,1]
    c = MatrixMakie.CellContext(Dg,L,1,3)
    @test (c.i,c.j,c.value,c.data.group) == (3,1,3,103)
    @test c.rowgroup == c.rowdata.group == :A && c.colgroup == c.coldata.group == :Y
    alt = MatrixMakie.CellContext(Dg,blocklayout(Dg; rowgroups=:area),1,3)
    @test alt.rowdata.group == :A && alt.rowgroup == 3
    d = MatrixMakie.CellContext(Dg,MatrixLayout(Dg),1,1)
    @test isnothing(d.rowgroup) && isnothing(d.colgroup)
    for bad in (-1,Inf,NaN,missing,"x")
        @test_throws ArgumentError blocklayout(Dg; colgap=[bad])
        @test_throws ArgumentError MatrixLayout(Dg; rowgap=bad)
    end
    @test_throws ArgumentError blocklayout(Dg; rowgroups=OffsetVector())
    @test_throws ArgumentError blocklayout(Dg; rowgap=OffsetVector())
    @test_throws ArgumentError blocklayout(Dg; colgroups=:area)
    @test_throws ArgumentError blocklayout(Dg; rowgap=floatmax(Float64))
    @test_throws DimensionMismatch blocklayout(Dg; rowgap=[0])
    @test_throws DimensionMismatch MatrixLayout(Dg; colgap=[0])
    @test_throws DimensionMismatch blocklayout(Dg; rowgroups=[1,2])
    for dims in ((1,3),(3,1),(1,1))
        S = MatrixLayout(MatrixData(ones(dims)); rowgroups=ones(dims[1]), rowgap=2, colgap=Int[])
        @test S.y.blocks == [1:dims[1]] && S.x.blocks == [1:dims[2]]
        @test (last(S.y.limits),last(S.x.limits)) == dims
    end
    fig = Figure()
    a,b = Axis(fig[1,1]),Axis(fig[1,2])
    @test_throws ArgumentError matrixplot!(a, MatrixData(A; meta..., rowdata=(importance=rows.importance,), rownames=1:3); layout=L)
    @test_throws ArgumentError matrixplot!(a, MatrixData(A; meta..., colweights=ones(4)); layout=L)
    @test_throws ArgumentError matrixplot!(a, MatrixData(A; meta..., rowdata=merge(rows,(group=[:A,:B,:B],))); layout=L)
    p,q = matrixplot!(a,Dg; layout=L),matrixplot!(b,Dg; layout=L)
    matrixvisible!(p,false)
    deletematrix!(p)
    @test q.layer_visible[] && matrixlayout(q) === L
    deletematrix!(q)
end

@testset "5.1b Anchors and exact half-open intervals" begin
    (; Dg) = metacells()
    L = blocklayout(Dg)
    a = Axis(Figure()[1,1])
    p = matrixplot!(a,Dg; layout=L)
    for o in (L,p)
        @test cellanchor(o,1,3,:center) == cellcenter(o,3,1;index=:original) == Point2d(4.25,3.5)
        @test cellanchor(o,3,1,:topright;index=:original) == Point2d(5,4)
        @test cellanchor(o,1,3,(0.25,0.75)) == Point2d(3.875,3.75)
        @test_throws BoundsError cellanchor(o,1,5,:left)
        @test_throws ArgumentError cellanchor(o,1,1,:unknown)
        @test_throws ArgumentError cellanchor(o,1,1,:left; index=:bad)
    end
    for (pt,rc) in (((0,0),(3,1)),((-0.,-0.),(3,1)),((1,3),(1,2)),((3.5,3),(1,3)),((5.5,4),(1,4)))
        c = cellat(p,pt)
        @test (c.row,c.col) == rc
    end
    for x in (3,3.25,Inf,NaN,-Inf,prevfloat(0.),nextfloat(5.5))
        @test isnothing(cellat(p,x,3.5))
    end
    Y = blocklayout(Dg; rowgap=[0.25,0.75])
    updatedata!(p=>Dg; layout=Y)
    @test Y.y.lo == [4,2.75,0] && Y.y.hi == [5,3.75,2]
    @test isnothing(cellat(p,0.5,2)) && isnothing(cellat(p,0.5,3.75)) && cellat(p,0.5,2.75).row == 2
    for M in (L,Y,MatrixLayout(MatrixData(ones(6,8)); rowgroups=1:6, colgroups=1:8),
              MatrixLayout(MatrixData(ones(6,8); rowweights=fill(0.1,6), colweights=fill(0.3,8))))
        for (side,rev) in ((M.x,false),(M.y,true))
            for x in [side.lo; side.hi; side.centers; -0.0; NaN; Inf], v in (prevfloat(x),x,nextfloat(x))
                expected = findfirst(k -> side.lo[k] <= v && (v < side.hi[k] || v == side.hi[k] == last(side.limits)),eachindex(side.lo))
                @test MatrixMakie.interval_index(side,v,rev) == expected
            end
        end
    end
    delete!(a,p)
    @test_throws ArgumentError cellat(p,1,1)
end

@testset "5.1c Atomic regrouping, metadata and tile paths" begin
    (; Dg,A,rows,meta) = metacells()
    L = blocklayout(Dg)
    f = Figure()
    ax = Axis(f[1,1])
    p = matrixplot!(ax,Dg; layout=L)
    q = matrixplot!(p; mask=Where(c -> c.rowgroup == :A))
    h = matrixplot!(p,copy(A); glyph=Bubble(), visible=false,
                    encode=c -> (color=c.rowgroup == :A ? :red : :blue,))
    legend = matrixlegend(f[1,2],h,GlyphLegend(; cells=[(1,1)]))
    @test only(legend.entries).params.color == :red
    changed = zeros(Int,3)
    for (i,node) in enumerate((p.binding,p.metadata,p.geometry))
        on(_ -> changed[i]+=1, node)
    end
    state() = (p.binding[],p.metadata[],matrixlayout(q),q.index_map[],h.batches[],legend.entries)
    before = state()
    g = fill(:A,3)
    @test_throws DimensionMismatch updatemeta!(p; rowdata=(group=g,))
    @test_throws DimensionMismatch updatedata!(p=>map(x->x[1:2,:],Dg.matrices))
    @test all(iszero,changed) && state() === before
    D2 = MatrixData(Dg.matrices; meta..., rowdata=merge(rows,(group=g,)))
    L2 = blocklayout(D2; rowgap=Float64[])
    updatedata!(p=>D2; layout=L2)
    @test changed == [1,1,1] && matrixlayout(h) === L2 && length(q.index_map[]) == 12
    updatedata!(p=>Dg;layout=L)
    replacement = [:A,:B,:B]
    updatemeta!(h; rowdata=(group=replacement,))
    @test matrixlayout(p).x === L.x && matrixlayout(q).y.lo == L.y.lo
    @test matrixlayout(h).y.groups == [:B,:A,:B] && matrixlayout(p).y.perm == L.y.perm
    @test sort(q.index_map[]) == [1,4,7,10] && only(legend.entries).params.color == :blue
    copygroup = copy(replacement)
    updatemeta!(p; rowdata=(group=copygroup,))
    replacement[3] = :C
    copygroup[3] = :A
    @test_throws DimensionMismatch notifymeta!(p;rowdata=(:group,))
    copygroup[3] = :C
    notifymeta!(p;rowdata=(:group,))
    @test cellat(h,0.5,3.5).rowgroup == :C
    current = matrixlayout(p)
    updatemeta!(p;rowdata=(area=1:3,))
    @test matrixlayout(p) === current
    explicit = blocklayout(Dg; rowgroups=rows.group)
    updatedata!(p=>Dg; layout=explicit)
    updatemeta!(p;rowdata=(group=g,))
    @test matrixlayout(h) === explicit && cellat(p,0.5,2.5).rowgroup == :B
    for key in (:layout,:rowgroups,:colgroups,:rowgap,:colgap)
        @test_throws ArgumentError matrixplot!(q;key=>nothing)
    end
    deletematrix!(p)
    D = MatrixData(A)
    t = matrixplot!(ax,D)
    for M in (MatrixLayout(D), MatrixLayout(D;colgroups=[1,1,2,2],colgap=1), MatrixLayout(D))
        updatedata!(t=>D;layout=M)
        Makie.colorbuffer(f)
        if last(M.x.limits)==5
            @test !t.use_heatmap[] && isempty(t.heatmap_indices[]) && t.rectangle_indices[] == 1:12
            @test t.marker_colors[] ≈ (vec(A) .- 1) ./ 11 && isnothing(cellat(t,2.5,1))
        else
            @test t.use_heatmap[] && isempty(t.rectangle_indices[])
            @test t.heatmap_indices[] == vec(permutedims(reverse(A;dims=1)))
            @test vec(t.heat_z[]) ≈ (t.heatmap_indices[] .- 1) ./ 11
        end
    end
    deletematrix!(t)
end

function clustered_example()
    labels, R = correlation_example()
    order = [11,6,4,2,3,7,8,1,5,9,10]
    cluster = [2,1,1,1,2,1,2,2,2,2,1]
    D = MatrixData(R; rownames=labels, colnames=labels)
    L = MatrixLayout(D; rowperm=order, colperm=order, rowgroups=cluster, colgroups=cluster)
    Ds = MatrixData(R[order,order]; rownames=labels[order], colnames=labels[order])
    Ls = MatrixLayout(Ds; rowgroups=cluster[order], colgroups=cluster[order])
    return D,L,Ds,Ls
end

@testset "5.1d Block views, original indices and anchors" begin
    (; A,Dg) = metacells()
    L = blocklayout(Dg)
    B = matrixblocks(L)
    @test size(B) == (3,2)
    @test map(b -> (b.row,b.col), B) == [(r,c) for r in 1:3,c in 1:2]
    @test getproperty.(rowblocks(L),:group) == [:A,:B,:A]
    b = B[1,2]
    @test b === B[CartesianIndex(1,2)] === B[4]
    @test b.rowblock === rowblocks(L)[1] && b.colblock === colblocks(L)[2]
    @test (b.rows,b.cols,b.rowgroup,b.colgroup) == (1:1,3:4,:A,:Y)
    @test b.originalrows == [3] && b.originalcols == [1,3]
    @test view(A,b.originalrows,b.originalcols) == [3 9]
    @test b.rect == Rect2d(3.5,3,2,1) && b.center == Point2d(4.5,3.5)
    @test blockanchor(b,:topright) == Point2d(5.5,4)
    @test blockanchor(b,(0.25,0.75)) == Point2d(4,3.75)
    @test B[3,1].originalcols == [2,4] && B[3,1].rect == Rect2d(0,0,3,2)
    @test rowblocks(blocklayout(Dg;rowgap=[0.25,0.75]))[1].lo == 4
    @test_throws BoundsError B[0,1]
    @test_throws BoundsError B[1,3]
    @test_throws BoundsError B[7]
    @test_throws BoundsError rowblocks(L)[4]
    @test_throws Base.CanonicalIndexError B[1,2] = b
    @test_throws Base.CanonicalIndexError colblocks(L)[1] = b.colblock
    for bad in (:bad,(-0.1,0.2),(1,NaN),0)
        @test_throws ArgumentError blockanchor(b,bad)
    end

    weighted = MatrixLayout(MatrixData(ones(2,1);rowweights=[1,3]))
    @test only(rowblocks(weighted)).center == 2
    @test only(matrixblocks(weighted)).rowgroup === nothing
    frac = MatrixLayout(MatrixData(ones(2,3);rowweights=[0.1,0.2],colweights=[0.2,0.4,0.3]);
                        colgroups=[1,2,2],colgap=0.1)
    @test size(matrixblocks(frac)) == (1,2)
    single = MatrixLayout(MatrixData(ones(1,2));colgroups=1:2)
    for M in (L,weighted,frac,single), t in matrixblocks(M)
        @test blockanchor(t,:bottomleft) == cellanchor(M,last(t.rows),first(t.cols),:bottomleft)
        @test blockanchor(t,:topright) == cellanchor(M,first(t.rows),last(t.cols),:topright)
        @test t.center ≈ blockanchor(t,:center)
        if M === single
            @test t.rect == cellrect(M,1,t.col)
        end
    end

    D,L1,Ds,L2 = clustered_example()
    original, sorted = matrixblocks(L1), matrixblocks(L2)
    @test original[1,1].originalrows == [11,6,4,2,3]
    @test sorted[1,1].originalrows == 1:5
    for i in eachindex(original,sorted)
        a, s = original[i], sorted[i]
        @test a.rect == s.rect
        @test view(D.value,a.originalrows,a.originalcols) == view(Ds.value,s.originalrows,s.originalcols)
    end
end
