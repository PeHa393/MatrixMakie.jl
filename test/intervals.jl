@testset "6.1a and 6.3c D2 fixed, shared and reordered" begin
    D = intervals6()
    for w in (80,160), fixed in (false,true)
        f,a,p,key = interval_chart(;fixed,width=w,D)
        for (rows,cols) in ((1:7,1:10),([3,7,4,1,2,6,5],10:-1:1))
            updatedata!(p=>D;layout=MatrixLayout(D;rowperm=rows,colperm=cols))
            render6(f)
            @test Tuple(a.scene.viewport[].widths) == (10w,448)
            @test length(p.plots) == 2 && length.(p.batch_indices[]) == [420,70]
            @test all(r -> MM.domain(r.prepared) == (-13,15),p.rules[][(:lo,:mid,:hi)])
            lines,points = p.batches[]
            @test all(==(2),lines.widths) && all(==(Vec2f(12)),points.diameters)
            for (k,pos) in enumerate(CartesianIndices((7,10)))
                row,col = Tuple(pos)
                i,j = rows[row],cols[col]
                id = i+7(j-1)
                @test all(==(id),p.batch_indices[][1][6k-5:6k]) && p.batch_indices[][2][k] == id
                origin = Point2d((col-0.5)*w,(7.5-row)*64)
                project(x) = Makie.project(a.scene,x) - origin
                lo,mid,hi = map(v -> 0.9*(v-1)*w/28,(D.matrices.lower[id],D.value[id],D.matrices.upper[id]))
                @test project(points.positions[k]) ≈ Point2d(mid,0) atol=0.001
                @test project.(lines.positions[6k-5:6k]) ≈ Point2d[(lo,0),(hi,0),(lo,-8),(lo,8),(hi,-8),(hi,8)] atol=0.001
            end
        end
        if !fixed
            U = copy(D.matrices.upper)
            U[7,10]=29
            updatedata!(p;upper=U)
            @test all(r -> MM.domain(r.prepared)==(-13,29),p.rules[][(:lo,:mid,:hi)])
            @test [getproperty(first(key.entries).params,k) for k in (:lo,:mid,:hi)] ≈ [-0.30,-0.15,0]
            U[7,10]=15
            notifydata!(p,:upper)
            @test MM.domain(p.rules[].mid.prepared)==(-13,15)
        end
        deletematrix!(p)
    end
    for w in (80,160), explicit in (true,false)
        pen=MM.legend_pen(w,64)
        interval6!(pen;lo=-0.225,mid=0,hi=0.225,cap=explicit ? 0.125cs : 0.125,
            dotsize=explicit ? 12px : 0.1875,linewidth=explicit ? 2px : 2)
        l,d = pen.batches
        @test l.positions[3] ≈ Point2d(-0.225w,-8) && l.positions[6] ≈ Point2d(0.225w,8)
        @test only(d.diameters) == Vec2f(12) && all(==(2),l.widths)
    end
    _,_,p = matrixplot(D;glyph=interval6!,encode=interval_encoding(Scale(range=(-0.45,0.45))))
    @test map(r->MM.domain(r.prepared),Tuple(p.rules[][(:lo,:mid,:hi)])) == ((-13,8),(-9,12),(-6,15))
    @test !iszero(p.encoded[].params[32].mid)
    deletematrix!(p)
end

@testset "6.4c D2 and E7 missing, empty, restored, rejected" begin
    D = intervals6()
    f,a,p,key = interval_chart(;D,width=160)
    initial = copy(render6(f))
    a.width = 800
    Makie.resize!(f,1050,610)
    narrow = copy(render6(f))
    @test p.pixel_scale[] == Vec2d(80,64)
    U = copy(D.matrices.upper)
    U[4,5] = missing
    updatedata!(p;upper=U)
    Makie.update!(p;missingcolor=:orange)
    @test length.(p.batch_indices[]) == [414,69] && !(32 in p.index_map[])
    @test only(key.entries).label == "(7, 10)" && MM.domain(p.rules[].hi.prepared)==(-13,15)
    Makie.update!(p;mask=Where(_ -> false))
    render6(f)
    @test all(isempty,p.batch_indices[]) && isempty(p.index_map[]) && length(key.entries)==1
    @test length(first(a.yticks[]))+length(first(a.xticks[]))==17 && !isempty(p.context[].grid.plots)
    for i in 1:7,j in 1:10
        c=cellat(p,cellcenter(p,i,j))
        @test (c.i,c.j)==(i,j)
    end
    Makie.update!(p;mask=nothing)
    @test length(p.encoded[].cells)==69
    U[4,5]=8
    notifydata!(p,:upper)
    @test length(key.entries)==2 && length.(p.batch_indices[]) == [420,70]
    @test narrow == render6(f)
    nodes = (p.binding,p.metadata,p.geometry,p.rules,p.batches,p.batch_indices,p.shared)
    count = Ref(0)
    for node in nodes
        Makie.on(_ -> count[] += 1,node)
    end
    state() = (map(n -> n[],nodes),a.finallimits[],a.xticks[],a.yticks[],key.entries)
    old = state()
    small = MatrixData(value=zeros(6,10),lower=zeros(6,10),upper=ones(6,10))
    @test_throws DimensionMismatch updatedata!(p;upper=ones(6,10))
    @test count[]==0 && old===state() && narrow==render6(f)
    @test_throws BoundsError updatedata!(p=>small;layout=MatrixLayout(small))
    @test count[]==0 && old===state() && narrow==render6(f)
    println("E7 rejected DimensionMismatch, BoundsError. Publications = ",count[])
    U[7,10]=29
    notifydata!(p,:upper)
    @test count[]>0 && MM.domain(p.rules[].mid.prepared)==(-13,29)
    @test first(key.entries).params.mid ≈ -0.15
    deletematrix!(p)
    f,a,p = matrixplot([1.0 NaN Inf -Inf;missing missing missing missing];
                        encode=(color=:value=>Scale(by=:row),))
    @test p.index_map[]==[1] && isnothing(MM.domain(p.rules[].color.prepared.groups[2]))
    deletematrix!(p)
end
