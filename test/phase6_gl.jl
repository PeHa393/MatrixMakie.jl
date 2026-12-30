using GLMakie, Test
import Makie
include("../examples/phase6_interaction.jl")
include("../examples/phase6_dial.jl")
include("../examples/phase6_flow.jl")
include("../examples/phase6_relations.jl")
include("phase6_probe.jl")

function onscreen6(run,f,a)
    screen=display(GLMakie.Screen(visible=false,scalefactor=1),f)
    try
        function frame()
            img=Makie.colorbuffer(screen)
            println("frame scale=",screen.px_per_unit[]," size=",size(f.scene),
                    " viewport=",a.scene.viewport[]," limits=",a.finallimits[])
            return img
        end
        frame()
        run(frame)
    finally
        GLMakie.destroy!(screen)
    end
end

function sample6(p,i,j,dx,dy,layer,kind;origin=(i,j))
    a=p.context[].axis
    xy=cellcenter(p,i,j;space=:figure,index=:original) .+ Vec2d(dx,dy)
    events(a).mouseposition[]=Tuple(xy)
    native,k=Makie.pick(a.scene,xy)
    hit=pickcell(p)
    point=mousecell(p)
    data=cellat(p,Makie.mouseposition(a))
    println("  ",xy," ",isnothing(native) ? :none : Makie.plotkey(native)," #",k," pointer=",(i,j)," owner=",
        isnothing(hit) ? nothing : (hit.cell.i,hit.cell.j,hit.cell.value))
    @test (point.i,point.j)==(data.i,data.j)==(i,j)
    if isnothing(layer)
        @test isnothing(hit)
    else
        @test native isa kind && hit.layer===layer && hit.plot===native && hit.index==k
        @test (hit.cell.i,hit.cell.j)==origin
    end
    return hit
end

function ring6(f,frame,points,name)
    ring=scatter!(f.scene,Point2f.(points);space=:pixel,marker=Circle,markersize=9,
                  color=:transparent,strokecolor=:black,strokewidth=1.2)
    save6(frame(),name)
    delete!(f.scene,ring)
    frame()
end

@testset "6.4d GL D2/E7 stems, both caps and estimate" begin
    D=intervals6()
    f,a,p,key=interval_chart(;width=160,D)
    onscreen6(f,a) do frame
        function check(w;visible=true)
            points=Point2d[]
            for (dx,dy) in ((-0.1125w,0),(-0.225w,5),(0.225w,5),(0,0))
                hit=sample6(p,4,5,dx,dy,visible ? p : nothing,dx==0 ? Makie.Scatter : Makie.LineSegments)
                if visible
                    @test hit.cell.data==(value=1,lower=-6,upper=8)
                    push!(points,Point2d(events(a).mouseposition[]))
                end
            end
            return points
        end
        ring6(f,frame,check(160),"d2-pick")
        a.width=800
        frame()
        check(80)
        updatedata!(p=>D;layout=MatrixLayout(D;rowperm=7:-1:1,colperm=10:-1:1))
        frame()
        check(80)
        updatedata!(p=>D;layout=MatrixLayout(D))
        U=copy(D.matrices.upper)
        U[4,5]=missing
        updatedata!(p;upper=U)
        frame()
        check(80;visible=false)
        sample6(p,1,1,0.9*(-10)/28*80,0,p,Makie.Scatter)
        Makie.update!(p;mask=Where(_->false))
        frame()
        check(80;visible=false)
        Makie.update!(p;mask=nothing)
        U[4,5]=8
        notifydata!(p,:upper)
        frame()
        check(80)
        rejected6(p)
        frame()
        check(80)
    end
end

@testset "6.4d GL B1 B2 B3 and B7" begin
    for glyph in (sector6!,bar6!,stick6!,dial6!)
        f,a,p=glyph===dial6! ? dial_chart() : shape_chart(glyph;w=660,h=660)
        onscreen6(f,a) do frame
            points=Point2d[]
            for (i,s) in ((10,1),(2,-1))
                if glyph===sector6!
                    one=sample6(p,i,5,12,9,p,Makie.Mesh)
                    two=sample6(p,i,5,-6,-14,p,Makie.Mesh)
                    @test one.index!=two.index
                    sample6(p,i,5,-12,10,nothing,nothing)
                elseif glyph===bar6!
                    hit=sample6(p,i,5,8,8s,p,Makie.Scatter)
                    @test hit.index==(i==10 ? 54 : 46)
                elseif glyph===stick6!
                    for (dy,kind) in ((8s,Makie.LineSegments),(16.8s,Makie.Scatter))
                        hit=sample6(p,i,5,0,dy,p,kind)
                        @test hit.cell.i+11(hit.cell.j-1)==(i==10 ? 54 : 46)
                        push!(points,Point2d(events(a).mouseposition[]))
                    end
                else
                    sample6(p,i,5,0,24,p,Makie.Lines)
                    angle=π*(1-0.7s)/2
                    sample6(p,i,5,14cos(angle),14sin(angle),p,Makie.LineSegments)
                end
            end
            if glyph===stick6!
                ring6(f,frame,points,"b3-pick")
            elseif glyph===sector6!
                sample6(p,1,1,0,12,p,Makie.Mesh)
                Makie.update!(p;mask=Where(_->false))
                frame()
                sample6(p,1,1,0,12,nothing,nothing)
                Makie.update!(p;mask=nothing)
                frame()
                sample6(p,1,1,0,12,p,Makie.Mesh)
            end
        end
    end
