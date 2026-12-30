shared6(domain=(nothing,nothing);by=:global)=(color=:value=>Scale(;share=:s,domain,by),)
input6(p) = MM.domain(p.rules[].color.prepared)
function snapshot6(p,cb)
    ctx=p.context[]
    return (p.binding[],p.rules[],p.encoded[],p.batch_indices[],cb.ticks[],ctx.graph.shared[],
            copy(ctx.layers),copy(ctx.axis.scene.plots),copy(ctx.picks),keys(ctx.graph.inputs) |> collect,
            length(ctx.graph.geometry.parent.dependents),length(ctx.graph.shared.parent.dependents))
end

@testset "6.3c Q14 B, both layer orders, add, re-encode and delete" begin
    A,B=[1 4],[-2 8]
    auto=(nothing,nothing)
    half=(0,nothing)
    for (x,y) in ((half,auto),(half,(nothing,10)),((1,100),(100,100)),(half,half),(auto,auto),((0,10),(0,10))),
        reverse in (true,false)
        M,N,firstdom,nextdom = reverse ? (B,A,y,x) : (A,B,x,y)
        f,a,p=matrixplot(M;glyph=Bubble(),encode=shared6(firstdom))
        cb=matrixlegend(f[1,2],p)
        start=input6(p)
        if x!=y
            old=snapshot6(p,cb)
            @test_throws "share=:s" matrixplot!(p,N;glyph=Bubble(),encode=shared6(nextdom))
            @test snapshot6(p,cb)==old
            q=matrixplot!(p,N;glyph=Bubble(),encode=(color=:value=>identity,))
            old=snapshot6(p,cb)
            @test_throws "identical" Makie.update!(q;encode=shared6(nextdom))
            @test snapshot6(p,cb)==old && input6(q)==extrema(N)
        else
            q=matrixplot!(p,N;glyph=Bubble(),encode=shared6(nextdom))
            want=x==auto ? (-2,8) : x==half ? (0,8) : (0,10)
            @test input6(q)==input6(p)==want
            @test [parse(Float64,replace(x,'−'=>'-')) for x in last(cb.ticks[])[[1,end]]]==collect(want)
            if x==auto
                @test (reverse ? [q.marker_colors[];p.marker_colors[]] : [p.marker_colors[];q.marker_colors[]]) ≈ [0.3,0.6,0,1]
            end
        end
        delete!(a,q)
        @test input6(p)==start && length(p.context[].graph.shared[][:s].members)==1
        delete!(a,p)
    end
    @test_throws "size" matrixplot(A;glyph=Bubble(),encode=(color=:value=>Scale(share=:s,by=:row),
        size=:value=>Scale(share=:s,by=:col)))
    @test_throws "share=:s" matrixplot(A;glyph=Bubble(),encode=(color=:value=>Scale(share=:s,by=c->c.i),
        size=:value=>Scale(share=:s,by=c->c.i)))
    f,a,p=matrixplot(A;glyph=Bubble(),encode=(color=:value=>Scale(log10;share=:s),))
    cb=matrixlegend(f[1,2],p)
    before=snapshot6(p,cb)
    @test_throws DomainError matrixplot!(p,B;glyph=Bubble(),encode=shared6())
    @test snapshot6(p,cb)==before
    @test_throws ArgumentError Makie.update!(p,Dict(:encode=>shared6(),:absent=>1))
    @test snapshot6(p,cb)==before
    deletematrix!(p)
    D=MatrixData(value=A,more=B)
    f,a,p=matrixplot(D;glyph=Bubble(),encode=(size=:value=>Scale(share=:s,range=(0.2,0.9)),
        color=:more=>Scale(share=:s,range=(1,0))))
    @test p.encoded[].sizes ≈ [0.41,0.62] && p.marker_colors[] ≈ [1,0]
    deletematrix!(p)
end

