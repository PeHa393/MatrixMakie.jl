function arc_error7(b)
    maximum(b.paths) do (path,s)
        pts = MM.flatten_path(path,s)[2:end-1]
        maximum(s/2-hypot(((u+v)/2)...) for (u,v) in zip(pts,Iterators.drop(pts,1)))
    end
end

function templates7(n)
    GP.budget[] = 12
    value(t) = 0.26 + 0.035t
    encode = (r=c->c.value,color=:steelblue4)
    for m in (1,6)
        A = [value(mod(j-1,n)) for i in 1:m, j in 1:27]
        f,a,p = matrixplot(A;glyph=sector6s!,encode,matrixticks=false,
            axis=(width=972,height=58m,),figure=(size=(1100,58m+120),))
        hidedecorations!(a)
        before = atlas7()
        screen6s(f) do screen
            wrapper = only(p.plots)
            firstchoice = n>8 ? :variable : :marker
            @test wrapper.path_choice[]==firstchoice
            println("templates=",n," cells=",length(A)," admitted=",length(GP.admitted),
                    " atlas_delta=",atlas7()-before," choice=",firstchoice," scale=",screen.px_per_unit[])
            native = only(wrapper.plots)
            previous = atlas7()
            switches = 0
            for step in 0:14
                # Pan changes the set on screen. A custom path retains the entire layer.
                t = @timed begin
                    if step<=5
                        Makie.xlims!(a,step,step+6)
                    else
                        updatedata!(p,A .+ 0.001*(step-5))
                    end
                    Makie.colorbuffer(screen)
                end
                leaf = only(wrapper.plots)
                switches += leaf!==native
                native = leaf
                choice = wrapper.path_choice[]
                delta = atlas7()-previous
                previous = atlas7()
                @test length(GP.admitted)<=12
                @test switches<=1
                (step<=5 || choice!==:marker) && @test delta==0
                col = min(step,5)+2
                events(a).mouseposition[] = Tuple(cellcenter(p,1,col;space=:figure) .+ (2,8))
                hit = pickcell(p)
                @test hit.plot===leaf && hit.cell.j==col
                err = arc_error7(only(p.batches[]))
                @test err<=0.1
                println((;n,m,step,choice,delta,admitted=length(GP.admitted),child=objectid(leaf),
                         ms=1000t.time,bytes=t.bytes,err,col,switches))
                n==8 && m==6 && step==3 && save4(t.value,"atlas-replay";prefix="phase7")
            end
        end
        # A fresh figure sees the same process budget, including its legend and second layer.
        n==1 && m==1 && shared7(A,encode)
    end
end

function shared7(A,encode)
    start = length(GP.admitted)
    f,a,p = matrixplot(A;glyph=sector6s!,encode,matrixticks=false)
    q = matrixplot!(p;glyph=sector6s!,encode)
    key = matrixlegend(f[1,2],p,GlyphLegend(;samples=[(r=first(A),color=:steelblue4)]))
    screen6s(f) do screen
        @test length(GP.admitted)==start
        @test all(x->only(x.plots).path_choice[]===:marker,(p,q))
        @test only(key.entries).params.r==first(A)
        n = atlas7()
        notifydata!(p)
        Makie.colorbuffer(screen)
        @test atlas7()==n
        println("shared atlas admitted=",start," delta=",atlas7()-n)
        # Simulate a conflicting entry in this test process's admission table only.
        b = only(p.batches[])
        hash = Makie.fast_stable_hash(GP.marker_path(first(b.paths)[1]))
        original = GP.admitted[hash]
        try
            GP.admitted[hash] = sector_path(0.82)
            @test GP.strategy(b,:pending)==:collision
            @test_throws "cannot verify" GP.strategy(MM.GlyphBatch(kind=:fillpath,paths=b.paths,mode=:path),:pending)
        finally
            GP.admitted[hash] = original
        end
    end
end

function pan7()
    # Supply an explicit moving mask to change the batch even for unbounded custom paths.
    A = reshape([0.26+0.035i for i in [1;1:9;1:8]],1,:)
    mask(left) = Where(c->left<c.j<=left+9)
    f,a,p = matrixplot(A;glyph=sector6s!,encode=(r=c->c.value,color=:steelblue4),
        mask=mask(0),matrixticks=false,axis=(limits=(0,9,0,1),width=540,height=80,))
    hidedecorations!(a)
    screen6s(f) do screen
        count0 = atlas7()
        child = only(only(p.plots).plots)
        @test only(p.plots).path_choice[]===:marker
        for left in [1:9;8:-1:0]
            t = @timed begin
                a.limits[] = (left,left+9,0,1)
                Makie.update!(p;mask=mask(left))
                Makie.colorbuffer(screen)
            end
            wrapper = only(p.plots)
            @test wrapper.path_choice[]===:variable && atlas7()==count0
            leaf = only(wrapper.plots)
            @test (leaf!==child)==(left==1 && child isa Makie.Scatter)
            child = leaf
            events(a).mouseposition[] = Tuple(cellcenter(p,1,left+2;space=:figure) .+ (2,8))
            hit = pickcell(p)
            @test hit.plot===leaf && hit.cell.j==left+2
            println("pan left=",left," distinct=",length(unique(A[:,left+1:left+9])),
                    " choice=",wrapper.path_choice[]," child=",objectid(leaf)," delta=",atlas7()-count0,
                    " ms=",1000t.time," bytes=",t.bytes," hit=",hit.cell.j)
        end
    end
end

function saves7(native)
    if native
        f = Figure(size=(460,280))
        a = Axis(f[1,1],limits=(0,2,0,1))
        p = scatter!(a,[Point2f(0.5,0.5),Point2f(1.5,0.5)];markersize=30)
    else
        f,a,p = plain6s([0.7 0.25],combined6s!;encode=signed6)
    end
    listeners(x) = length(Makie.Observables.listeners(x))
    stats() = (viewport=listeners(a.scene.viewport),limits=listeners(a.finallimits))
    state() = (screens=string.(typeof.(a.scene.current_screens)),listeners=stats(),peak=Sys.maxrss(),
               live=Base.gc_live_bytes())
    screen6s(f) do screen
        baseline = stats()
        firstframe = copy(Makie.colorbuffer(screen))
        println("native=",native," start ",state())
        mktempdir() do dir
            for i in 1:5
                t = @timed for ext in ("png","svg","pdf")
                    Makie.save(joinpath(dir,"$i.$ext"),f;backend=CairoMakie,px_per_unit=1)
                end
                img = Makie.colorbuffer(screen)
                @test firstframe==img && stats()==baseline && Makie.getscreen(a.scene)===screen
                if native
                    xy = Makie.project(a.scene,Point2f(0.5,0.5)) .+ a.scene.viewport[].origin
                    @test first(Makie.pick(a.scene,xy))===p
                else
                    events(a).mouseposition[] = Tuple(cellcenter(p,1,1;space=:figure) .+ (8,26))
                    @test pickcell(p).cell.j==1
                    i==5 && save4(img,"roundtrip";prefix="phase7")
                end
                GC.gc()
                println("native=",native," round=",i," ms=",1000t.time," bytes=",t.bytes," ",state())
            end
        end
    end
    GC.gc()
    println("native=",native," after destroy ",state())
end

if scenario=="save"
    @testset "7.5 Repeated exports" begin
        saves7(false)
        saves7(true)
    end
else
    @testset "7.5 Template calibration" templates7(parse(Int,scenario))
    scenario=="9" && @testset "7.5 Moving template set" pan7()
end
