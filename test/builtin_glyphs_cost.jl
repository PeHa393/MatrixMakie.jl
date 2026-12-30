using GLMakie, MatrixMakie, Test
import CairoMakie
GLMakie.activate!()
include("../examples/phase6_common.jl")
include("phase6s_mix.jl")
const MM = MatrixMakie

function measure(fn, name)
    first = @timed fn()
    runs = [@timed(fn()) for _ in 1:7]
    println(name," cold_ms=",1000 * first.time," cold_bytes=",first.bytes,
        " median_ms=",1000 * sort(getproperty.(runs,:time))[4],
        " median_bytes=",sort(getproperty.(runs,:bytes))[4])
    last(runs).value
end

# All candidates use the same local commands and palette. Only path construction varies.
function trial(mode)
    cache=Dict{Tuple{Float64,Float64,Bool},BezierPath}()
    function draw(pen;fraction,color)
        pen.index==1 && empty!(cache)
        disk = mode===:new ? BezierPath([MM.unit_arc(0,2π),ClosePath()]) : MM.UNIT_DISK
        key = (fraction,π/2,true)
        path = if fraction==1
            disk
        elseif mode===:bounded && (length(cache)<64 || haskey(cache,key))
            get!(() -> MM.sector_path(key...), cache, key)
        else
            MM.sector_path(key...)
        end
        poly!(pen,path;scale=0.8cs,color)
        lines!(pen,disk;scale=0.8cs,color,linewidth=1)
    end
end

function compare(A, name, dir)
    encode=(fraction=Source(:value,abs)=>Scale(domain=(0,1)),
            color=Source(:value,sign)=>Levels(-1=>:firebrick3,1=>:steelblue4))
    ref=nothing
    pixels=nothing
    for mode in (:new,:unit,:bounded,:builtin)
        println("case=",name," mode=",mode," unique=",length(unique(abs.(A))))
        glyph=mode===:builtin ? Sector() : trial(mode)
        built=@timed matrixplot(A;glyph,encode,axis=(limits=(0,11,0,11),width=638,height=660),
                               figure=(size=(638,660),figure_padding=0),matrixticks=false)
        f,a,p=built.value
        hidedecorations!(a)
        hidespines!(a)
        println("build_ms=",1000 * built.time," bytes=",built.bytes)
        screen6s(f) do screen
            @test Tuple(a.scene.viewport[].widths)==(638,660)
            println("batches=",length(p.batches[])," GL unit=",screen.px_per_unit[])
            @test length(p.batches[])==2
            localbuild()=MM.glyph_batches(glyph,p.geometry[],p.encoded[],p.pixel_scale[],:auto)
            batches=measure(localbuild,"prepare")
            signature=[(b.paths,b.colors,b.widths,b.indices,b.positions) for b in batches]
            isnothing(ref) && (ref=signature)
            @test signature==ref
            img=measure("GL notify+readback") do
                notifydata!(p)
                Makie.colorbuffer(screen)
            end
            isnothing(pixels) && (pixels=copy(img))
            @test pixels==img
            for ext in ("svg","pdf")
                file=joinpath(dir,"$name-$mode.$ext")
                measure(ext) do
                    save(file,f;backend=CairoMakie,pt_per_unit=0.75,px_per_unit=1.5)
                end
                println(ext," bytes=",filesize(file))
            end
        end
        deletematrix!(p)
    end
end

@testset "Built-in batch counts and cost" begin
    dir=mkpath(joinpath(@__DIR__,"../notebooks/plan/figure","glyphs-cost-$(time_ns())"))
    @show dir VERSION pkgversion(Makie) pkgversion(GLMakie) pkgversion(CairoMakie)
    for g in (Sector(),Bar(),Lollipop(),Dial())
        counts=Int[]
        for n in (1,4,11)
            D=MatrixData(ones(n,n))
            positions=vec(collect(CartesianIndices(D.value)))
            params=fill(MM.defaults(g),n*n)
            batches=MM.glyph_batches(g,MatrixLayout(D),(cells=positions,params=params),Vec2d(58,60),:auto)
            push!(counts,length(batches))
            @test all(b->b.indices==1:n*n,batches)
        end
        println(g," 1,16,121 cells batches=",counts)
        @test allequal(counts)
    end
    compare(R,"correlation",dir)
    compare(reshape(collect(1:121)./122,11,11),"continuous",dir)
    for reuse in (false,true)
        measure("121 half arcs reuse=$reuse") do
            [reuse ? MM.DIAL_ARC : BezierPath([MM.unit_arc(0,π)]) for _ in 1:121]
        end
    end
end
