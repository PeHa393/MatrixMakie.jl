function stages6!(pen;cross=false)
    Makie.poly!(pen,[(-0.4cw,-0.4ch),(0.4cw,-0.4ch),(0.4cw,0.4ch),(-0.4cw,0.4ch)];color=:steelblue4)
    Makie.scatter!(pen,0,0;markersize=0.56cs,color=:orange)
    x = cross ? 1.2cw : 0.36cw
    Makie.lines!(pen,[(-0.36cw,0),(x,0)];color=:darkgreen,linewidth=8)
    Makie.scatter!(pen,0,0;markersize=0.14cs,color=:red)
end

@testset "6.2a Local paths, polygons and projection" begin
    pen=MM.legend_pen(20,40;center=Point2d(2,3))
    pen.scale=Vec2d(20,40)
    Makie.lines!(pen,[(0.5cw,-0.2ch),(2px,0.8cs-2px)];color=:blue,linewidth=1px)
    @test only(pen.batches).positions ≈ Point2d[(2.5,2.8),(2.1,3.35)]
    Makie.poly!(pen,[(0,0),(20,0),(10,8),(20,20),(0,20),(0,0)];color=:red)
    @test length(pen.batches[2].faces)==3 && length(pen.batches[2].positions)==5
    for cmd in (Makie.poly!,Makie.lines!)
        @test_throws ArgumentError cmd(pen,[(1,2),(NaN,1),(2,1)];color=:red)
        @test_throws ArgumentError cmd(pen,[(1,2,3),(2,1,3)];color=:red)
        @test_throws MethodError cmd(pen,[(1,2)];color=:red,unsupported=0)
        cmd(pen,Tuple[];color=:red)
    end
    @test_throws ArgumentError Makie.lines!(pen,[(0,0),(1,0)];color=:blue,linewidth=-1)
    Makie.poly!(pen,[(0,0),(0,1),(0,2)];color=:red)
    @test length(pen.batches)==2
    for size in (20,50)
        @test MM.resolve(0.8cs-2px,MM.legend_pen(size,size))==0.8size-2
    end
    for glyph in (sector6!,bar6!,stick6!)
        blank=MM.legend_pen(60,60)
        glyph(blank;r=0,color=:black)
        if glyph===sector6!
            @test isempty(blank.batches)
        elseif glyph===bar6!
            @test only(blank.batches).kind===:line
        else
            @test only(last(blank.batches).positions)==Point2d(0)
        end
    end
end

@testset "6.2b Repeated phases, empty batches, visibility and overlap" begin
    for n in (3,12)
        f,a,p=matrixplot(ones(2,n);glyph=stages6!,axis=(width=100n,height=200,),
                         figure=(size=(100n+100,300),))
        img=render6(f)
        @test length(p.plots)==4
        @test [b.kind for b in p.batches[]]==[:mesh,:scatter,:path,:scatter]
        @test length.(p.batch_indices[])==[8n,2n,6n-1,2n]
        @test all(iszero,p.batch_indices[][3][3:3:end])
        @test isnothing(MM.picked_cell(p.context[],p.plots[3],3))
        @test isnothing(MM.picked_cell(p.context[],p.plots[1],8n+1))
        x,y=round.(Int,cellcenter(p,1,1;space=:figure))
        for (dx,dy,color) in ((0,0,:red),(15,0,:darkgreen),(0,15,:orange),(34,10,:steelblue4))
            @test RGBf(img[end-y-dy,x+dx]) ≈ RGBf(Makie.to_color(color)) atol=0.01
        end
        key=matrixlegend(f[1,2],p,GlyphLegend(;samples=[(;)]))
        @test length(key.axis.scene.plots)==4 && !haskey(p.context[].picks,first(key.axis.scene.plots))
        Makie.update!(p;mask=Where(_->false))
        render6(f)
        @test all(isempty,p.batch_indices[])
        Makie.update!(p;mask=nothing)
        @test length.(p.batch_indices[])==[8n,2n,6n-1,2n]
        delete!(key)
        old=p.plots[1]
        Makie.update!(p;glyph=stick6!,encode=(r=1,color=:blue))
        @test !haskey(p.context[].picks,old)
        deletematrix!(p)
    end
    # A wide outline can cover a previous cell even when the marker centers are far apart.
    pen=MM.legend_pen(100,100)
    Makie.scatter!(pen,0,0;markersize=10,color=:blue)
    Makie.lines!(pen,[(40,-20),(40,20)];color=:green,linewidth=8)
    pen.stage=0
    Makie.scatter!(pen,55,0;markersize=10,strokewidth=16,color=:red)
    @test length(pen.batches)==3
end

