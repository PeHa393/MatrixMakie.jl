# Each scenario starts with its own GL context, cache and texture atlas.
if isempty(ARGS)
    root = dirname(@__DIR__)
    for scenario in ("work","measure","window","1","8","9","save")
        run(`$(Base.julia_cmd()) --startup-file=no --project=$root $(@__FILE__) $scenario`)
        println(scenario," exit 0")
    end
    exit()
end

using Test, GLMakie
import CairoMakie
include("../examples/phase6s_paths.jl")
include("../examples/phase7_performance.jl")
include("phase6s_mix.jl")
const MM = MatrixMakie
const GP = Base.get_extension(MM,:MatrixMakieGLExt)
atlas7() = length(Makie.get_texture_atlas().mapping)

function device7()
    for name in (:GL_RENDERER,:GL_VENDOR,:GL_VERSION)
        println(name," ",unsafe_string(GLMakie.glGetString(getproperty(GLMakie,name))))
    end
end

# Count actual storage reads with a pass-through source. Keep it out of the timed render.
mutable struct Visits7
    zeros::Int
    total::Int
end
function (counter::Visits7)(x)
    counter.zeros += iszero(x)
    counter.total += 1
    return x
end

function selection7(p,A)
    L = p.geometry[]
    rows,cols = MM.bubble_window(L,p.axis_limits[],p.pixel_scale[],p.mask[],p.rules[],p.glyph_style[])
    return selection7(A,L,rows,cols)
end

# Match encode_candidates: specialize the loop after reading dynamic Plot attributes.
function selection7(A,L,rows,cols)
    slots = Ref(0)
    n = 0
    for j in cols, i in MM.candidate_rows(A,L,rows,j,slots)
        n += 1
    end
    return n,slots[]
end

function publications7(f,a,p)
    screen6s(f) do screen
        frames = NamedTuple[]
        watcher = Makie.on(p.raw_batch_indices) do picks
            push!(frames,(;limits=a.finallimits[],work=p.channels[].work,n=length(only(picks))))
        end
        rules = p.rules[]
        for joint in (false,true), dest in (:mid,:a,:b,:empty,:a,:full)
            empty!(frames)
            if joint
                a.limits[] = d4frames[dest]
            else
                Makie.limits!(a,d4frames[dest]...)
            end
            Makie.colorbuffer(screen)
            println((;joint,dest,frames))
            @test p.rules[]===rules
            @test all(frame->frame.work.calls==0,frames)
            joint && @test length(frames)==1
        end
        Makie.off(watcher)
    end
end

function work7()
    file = joinpath(@__DIR__,"..","notebooks","plan","phase7-e8-segments-$(time_ns()).csv")
    println(normpath(file))
    open(file,"w") do io
        println(io,"k,frame,segment,rep,ms,bytes")
        function segment(fn,k,frame,name)
            for rep in 0:7
                t = @timed fn()
                println(io,join((k,frame,name,rep,1000t.time,t.bytes),','))
            end
        end
        for k in (5,20,80)
            A = sparse7(1000,k)
            f,a,p = sparse_chart7(A)
            L,meta,b = p.geometry[],p.metadata[],p.binding[]
            for scope in (:all,:stored,:nonzero), shared in (false,true)
                counts = Visits7(0,0)
                src = Source(:value,counts;scope)
                if shared
                    stats = Dict{Any,Tuple}()
                    MM.add_extrema!(stats,Scale(share=:s),src,b,meta,L)
                    d = stats[nothing]
                else
                    d = MM.domain(MM.prepare(Scale(),src,A))
                end
                implicit = Int(scope===:all)
                @test d == (scope===:nonzero ? (2,10) : (0,10))
                @test counts.total == (scope===:nonzero ? 1000k : nnz(A)+implicit)
                @test counts.zeros == (scope===:nonzero ? 0 : 1000+implicit)
                println((;k,scope,shared,slots=nnz(A),implicit,visits=counts.total,zeros=counts.zeros,
                         multiplicity=scope===:all ? length(A) : counts.total,d))
            end
            segment(k,:full,:extrema) do
                MM.prepare(Scale(),Source(:value),A)
            end
            for frame in (k==80 ? keys(d4frames) : (:full,))
                Makie.limits!(a,d4frames[frame]...)
                w = p.channels[].work
                @test selection7(p,A)==(w.candidates,w.slots)
                @test (@inferred selection7(A,L,w.rows,w.cols)) == (w.candidates,w.slots)
                segment(k,frame,:selection) do
                    selection7(p,A)
                end
                segment(k,frame,:selection_encode) do
                    MM.encode_cells(Bubble(),b.data,meta.values,L,p.mask[],p.rules[],w.rows,w.cols)
                end
                segment(k,frame,:style) do
                    MM.style_cells(Bubble(),p.channels[],p.glyph_style[],nothing)
                end
                segment(k,frame,:geometry) do
                    MM.glyph_batches(Bubble(),L,p.encoded[],p.pixel_scale[],:auto)
                end
            end
            if k==80
                a.limits[] = d4frames.full
                publications7(f,a,p)
            end
            deletematrix!(p)
        end
    end