@testset "6.3d Same-frame domains across independent bindings" begin
    f,a,p,cb=shared_chart()
    en=shared6()
    fresh=matrixplot!(a,[100 400];glyph=Bubble(),encode=en)
    manual=matrixlegend(f[1,3],p,GlyphLegend(:value;values=[4]))
    actual=matrixlegend(f[1,4],p,GlyphLegend(;cells=[(1,2)]))
    q=matrixplot!(p,[-2 8];glyph=Bubble(),encode=en)
    function check(bounds,endcolor)
        @test input6(fresh)==(100,400) && input6(p)==input6(q)==bounds
        @test last(p.marker_colors[]) ≈ endcolor && only(actual.entries).params.color ≈ endcolor
        @test only(manual.entries).params.color ≈ endcolor
        @test [parse(Float64,replace(x,'−'=>'-')) for x in last(cb.ticks[])[[1,end]]] == collect(bounds)
        @test p.index_map[]==[1,2]
    end
    check((-2,8),0.6)
    changes=Tuple[]
    obs=Makie.on(p.marker_colors) do _
        push!(changes,(input6(p),input6(q),q.binding[].data.value[2]))
    end
    B=[-2 10]
    updatedata!(q,B)
    check((-2,10),0.5)
    @test last(changes)==((-2,10),(-2,10),10)
    B2=copy(B)
    updatedata!(q,B2)
    @test q.binding[].data.value===B2
    B2[2]=8
    notifydata!(q,:value)
    check((-2,8),0.6)
    empty!(changes)
    updatedata!(q=>B,p=>[1 4])
    @test changes==[((-2,10),(-2,10),10)]
    println("6.3d two bindings, observed publications ",changes)
    check((-2,10),0.5)
    Makie.off(obs)
    Makie.update!(q;visible=false,mask=Where(_->false))
    check((-2,10),0.5)
    @test isempty(q.index_map[])
    Makie.update!(q;encode=(color=:value=>identity,))
    @test input6(p)==(1,4) && last(p.marker_colors[])==1
    q.encode=en
    check((-2,10),0.5)
    before=snapshot6(p,cb)
    @test_throws DimensionMismatch updatedata!(p,zeros(1,3))
    @test snapshot6(p,cb)==before
    delete!(a,q)
    @test input6(p)==(1,4) && only(actual.entries).params.color==1
    q=matrixplot!(p,B;glyph=Bubble(),encode=en)
    check((-2,10),0.5)
    delete!(a,p)
    @test input6(q)==(-2,10) && isnothing(cb.parent) && isnothing(manual.axis.parent)
    delete!(a,q)
    delete!(a,fresh)
    D=grouped6()
    L=MatrixLayout(D;rowgroups=:group)
    e=shared6(;by=:rowgroup)
    f,a,p=matrixplot(D;layout=L,encode=e)
    q=matrixplot!(p,D.value .+ 10;glyph=Bubble(),encode=e)
    before=matrixlegend(f[1,2],p;group=:A)
    rel=matrixlegend(f[1,3],p)
    @test last(rel.ticks[])==["0%","50%","100%"]
    for layer in (p,q)
        groups=layer.rules[].color.prepared.groups
        @test MM.domain(groups[:A])==(1,18) && MM.domain(groups[:B])==(100,410)
    end
    state=p.shared[]
    Makie.update!(q;mask=Upper)
    Makie.resize!(f,880,530)
    render6(f)
    @test p.shared[]===state
    updatemeta!(p;rowdata=(group=[:A,:B,:B],))
    @test MM.domain(q.rules[].color.prepared.groups[:A])==(1,14)
    @test MM.domain(p.rules[].color.prepared.groups[:B])==(5,410)
    @test parse(Float64,last(last(before.ticks[])))==14
    deletematrix!(p)
end

@testset "6.3d Shared observations, mapping and legend refresh counts" begin
    calls,evals=Ref(0),Ref(0)
    source=Source(:value,x -> (calls[]+=1; x))
    en=(color=source=>Scale(share=:s),size=c->(evals[]+=1;0.5))
    f,a,p=matrixplot((value=[1 4],aux=[5 6]);glyph=Bubble(),encode=en)
    q=matrixplot!(p,[-2 8];glyph=Bubble(),encode=shared6())
    view=matrixlegend(f[1,2],p,GlyphLegend(;cells=[(1,2)]))
    # The real legend evaluates the same size function once per refresh.
    calls[]=evals[]=0
    old=p.shared[]
    updatedata!(p;aux=[8 9])
    @test p.shared[]===old && calls[]==3 && evals[]==3
    calls[]=evals[]=0
    updatedata!(p=>(value=[2 6],aux=[8 9]),q=>[-3 9])
    @test calls[]==5 && evals[]==3
    @test only(view.entries).params.color≈0.75
    println("6.3d joint update source calls ",calls[]," (2 observations, 2 cells, 1 legend), parameter calls ",evals[])
    calls[]=evals[]=0
    Makie.update!(p;mask=Where(_->false))
    Makie.resize!(f,740,420)
    render6(f)
    @test calls[]==evals[]==0 && input6(p)==(-3,9)
    deletematrix!(p)
end
