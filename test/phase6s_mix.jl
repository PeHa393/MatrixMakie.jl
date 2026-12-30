using GLMakie, MatrixMakie, Test
import Makie
if abspath(PROGRAM_FILE)==@__FILE__
    include("../examples/save4.jl")
end

function wedge6(u)
    arc=Makie.EllipticalArc(0,0,0.5,0.5,0,π/2,π/2-2π*u)
    Makie.BezierPath([Makie.MoveTo(0,0),arc,Makie.ClosePath()])
end

function mix6!(pen;shape)
    marker=(Makie.Circle,Makie.Rect,wedge6(0.25))[shape]
    Makie.scatter!(pen,0,0;marker,markersize=0.8cs,color=:steelblue4)
end

function screen6s(run,f)
    screen=GLMakie.Screen(visible=false,scalefactor=1)
    try
        display(screen,f)
        Makie.colorbuffer(screen)
        run(screen)
    finally
        GLMakie.destroy!(screen)
    end
end

function mixed6s(before=false)
    f,a,p=matrixplot([1 3];glyph=mix6!,encode=(shape=c->c.value,),matrixticks=false,
        axis=(width=300,height=150,),figure=(size=(300,150),figure_padding=0))
    hidedecorations!(a)
    hidespines!(a)
    screen6s(f) do screen
        @test Tuple(a.scene.viewport[].widths)==(300,150)
        @test screen.px_per_unit[]==1
        function probe(values,name="")
            img=Makie.colorbuffer(screen)
            isempty(name) || save4(img,name;prefix="phase6s")
            bits=map(eachindex(values)) do j
                center=cellcenter(p,1,j;space=:figure)
                join(map(((20,20),(-25,-20),(52,52))) do off
                    xy=center .+ off
                    x,y=round.(Int,xy)
                    ink=RGBf(img[end-y,x])!=RGBf(1,1,1)
                    native,k=Makie.pick(a.scene,xy)
                    events(a).mouseposition[]=Tuple(xy)
                    hit=pickcell(p)
                    if !before
                        @test ink == !isnothing(hit)
                        if ink
                            @test native===hit.plot && hit.index==k && hit.layer===p
                            @test (hit.cell.i,hit.cell.j,hit.cell.value)==(1,j,values[j])
                        end
                    end
                    Int(ink)
                end)
            end
            expected=[("110","111","100","000")[v] for v in values]
            println("GL ",values," pixels=",bits," expected=",expected," ids=",p.batch_indices[])
            if before
                @test bits!=expected
            else
                @test bits==expected
            end
        end
        probe([1,3],before ? "mix-before" : "mix-fixed")
        before && return
        for i in 1:3, j in 1:3
            old=copy(p.plots)
            updatedata!(p,[i j])
            probe([i,j],(i,j)==(3,1) ? "mix-reversed" : "")
            @test length(p.plots)==(i==j ? 1 : 2)
            @test all(q->q in p.plots || !haskey(p.context[].picks,q),old)
        end
        for (key,empty,restore) in ((:visible,false,true),(:mask,Where(_->false),nothing))
            Makie.update!(p;key=>empty)
            probe([4,4])
            Makie.update!(p;key=>restore)
            probe([3,3])
        end
        A=repeat([1 3 2],1,2)
        a.width=6*150
        resize!(f,6*150,150)
        updatedata!(p,A)
        probe(vec(A),"rebuild")
        @test length(p.plots)==3
        ctx=p.context[]
        deletematrix!(p)
        @test isempty(ctx.picks)
    end
end

if abspath(PROGRAM_FILE)==@__FILE__
    @testset "6S GL single-layer marker compatibility" mixed6s("--before" in ARGS)
end