end

function measure7()
    revision = Ref(0)
    function audit(p,op,frame)
        op===:build && (revision[]=0)
        op in (:replace,:notify) && (revision[]+=1)
        op===:display && device7()
        @assert p.binding[].revision==revision[]==p.binding[].versions.value==p.rules[].color.version
        @assert MM.domain(p.rules[].color.prepared)==(0,10)
        w = p.channels[].work
        b = only(p.batches[])
        n = length(only(p.batch_indices[]))
        @assert n==length(p.index_map[])==length(b.positions)==length(b.indices)==w.candidates
        @assert p.index_map[]==b.indices && length(p.plots)==1
        prepare = op in (:build,:replace,:notify)
        visit = prepare || op in (:mid,:a,:b,:empty,:return_a,:reset)
        draw = visit || op===:resize
        @assert !prepare || w.calls==n
        @assert !visit || prepare || w.calls==0
        stored = nnz(p.binding[].data.value)
        return (;version=revision[],preparations=Int(prepare),stat_slots=prepare ? stored : 0,
            implicit=Int(prepare),multiplicity=prepare ? 200000000 : 0,
            r1=first(w.rows),r2=last(w.rows),c1=first(w.cols),c2=last(w.cols),
            columns=visit ? length(w.cols) : 0,slots=visit ? w.slots : 0,
            candidates=visit ? w.candidates : 0,predicates=0,selected=visit ? n : 0,
            encodes=visit ? w.calls : 0,reuse=visit ? w.hits : 0,skips=0,
            resident=w.resident,glyphs=draw ? n : 0,commands=n,vertices=n,
            batches=Int(n>0),plots=length(p.plots),active=Int(n>0 && only(p.plots).visible[]),
            picks=n,peak_rss=Sys.maxrss())
    end
    rows = performance7(audit)
    @test all(r->r.marks==r.picks,rows)
    @test all(r->r.op!==:empty || r.slots==r.picks==r.active==0,rows)
    @test all(r->r.op!==:b || r.reuse==80,rows)
    report7(rows)
end

@show VERSION pkgversion(Makie) pkgversion(GLMakie) pkgversion(CairoMakie) pkgversion(SparseArrays)
@show Sys.CPU_NAME Threads.nthreads() Int(Sys.total_memory()) Int(Sys.free_memory())
scenario = only(ARGS)
if scenario=="work"
    @testset "7.4 E8 work" work7()
elseif scenario=="measure"
    @testset "7.4 E8 samples" measure7()
elseif scenario=="window"
    @testset "7.4 E8 window only" begin
        f,a,p = sparse_chart7(sparse7(1000,80))
        screen6s(f) do screen
            rules,channels,limits = p.rules[],p.channels[],a.finallimits[]
            for rep in 0:7
                t = @timed begin
                    resize!(screen,1280,660)
                    Makie.colorbuffer(screen)
                end
                @test size(t.value)==(660,1280)
                @test a.finallimits[]==limits && p.rules[]===rules && p.channels[]===channels
                println((;rep,ms=1000t.time,bytes=t.bytes,area=a.scene.viewport[],marks=length(p.index_map[])))
                resize!(screen,1180,660)
                @test size(Makie.colorbuffer(screen))==(660,1180)
            end
        end
    end
else
    include("phase7_resources.jl")
end
