using GLMakie, Test, SparseArrays, MatrixMakie
import Makie, CairoMakie
GLMakie.activate!()
include("../examples/phase4_common.jl")
include("../examples/phase7_viewport.jl")
include("phase6s_mix.jl")
include("phase6s_picks.jl")
include("phase7_d4.jl")
const MM = MatrixMakie
save7(img,name) = save4(img,name;prefix="phase7")

function export7(f,name)
    dir = joinpath(@__DIR__,"..","notebooks","plan","figure")
    mktempdir(dir) do tmp
        for ext in ("svg","pdf")
            base = "phase7-$name"
            output = joinpath(dir,"$base.$ext")
            path = joinpath(tmp,"$base.$ext")
            Makie.save(path,f;backend=CairoMakie,px_per_unit=1)
            if isfile(output) && read(output)!=read(path)
                output = joinpath(dir,"$base-$(time_ns()).$ext")
            end
            isfile(output) || cp(path,output)
            println(normpath(output)," bytes=",filesize(output))
        end
    end
end

function cross7()
    D = MatrixData([1 2 3;4 5 6])
    L = MatrixLayout(D;colgroups=[:a,:b,:b],colgap=0.2)
    f,a,p = matrixplot(D;layout=L,glyph=bridge6s!,encode=(curve=true,),mask=c->c.i==c.j==1,
                       axis=(width=640,height=300,),figure=(size=(800,440),))
    dots = matrixplot!(p;glyph=Bubble(),mask=Nonzero(:value),encode=(size=0.15,color=:steelblue))
    overlay(pen) = scatter!(pen,120,0;markersize=20,color=:orange)
    top = matrixplot!(p;glyph=overlay,mask=c->c.i==c.j==1,visible=false)
    screen6s(f) do screen
        for (name,left) in (("gap",0.0),("stroke",1.001),("arc-pan",1.05),("overlap",1.05))
            Makie.xlims!(a,left,left+3.2)
            Makie.update!(top;visible=name=="overlap")
            before = nothing
            for allow in (false,true)
                for layer in (p,dots,top)
                    Makie.update!(layer.attributes;allow_culling=allow)
                end
                gl = copy(Makie.colorbuffer(screen))
                @test p.index_map[]==[1,1]
                @test length(dots.index_map[])==(allow && left>1.01 ? 4 : 6)
                println(name," allow=",allow," axis=",a.finallimits[]," dots=",dots.index_map[]," GL=",screen.px_per_unit[])
                if name in ("gap","stroke")
                    sample6s(p,1,1,name=="gap" ? 102 : 103,-45,Makie.Lines;position=nothing)
                    sample6s(p,1,1,106,-45,nothing;position=nothing)
                end
                if name=="overlap"
                    sample6s(p,1,1,120,0,Makie.Scatter;owner=top,position=nothing)
                else
                    sample6s(p,1,1,120,0,Makie.Lines;position=nothing)
                end
                suffix = allow ? name : "$name-full"
                save7(gl,suffix)
                cairo = copy(Makie.colorbuffer(f;backend=CairoMakie,px_per_unit=1))
                save7(cairo,"$suffix-cairo")
                name=="arc-pan" && export7(f,suffix)
                if allow
                    @test before[1] == gl
                    @test before[2] == cairo
                else
                    before = (gl,cairo)
                end
            end
        end
        old = first(p.plots)
        Makie.update!(p;encode=(curve=false,))
        Makie.colorbuffer(screen)
        @test !haskey(p.context[].picks,old)
        sample6s(p,1,1,120,0,Makie.Scatter;owner=top,position=nothing)
        delete!(a,top)
        Makie.colorbuffer(screen)
        sample6s(p,1,1,120,0,Makie.Scatter;position=nothing)
        Makie.update!(p;encode=(curve=true,))
        q = matrixplot!(p;glyph=overlay,mask=c->c.i==c.j==1)
        Makie.colorbuffer(screen)
        sample6s(p,1,1,120,0,Makie.Scatter;owner=q,position=nothing)
        deletematrix!(p)
        @test isempty(p.context[].picks)
    end
end

function storage7()
    S = sparse([2],[2],[0],2,3)
    f,a,p = matrixplot(S;glyph=Bubble(),mask=Where(c->c.i==c.j==2),
                       encode=(color=Source(:value;scope=:stored)=>identity,))
    screen6s(f) do screen
        for A in (S,dropzeros!(copy(S)),S)
            updatedata!(p,A)
            Makie.colorbuffer(screen)
            sample6s(p,2,2,0,0,nnz(A)>0 ? Makie.Scatter : nothing)
        end
        dropzeros!(S)
        notifydata!(p)
        Makie.colorbuffer(screen)
        sample6s(p,2,2,0,0,nothing)
        Makie.update!(p;mask=Nonzero(:value))
        for (i,j) in ((1,1),(2,3))
            S[1,1] = 0
            S[i,j] = 2
            notifydata!(p,:value)
            Makie.colorbuffer(screen)
            sample6s(p,i,j,0,0,Makie.Scatter)
            j==3 && sample6s(p,1,1,0,0,nothing)
        end
    end
end