@testset "6.2c B1 B2 B3 two actual projections" begin
    @test count(>(0),R)==61 && count(<(0),R)==60 && count(==(1),R)==11
    for glyph in (sector6!,bar6!,stick6!), (w,h) in ((58,60),(84,44))
        f,a,p=shape_chart(glyph;w=11w,h=11h)
        render6(f)
        @test Tuple(a.scene.viewport[].widths)==(11w,11h)
        @test length(p.plots)==(glyph===sector6! ? 1 : 2)
        b=first(p.batches[])
        @test b.indices==1:121
        for k in 1:121
            i,j=Tuple(CartesianIndices(R)[k])
            r=R[k]
            center=Point2d((j-0.5)*w,(11.5-i)*h)
            offset(x)=Makie.project(a.scene,x)-center
            color=Makie.to_color(r>0 ? :steelblue4 : :firebrick3)
            if glyph===sector6!
                indices=findall(==(k),b.vertices)
                vs=offset.(b.positions[indices])
                if r!=1
                    @test first(vs) ≈ Point2d(0) atol=0.001
                    popfirst!(vs)
                end
                radius=0.4min(w,h)
                @test all(v -> abs(hypot(v...)-radius)<0.001,vs)
                @test first(vs) ≈ Point2d(0,radius) atol=0.001
                angle=2π*abs(r)
                n=length(vs)-(r!=1)
                @test last(vs) ≈ Point2d(radius .* sincos(r==1 ? angle*(1-1/n) : angle)) atol=0.001
                @test radius*(1-cos(angle/(2n)))<=0.5
                @test all(==(color),b.colors[indices])
            elseif glyph===bar6!
                @test b.markers[k] === Makie.Rect
                @test offset(b.positions[k]) ≈ Point2d(0,0.2r*h) atol=0.001
                @test b.diameters[k] ≈ Vec2d(0.6w,0.4abs(r)*h) atol=0.001
                zero=last(p.batches[])
                @test zero.widths[k]==1 && all(t -> abs(last(offset(t)))<0.001,zero.positions[2k-1:2k])
                @test b.colors[k]==color
            else
                dot=last(p.batches[])
                @test offset(b.positions[2k-1]) ≈ Point2d(0) atol=0.001
                @test offset(dot.positions[k]) ≈ Point2d(0,0.4r*h) atol=0.001
                @test dot.positions[k]==b.positions[2k] && dot.diameters[k] ≈ Vec2f(0.14min(w,h))
                @test dot.colors[k]==b.colors[k]==color
            end
        end
        deletematrix!(p)
    end
end

@testset "6.2d Weighted C1 C2 in the same viewport" begin
    D,L=weighted6()
    @test cellcenter(L,1,1)==Point2d(1,14.5)
    for (sx,sy) in ((40,24),(24,40))
        f,a,p=weighted_chart(D,L,true,15sx,15sy)
        g,b,q=weighted_chart(D,L,false,15sx,15sy)
        render6(f)
        render6(g)
        @test a.scene.viewport[]==b.scene.viewport[] && p.pixel_scale[]==q.pixel_scale[]==Vec2d(sx,sy)
        bars,line=q.batches[]
        err=0.0
        for id in 1:121
            i,j=Tuple(CartesianIndices(R)[id])
            w,h=D.colweights[j]*sx,D.rowweights[i]*sy
            x=sum(D.colweights[1:j])*sx-w/2
            y=(15-sum(D.rowweights[1:i]))*sy+h/2
            pos=Makie.project(a.scene,p.positions[][id])
            err=max(err,maximum(abs.(pos .- (x,y))))
            @test p.diameters[][id] ≈ Vec2f(0.8sqrt(abs(R[id]))*min(w,h))
            @test Makie.project(b.scene,bars.positions[id]) ≈ Point2d(x,y+0.2R[id]*h) atol=0.001
            @test bars.diameters[id] ≈ Vec2d(0.6w,0.4abs(R[id])*h) atol=0.001
            @test abs(last(Makie.project(b.scene,line.positions[2id]))-y)<0.001 && line.widths[id]==1
        end
        println("C1/C2 ",a.scene.viewport[]," maximum center error ",err)
        @test err<0.001
        for plot in (p,q)
            rules=plot.rules[]
            updatemeta!(plot;rowweights=reverse(D.rowweights))
            @test plot.rules[]===rules
            deletematrix!(plot)
        end
    end
end

@testset "6.2e B7 one dial for three legend modes" begin
    f,a,p,key=dial_chart()
    render6(f)
    @test [b.kind for b in p.batches[]]==[:path,:line,:scatter]
    @test [x.params.angle for x in key.entries] ≈ range(π,0;length=5)
    matrix=p.batches[]
    for side in (40,60)
        Makie.update!(key;cellsize=side)
        for (i,e) in enumerate(key.entries)
            arc,needle,dot=first.(e.commands)
            @test minimum(last,arc.positions)>-1e-10
            t=π*(5-i)/4
            @test last(needle.positions) ≈ Point2d(cos(t),sin(t))*0.34side
        end
        @test matrix===p.batches[]
    end
    Makie.update!(key;spec=GlyphLegend(;cells=[(2,5)],index=:original))
    D=correlations()
    updatedata!(p=>D;layout=MatrixLayout(D;rowperm=11:-1:1))
    @test only(key.entries).params.angle ≈ 0.85π
    Makie.update!(p;mask=Where(_->false),style=(glyph=(color=:red,),))
    @test only(key.entries).params.color===:red && isempty(p.index_map[])
    Makie.update!(key;spec=GlyphLegend(;samples=[(angle=0.,)]))
    @test only(key.entries).params.angle==0
    deletematrix!(p)
end
