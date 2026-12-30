struct Collect6
    calls::Vector{Vector}
end
Collect6() = Collect6(Vector[])
function MM.prepare(config::Collect6,values)
    vals = sort!(collect(values))
    push!(config.calls,vals)
    return x -> isempty(vals) ? missing : searchsortedlast(vals,x)/length(vals)
end

@testset "6.3a Sparse multiplicity, custom scales and context sources" begin
    S = sparse([1,2,1,2],[1,1,2,2],[2,5,10,0],2,3)
    for A in (S,dropzeros!(copy(S)),Matrix(S)), scope in (:all,:stored,:nonzero)
        config=Collect6()
        f,a,p = matrixplot(A;glyph=Bubble(),encode=(size=Source(:value,x -> x+1;scope)=>config,))
        n = scope===:nonzero ? 3 : scope===:all || !(A isa SparseMatrixCSC) ? 6 : nnz(A)
        @test only(config.calls)==[ones(Int,n-3);3;6;11]
        @test length(p.encoded[].cells)==6
        deletematrix!(p)
    end
    @test_throws ArgumentError Source(c -> c.value;scope=:stored)
    @test_throws ArgumentError Scale(by=:absent)
    @test_throws ArgumentError Scale(share="name")
    bad(x) = x==2 ? NaN : x
    seen=Collect6()
    f,a,p=matrixplot([1 2 missing NaN Inf -Inf];glyph=Bubble(),encode=(size=Source(:value,bad)=>seen,))
    @test only(seen.calls)==[1] && p.index_map[]==[1]
    @test_throws "bad source" matrixplot!(p;encode=(color=Source(:value,x -> error("bad source"))=>seen,),colorrange=(0,1))
    deletematrix!(p)
    A=reshape([-1.,-0.5,0,0.5,1],1,5)
    cfg=Collect6()
    src=Source(:value,abs)
    @test_throws "requires colorrange" matrixplot(A;encode=(color=src=>Collect6(),))
    f,a,p=matrixplot(A;glyph=Bubble(),encode=(color=src=>cfg,),colorrange=(0,1))
    @test p.marker_colors[] ≈ [1,0.6,0.2,0.6,1]
    bar=matrixlegend(f[1,2],p)
    @test first(bar.ticks[]) ≈ 0:0.2:1
    key=matrixlegend(f[1,3],p,GlyphLegend(:value;values=[0,0.5,1]))
    Makie.update!(key;cellsize=40,spec=GlyphLegend(:value;values=[0.5]))
    Makie.update!(p;mask=Diag,colormap=:plasma)
    Makie.resize!(f,820,420)
    render6(f)
    @test length(cfg.calls)==1 && only(key.entries).params.color==0.6
    updatedata!(p,copy(A))
    @test length(cfg.calls)==2
    updatedata!(p,fill(missing,1,5))
    @test isempty(last(cfg.calls)) && !bar.blockscene.visible[] && isempty(key.entries)
    deletematrix!(p)
    f,a,p=matrixplot(A;encode=(color=src=>Percentile6(),))
    bar=matrixlegend(f[1,2],p)
    @test first(bar.ticks[]) ≈ [0.2,0.6,1] && parse.(Float64,last(bar.ticks[]))==[0,0.5,1]
    @test_throws ArgumentError matrixlegend(f[1,3],p;labels=["bad"])
    Makie.update!(p;encode=(color=Source(:value,x->x+1)=>Percentile6(),))
    @test first(bar.ticks[]) ≈ 0.2:0.2:1
    manual=matrixlegend(f[1,3],p;values=[-1,0,1],labels=["L","M","H"])
    @test first(manual.ticks[]) ≈ [0.2,0.6,1] && last(manual.ticks[])==["L","M","H"]
    deletematrix!(p)
    d=intervals6()
    raw=Collect6()
    f,a,p=matrixplot(d;glyph=Bubble(),encode=(size=Source(c -> c.data.upper-c.data.lower)=>raw,))
    @test only(raw.calls)==[fill(7,69);14]
    deletematrix!(p)
    totals=Collect6()
    d=flowdata(flow6())
    f,a,p=matrixplot(d;glyph=Bubble(),mask=Diag,encode=(size=Source(c -> c.rowdata.total)=>totals,
        color=Source(c -> c.row+c.value)=>Scale()))
    @test only(totals.calls)==repeat(180:12:264;inner=12) && length(p.encoded[].cells)==8
    updatedata!(p=>d;layout=MatrixLayout(d;rowperm=8:-1:1))
    @test MM.domain(p.rules[].color.prepared)==extrema(flow6() .+ (8:-1:1))
    @test length(totals.calls)==2
    notifymeta!(p;rowdata=(:total,))
    notifydata!(p,:value)
    @test length(totals.calls)==4
    deletematrix!(p)
    f,a,p=matrixplot(flow6();encode=(color=:value=>Percentile6(),))
    @test vec(p.encoded[].colors) ≈ [count(<=(v),flow6())/96 for v in vec(flow6())]
    deletematrix!(p)
