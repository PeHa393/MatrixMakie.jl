# Each comparison starts with a fresh backend and a fresh shared atlas.
if isempty(ARGS)
    root=dirname(@__DIR__)
    for variant in ("old","dense","path","updates")
        run(`$(Base.julia_cmd()) --startup-file=no --project=$root $(@__FILE__) $variant`)
        println(variant," exit 0")
    end
    exit()
end
using GLMakie, Test
import CairoMakie
GLMakie.activate!()
include("../examples/phase6s_paths.jl")
include("phase6s_baseline.jl")
include("phase6s_mix.jl")
const MM=MatrixMakie
const GLPaths=Base.get_extension(MM,:MatrixMakieGLExt)
atlas_size()=length(Makie.get_texture_atlas().mapping)

function measure6s(fn,name)
    cold=@timed fn()
    samples=[@timed(fn()) for _ in 1:7]
    ms=[round(x.time*1000;digits=3) for x in samples]
    println(name," first_ms=",round(cold.time*1000;digits=3)," first_bytes=",cold.bytes,
            " ms=",ms," median_ms=",sort(ms)[4]," allocated=",getproperty.(samples,:bytes))
    return last(samples).value
end

function compare6s(variant)
    glyph=variant=="old" ? legacy6! : variant=="dense" ? dense6! : sector6s!
    for (w,h) in ((638,660),(924,484))
        println("variant=",variant," projection=",(w,h))
        start=atlas_size()
        built=@timed shape_chart(glyph;w,h)
        f,a,p=built.value
        println("build_ms=",built.time*1000," bytes=",built.bytes)
        firstframe=@timed begin
            screen=display(GLMakie.Screen(visible=false,scalefactor=1),f)
            Makie.colorbuffer(screen)
        end
        try
            println("first display+readback ms=",firstframe.time*1000," bytes=",firstframe.bytes,
                    " viewport=",a.scene.viewport[]," GL unit=",screen.px_per_unit[],
                    " atlas incl text=",atlas_size()-start)
            @test Tuple(a.scene.viewport[].widths)==(w,h)
            plots=Makie.collect_atomic_plots(p)
            native=only(plots)
            mesh=native[1][]
            println("plots=",length(plots)," vertices=",length(Makie.GeometryBasics.coordinates(mesh)),
                    " faces=",length(Makie.GeometryBasics.faces(mesh))," admitted=",length(GLPaths.admitted))
            n=atlas_size()
            measure6s("local geometry") do
                MM.glyph_batches(glyph,p.geometry[],p.encoded[],p.pixel_scale[],:auto)
            end
            if variant=="path"
                wrapper=only(p.plots)
                measure6s("GL subdivision + triangulation") do
                    GLPaths.geometry(wrapper.contours[],wrapper.color[],:variable,BezierPath[],1.)
                end
            end
            measure6s("GL notify + synchronous readback") do
                notifydata!(p)
                Makie.colorbuffer(screen)
            end
            @test only(Makie.collect_atomic_plots(p))===native
            @test n==atlas_size()
            println("GL replay atlas delta=",atlas_size()-n)
            mktempdir() do dir
                for ext in ("svg","pdf","png")
                    filename=joinpath(dir,"output.$ext")
                    measure6s(ext) do
                        Makie.save(filename,f;backend=CairoMakie,px_per_unit=2,pt_per_unit=0.75)
                    end
                    println(ext," file_bytes=",filesize(filename))
                end
            end
        finally
            GLMakie.destroy!(screen)
        end
    end
end

function stress6s()
    # Check the small allowance before trying larger input sets.
    GLPaths.budget[]=3
    angle(i,k)=0.041+i/100+k/1000
    calls=Ref(0)
    f,a,p=plain6s(fill(angle(1,1),1,4),sector6s!;side=100,
        encode=(r=c->(calls[]+=1;c.value),color=:steelblue4))
    screen6s(f) do screen
        n=atlas_size()
        previous=only(only(p.plots).plots)
        changes=0
        for k in [1,1,2,3,4,5,6,7,8,8,7,6,5,4,3,2,1]
            old=atlas_size()
            updatedata!(p,fill(angle(1,k),1,4))
            Makie.colorbuffer(screen)
            wrapper=only(p.plots)
            child=only(wrapper.plots)
            changes+=child!==previous
            previous=child
            xy=cellcenter(p,1,2;space=:figure) .+ (3,26)
            events(a).mouseposition[]=Tuple(xy)
            hit=pickcell(p)
            @test hit.plot===child && hit.cell.j==2
            @test length(GLPaths.admitted)<=3 && atlas_size()-n<=2
            @test only(p.batches[]).paths[1][1].commands[2].a2==π/2-2π*angle(1,k)
            println("finite k=",k," total=",length(GLPaths.admitted)," added=",atlas_size()-old,
                    " choice=",wrapper.path_choice[]," pick=",hit.index," original=",hit.cell.j)
        end
        @test changes==1
        @test only(p.plots).path_choice[]===:budget
    end
    paths(k)=reshape([angle(i,k) for i in 1:24],1,:)
    f,a,p=plain6s(paths(1),sector6s!;side=48,
        encode=(r=c->(calls[]+=1;c.value),color=:steelblue4))
    screen6s(f) do screen
        n=atlas_size()
        native=only(only(p.plots).plots)
        seen=Set{Float64}()
        for k in (1,2,3,4,1,2,5,6,7,8,8,7,6,5,4,3,2,1)
            old=length(seen)
            values=paths(k)
            union!(seen,values)
            updatedata!(p,values)
            Makie.colorbuffer(screen)
            events(a).mouseposition[]=Tuple(cellcenter(p,1,12;space=:figure) .+ (5,12))
            hit=pickcell(p)
            @test hit.plot===native && hit.cell.j==12
            @test atlas_size()==n
            println("24 k=",k," shapes=",length(seen)," new=",length(seen)-old," atlas_delta=",atlas_size()-n,
                    " choice=",only(p.plots).path_choice[]," pick=",hit.index)
        end
        count0=calls[]
        for z in (1,2,4,8,1)
            timed=@timed begin
                Makie.limits!(a,12-12/z,12+12/z,0.5-0.5/z,0.5+0.5/z)
                Makie.colorbuffer(screen)
            end
            @test calls[]==count0 && atlas_size()==n && only(only(p.plots).plots)===native
            b=only(p.batches[])
            path,s=b.paths[12]
            pts=MM.flatten_path(path,s)[2:end-1]
            err=maximum(s/2-hypot(((u+v)/2)...) for (u,v) in zip(pts,Iterators.drop(pts,1)))
            @test err<=0.1 && s≈38.4z
            events(a).mouseposition[]=Tuple(cellcenter(p,1,12;space=:figure) .+ (5,12))
            @test pickcell(p).cell.j==12
            println("zoom=",z," ms=",timed.time*1000," bytes=",timed.bytes," error=",err,
                    " vertices=",length(only(p.batch_indices[]))," new_encodings=",calls[]-count0,
                    " atlas_delta=",atlas_size()-n," pick=12")
        end
    end
end

@show VERSION pkgversion(Makie) pkgversion(CairoMakie) pkgversion(GLMakie) Sys.CPU_NAME Threads.nthreads()
@testset "6S costs $(only(ARGS))" begin
    only(ARGS)=="updates" ? stress6s() : compare6s(only(ARGS))
end
