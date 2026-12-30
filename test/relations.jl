@testset "6.4b D3 categorical and strength variants" begin
    f,a,p,q,key,D=relation_chart()
    @test [e.label for e in key.entries]==["Compatible","Conditional","Incompatible"]
    @test p.use_heatmap[] && length(q.encoded[].params)==150
    for (k,kind,shape,bg,fg,n) in ((1,:ok,:check,:honeydew2,:seagreen4,55),
            (2,:conditional,:triangle,:cornsilk,:darkgoldenrod3,58),
            (3,:incompatible,:cross,:mistyrose,:firebrick3,37))
        @test count(==(kind),D.value)==n
        @test count(==(Makie.to_color(bg)),p.encoded[].colors)==n
        @test count(x -> x.shape===shape && x.color===fg,q.encoded[].params)==n
        @test key.entries[k].params.color===bg
    end
    img=render6(f)
    for (col,color,dx,dy) in ((1,:seagreen4,-3,-9),(2,:cornsilk,0,0),(3,:firebrick3,0,0))
        x,y=round.(Int,cellcenter(q,1,col;space=:figure))
        @test RGBf(img[end-y-dy,x+dx]) ≈ RGBf(Makie.to_color(color)) atol=0.03
    end
    D.value[1,1]=:incompatible
    updatedata!(q=>D;layout=MatrixLayout(D;colperm=15:-1:1))
    Makie.update!(q;style=(glyph=(weight=4,),))
    @test q.encoded[].params[141][(:weight,:shape,:color)]==(weight=4,shape=:cross,color=:firebrick3)
    @test p.encoded[].colors[141]==Makie.to_color(:mistyrose) && cellat(p,cellcenter(p,1,15)).i==1
    @test any(b->b.kind===:line && 1 in b.indices,q.batches[])
    @test_throws "unknown category" matrixplot!(p,fill(:sixth,10,15);encode=(color=:value=>Levels(:ok=>:green),))
    deletematrix!(p)
    f,a,p,q,key,D=relation_chart(;strength=true)
    render6(f)
    @test !p.use_heatmap[] && length(p.rectangle_indices[])==120
    @test sum(length(b.indices) for b in q.batches[] if b.kind===:scatter)==90
    @test sum(length(b.indices) for b in q.batches[] if b.kind===:text)==30
    @test count(==(:none),D.value)==30 && sort(q.index_map[])==findall(!=(:none),vec(D.value))
    ids=copy(q.index_map[])
    kinds=[v.kind for v in q.encoded[].params]
    sizes=[v.size for v in q.encoded[].params]
    updatedata!(q;strength=ones(10,15))
    @test ids==q.index_map[] && kinds==[v.kind for v in q.encoded[].params]
    @test sizes!=[v.size for v in q.encoded[].params] && all(v -> v.size==0.8,q.encoded[].params)
    deletematrix!(p)
end