end

@testset "6.3b Original groups, local domains and legends" begin
    D=grouped6()
    f,a,p=matrixplot(D;glyph=Bubble(),layout=MatrixLayout(D;rowgroups=:group,colgroups=:group))
    bys=(:row,:col,:rowgroup,:colgroup,c->isodd(c.j))
    expected=(Dict(1=>(1,4),2=>(100,400),3=>(5,8)),
        Dict(1=>(1,100),2=>(2,200),3=>(3,300),4=>(4,400)),
        Dict(:A=>(1,8),:B=>(100,400)),Dict(:X=>(1,300),:Y=>(2,400)),
        Dict(true=>(1,300),false=>(2,400)))
    for (by,targets) in zip(bys,expected)
        Makie.update!(p;encode=(size=:value=>Scale(;by,range=(0.2,1)),))
        for (rows,cols) in ((1:3,1:4),([3,1,2],[4,2,3,1]))
            L=MatrixLayout(D;rowgroups=:group,colgroups=:group,rowperm=rows,colperm=cols,rowgap=0.5)
            updatedata!(p=>D;layout=L)
            groups = p.rules[].size.prepared.groups
            @test Dict(k=>MM.domain(v) for (k,v) in groups)==targets
            for (id,s) in zip(p.indices[],p.encoded[].sizes)
                i,j=Tuple(CartesianIndices(D.value)[id])
                k=by===:row ? i : by===:col ? j : by===:rowgroup ? D.rowdata.group[i] :
                  by===:colgroup ? D.coldata.group[j] : isodd(j)
                x,y=targets[k]
                @test s ≈ 0.2+0.8*(D.value[id]-x)/(y-x)
            end
        end
        rules=p.rules[]
        Makie.update!(p;mask=Where(_->false))
        @test p.rules[]===rules && isempty(p.index_map[])
        Makie.update!(p;mask=nothing)
    end
    Makie.update!(p;encode=(size=:value=>Scale(by=:row,range=(0.2,1)),))
    rel=matrixlegend(f[1,2],p;channel=:size)
    @test [x.label for x in rel.entries]==["0%","50%","100%"] && occursin("row",rel.axis.title[])
    for (i,v) in ((1,2.5),(2,250))
        key=matrixlegend(f[1,i+2],p;channel=:size,group=i)
        @test parse(Float64,key.entries[2].label)==v && key.entries[2].params.size ≈ 0.6
        delete!(key)
    end
    @test_throws "specify group" matrixlegend(f[1,3],p,GlyphLegend(:value;values=[2]))
    key=matrixlegend(f[1,3],p,GlyphLegend(:value;values=[2.5],group=1))
    @test only(key.entries).params.size ≈ 0.6
    delete!(key)
    real=matrixlegend(f[1,3],p,GlyphLegend(;cells=[(1,2),(2,2)],index=:original))
    @test real.entries[1].params.size ≈ real.entries[2].params.size
    delete!(real)
    delete!(rel)
    Makie.update!(p;encode=(size=:value=>Scale(by=:rowgroup),))
    updatemeta!(p;rowdata=(group=[:A,:B,:B],))
    @test MM.domain(p.rules[].size.prepared.groups[:A])==(1,4)
    @test MM.domain(p.rules[].size.prepared.groups[:B])==(5,400)
    deletematrix!(p)
    for by in bys, (domain,target) in (((nothing,nothing),0.5),((1,nothing),1.),((nothing,1),0.),((1,1),0.5))
        data=MatrixData(fill(1,3,4);rowdata=D.rowdata,coldata=D.coldata)
        f,a,q=matrixplot(data;layout=MatrixLayout(data;rowgroups=:group,colgroups=:group),
            glyph=Bubble(),encode=(size=:value=>Scale(;by,domain,range=(1,0)),))
        @test all(==(target),q.encoded[].sizes)
        updatedata!(q,fill(missing,3,4))
        @test all(s->isnothing(MM.domain(s))==any(isnothing,domain),values(q.rules[].size.prepared.groups))
        deletematrix!(q)
    end
    f,a,p=matrixplot((value=D.value,group=repeat([1 2 1 2],3,1));encode=(color=:value=>Scale(by=c->c.data.group),))
    @test MM.domain(p.rules[].color.prepared.groups[1])==(1,300)
    deletematrix!(p)
    @test_throws Makie.ComputePipeline.ResolveException{DomainError} matrixplot([-1 2];encode=(color=:value=>Scale(log10;by=:row),))
end
