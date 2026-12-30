function verify_flow(p,F)
    params=p.encoded[].params
    @test length(params)==96
    @test last(matrixlayout(p).x.limits)==last(matrixlayout(p).y.limits)==sum(F)
    sizes,colors = zeros(8,12),zeros(8,12)
    for (index,item) in zip(p.index_map[],params)
        i,j = Tuple(CartesianIndices(F)[index])
        w,h = sum(F[:,j]),sum(F[i,:])
        @test cellrect(p,i,j;index=:original).widths == Vec2d(w,h)
        sizes[i,j] = (item.size/0.85)^2
        colors[i,j] = item.color
        @test sizes[i,j] ≈ F[i,j]/h && colors[i,j] ≈ F[i,j]/w
    end
    @test sum(sizes;dims=2) ≈ ones(8,1) && sum(colors;dims=1) ≈ ones(1,12)
end

@testset "6.1b / 6.3e D1 shares and E3 independent controls" begin
    F=flow6()
    @test sum(F)==1776 && vec(sum(F;dims=2))==180:12:264
    @test vec(sum(F;dims=1))==[64,80,96,112,128,144,160,176,180,196,212,228]
    @test_throws ArgumentError flowdata(zeros(8,12))
    for fixed in (true,false)
        f,a,p,key,bar=flow_chart(;fixed,F)
        render6(f)
        @test [e.params.size for e in key.entries] ≈ [0,0.17,0.255,0.34]
        @test bar.limits[] == (0,1)
        for (rows,cols) in ((1:8,1:12),(1:8,12:-1:1),(8:-1:1,1:12))
            D=flowdata(F)
            updatedata!(p=>D;layout=MatrixLayout(D;rowperm=rows,colperm=cols))
            verify_flow(p,F)
        end
        deletematrix!(p)
    end
    f,a,p,key,bar=flow_chart()
    q,r=flow_layers(p)
    realkey=matrixlegend(f[2,1],p,GlyphLegend(;cells=[(1,1)]))
    @test_throws ArgumentError matrixlegend(f[2,2],p,GlyphLegend(:value;values=[15]))
    function check(v,g,rs,csum)
        @test p.binding[]===q.binding[] && r.binding[]!==p.binding[]
        @test matrixlayout(p)===matrixlayout(q)===matrixlayout(r)
        @test first(q.encoded[].params).text == string(v) && first(r.encoded[].params).number==g
        c=cellat(p,cellcenter(p,1,1))
        @test (c.value,c.rowweight,c.colweight)==(v,rs,csum)
        x=only(realkey.entries).params
        @test x == first(p.encoded[].params) && x.color ≈ v/csum && x.size ≈ 0.85sqrt(v/rs)
        @test cellat(r,cellcenter(r,1,1)).value==g
    end
    check(15,101,180,64)
    F2=copy(F)
    F2[1,1]+=9
    updatedata!(q,flowdata(F2))
    check(24,101,189,73)
    F2[1:2,1:2] .+= [2 -2;-2 2]
    @test F2[1:2,1:2] == [26 3;2 20]
    notifydata!(p,:value)
    check(26,101,189,73)
    verify_flow(p,F2)
    G=control6() .+ 10
    updatedata!(r,G)
    check(26,111,189,73)
    G[1,1]+=2
    notifydata!(r)
    check(26,113,189,73)
    updatedata!(p=>flowdata(F),r=>control6() .+ 1)
    check(15,102,180,64)
    @test_throws ArgumentError updatedata!(p=>F,q=>F)
    Makie.update!(r;visible=false)
    @test_throws DimensionMismatch updatedata!(p,F[1:7,:])
    check(15,102,180,64)
    deletematrix!(p)
end