function e1gl()
    f,a,p,bar = viewport7()
    screen = GLMakie.Screen(visible=true,scalefactor=1)
    try
        display(screen,f)
        _,R = correlation_example()
        rules,ticks = p.rules[],bar.ticks[]
        for (name,limits) in pairs(e1frames)
            if name in (:full,:resize)
                target = name==:full ? 440 : 550
                GLMakie.GLFW.SetWindowSize(screen.glscreen,880,size(f.scene)[2]+target-a.scene.viewport[].widths[2])
                sleep(0.35)
            end
            Makie.limits!(a,limits...)
            img = copy(Makie.colorbuffer(screen))
            w,h = a.scene.viewport[].widths
            x1,x2,y1,y2 = limits
            sx,sy = w/(x2-x1),h/(y2-y1)
            @test (w,h)==(660,name==:full ? 440 : 550)
            @test p.rules[]===rules && MM.domain(rules.color.prepared)==(-0.87,1)
            @test bar.ticks[]==ticks && bar.blockscene.visible[]
            ids = [i+11*(j-1) for j in x1+1:x2 for i in 12-y2:11-y1]
            @test ids==p.index_map[]==only(p.batch_indices[])
            for (k,id) in enumerate(ids)
                i,j = Tuple(CartesianIndices(R)[id])
                @test p.diameters[][k] ≈ Vec2f(0.8sqrt(abs(R[id]))*min(sx,sy)) atol=0.001
                @test cellcenter(p,i,j;space=:pixel) ≈ Point2d((j-0.5-x1)*sx,(11.5-i-y1)*sy) atol=0.001
                @test p.marker_colors[][k] ≈ (R[id]+0.87)/1.87
            end
            i = x1+1
            xy = cellcenter(p,i,i;space=:figure)
            x,y = round.(Int,xy)
            y = size(img,1)-y
            d = 0.8min(sx,sy)
            ink(pt) = RGBf(pt).g < 0.6
            r = floor(Int,min(sx,sy)/2)-1
            span = (count(ink,img[y,x-r:x+r]),count(ink,img[y-r:y+r,x]))
            @test all(s->abs(s-d)<=2,span)
            println(name," GLFW scale=",screen.px_per_unit[]," area=",a.scene.viewport[]," limits=",a.finallimits[],
                    " required=",length(ids)," work=",p.channels[].work," d=",d," ink=",span," ticks=",ticks)
            sample6s(p,i,i,0,0,Makie.Scatter)
            sample6s(p,i,i,0.45sx,0.45sy,nothing)
            name==:b && sample6s(p,1,6,0,0,Makie.Scatter)
            save7(img,"e1-gl-$name")
        end
    finally
        GLMakie.destroy!(screen)
    end
end

function large7()
    @assert Sys.free_memory()>2^30
    for K in (5,20,80)
        A = sparse7(1000,K)
        ids = list7(1000,K)
        println("B=1000 K=",K," nnz=",nnz(A)," first=",first(ids)," last=",last(ids),
                " sum=",sum(ids)," bytes=",Base.summarysize(A))
        f,a,p = sparse_chart7(A)
        screen6s(f) do screen
            @test MM.domain(p.rules[].color.prepared)==(0,10)
            child = only(p.plots)
            firstfull = copy(Makie.colorbuffer(screen))
            for (name,n) in ((:full,1000K),(:mid,9K),(:a,K),(:b,K),(:empty,0),(:a,K),(:full,1000K))
                limits = d4frames[name]
                t = @timed begin
                    a.limits[] = limits
                    Makie.colorbuffer(screen)
                end
                @test Tuple(a.scene.viewport[].widths)==(1000,500)
                name===:full && @test t.value==firstfull
                @test only(p.plots)===child
                @test check7(p,ids,limits)==n
                println(name," refresh_bytes=",t.bytes," area=",a.scene.viewport[]," ppu=",screen.px_per_unit[])
                if name==:a
                    sample6s(p,1,1,0,0,Makie.Scatter)
                    sample6s(p,9,11,0,0,nothing)
                    sample6s(p,10,12,0,0,nothing)
                elseif name==:b
                    hit = sample6s(p,11,741,0,0,Makie.Scatter)
                    @test hit.cell.value==3 && p.index_map[][hit.index]==7400011
                elseif name==:empty
                    sample6s(p,1,21,0,0,nothing)
                end
                K==80 && save7(t.value,"d4-gl-$name")
            end
            updatedata!(p,dropzeros!(copy(A)))
            @test p.channels[].work.slots==1000K && p.index_map[]==ids
            @test MM.domain(p.rules[].color.prepared)==(0,10)
            Makie.update!(p;encode=(size=0.7cs+1.5px,color=Source(:value;scope=:nonzero)=>identity))
            @test MM.domain(p.rules[].color.prepared)==(2,10)
        end
    end
end

@show VERSION pkgversion(Makie) pkgversion(GLMakie) pkgversion(CairoMakie)
if only(ARGS)=="--small"
    @testset "7.3c D11" cross7()
    @testset "7.3c Storage picks" storage7()
    @testset "7.4 E1" e1gl()
elseif only(ARGS)=="--trial"
    @testset "7.4 D4 trials" trials7()
elseif only(ARGS)=="--large"
    @testset "7.4 D4" large7()
else
    error("expected --small, --trial or --large")
end