end

function cross6!(pen;kind)
    if kind===:face
        Makie.poly!(pen,[(-0.25cw,-0.25ch),(1.65cw,-0.25ch),(1.65cw,0.25ch),(-0.25cw,0.25ch)];
                    color=(:steelblue,0.65))
    else
        Makie.lines!(pen,[(-0.25cw,0),(1.65cw,0)];color=:red,linewidth=10)
    end
end

function MMbounds(q)
    points=only(q.batches[]).positions
    return (extrema(first,points)...,extrema(last,points)...)
end

@testset "6.2b GL inter-cell coverage across a gap and rebuild" begin
    D=MatrixData([1 2 3;4 5 6])
    L=MatrixLayout(D;colgroups=[:a,:b,:b],colgap=0.2)
    f,a,p=matrixplot(D;layout=L,glyph=Tile(),encode=(color=:gray95,),axis=(width=640,height=300,),
                      figure=(size=(800,440),))
    q=matrixplot!(p;glyph=cross6!,mask=c->c.i==c.j==1,encode=(kind=:face,))
    r=matrixplot!(p;glyph=Bubble(),mask=c->c.i==1 && c.j==2,encode=(size=0.3,color=:orange))
    onscreen6(f,a) do frame
        @test MMbounds(q)==(0.25,2.15,1.25,1.75)
        xy = Makie.project(a.scene,Point2d(1.1,1.5)) .+ minimum(a.scene.viewport[])
        events(a).mouseposition[]=Tuple(xy)
        hit = pickcell(p)
        @test isnothing(mousecell(p)) && hit.layer===q && hit.cell.value==1
        println("gap ",xy," ",Makie.plotkey(hit.plot)," #",hit.index," owner=(1,1) pointer=nothing")
        println("D11 bounds ",MMbounds(q)," indices=",q.batch_indices[])
        sample6(p,1,2,-55,0,q,Makie.Mesh;origin=(1,1))
        sample6(p,1,2,0,0,r,Makie.Scatter)
        save6(frame(),"cross-cell")
        old=only(q.plots)
        Makie.update!(q;encode=(kind=:path,))
        frame()
        @test !haskey(p.context[].picks,old)
        sample6(p,1,2,-55,0,q,Makie.Lines;origin=(1,1))
        sample6(p,1,2,0,0,r,Makie.Scatter)
        save6(frame(),"overlap")
        Makie.update!(r;visible=false)
        frame()
        sample6(p,1,2,0,0,q,Makie.Lines;origin=(1,1))
        delete!(a,p)
        frame()
        sample6(q,1,2,0,0,q,Makie.Lines;origin=(1,1))
        delete!(a,q)
        frame()
        sample6(r,1,2,0,0,nothing,nothing)
        s=matrixplot!(r;glyph=Bubble(),encode=(size=0.33,color=:purple))
        frame()
        sample6(r,1,2,0,0,s,Makie.Scatter)
        ctx=s.context[]
        deletematrix!(r)
        @test isempty(ctx.picks)
    end
end

function ink6(p,layer,dy)
    a=p.context[].axis
    xy=cellcenter(p,1,1;space=:figure)
    for dx in -9:9, y in dy .+ (-5:5)
        plot,_=Makie.pick(a.scene,xy .+ Vec2d(dx,y))
        plot in layer.plots && return sample6(p,1,1,dx,y,layer,Makie.Text)
    end
    error("no visible text at $xy")
end

@testset "6.4d GL D1 E3 and D3" begin
    f,a,p,key,bar=flow_chart()
    onscreen6(f,a) do frame
        @test sample6(p,1,1,0,0,p,Makie.Scatter).cell.value==15
        q,r=flow_layers(p)
        frame()
        @test ink6(p,q,0).cell.value==15
        @test ink6(p,r,19).cell.value==101
        F=flow6()
        F[1,1]+=9
        updatedata!(q,flowdata(F))
        frame()
        @test ink6(p,q,0).cell.value==24 && ink6(p,r,19).cell.value==101
        F[1:2,1:2] .+= [2 -2;-2 2]
        notifydata!(p,:value)
        frame()
        @test ink6(p,q,0).cell.value==26
        Makie.update!(q;visible=false)
        frame()
        @test sample6(p,1,1,0,0,p,Makie.Scatter).cell.value==26
        updatedata!(p=>flowdata(flow6()),r=>control6() .+ 1)
        frame()
        @test ink6(p,r,19).cell.value==102
    end
    f,a,p,q,key,D=relation_chart()
    onscreen6(f,a) do frame
        sample6(p,1,1,-3,-9,q,Makie.Lines)
        sample6(p,1,2,0,0,p,Makie.Heatmap)
        sample6(p,1,2,0,-10,q,Makie.Lines)
        sample6(p,1,3,0,0,q,Makie.LineSegments)
        D.value[1,1]=:incompatible
        updatedata!(p=>D;layout=MatrixLayout(D;colperm=15:-1:1))
        frame()
        sample6(p,1,15,0,0,q,Makie.LineSegments)
        Makie.update!(q;visible=false)
        frame()
        sample6(p,1,15,0,0,p,Makie.Heatmap)
    end
    f,a,p,q,key,D=relation_chart(;strength=true)
    onscreen6(f,a) do frame
        sample6(p,1,5,0,0,nothing,nothing)
        sample6(p,1,1,0,0,q,Makie.Scatter)
        sample6(p,1,4,18,0,p,Makie.Scatter)
    end
end
