include("../examples/phase7_sparse.jl")

# Reference list in storage-independent display order, built from block coordinates.
function list7(B,K)
    ids = Int[]
    for b in 0:B-1, c in 0:9, r in 1:8
        8c+r <= K || continue
        push!(ids, 10b+r+10B*(20mod(37b,B)+c))
    end
    return sort!(ids)
end

function expected7(ids,limits,m=10000,pad=0)
    x1,x2,y1,y2 = limits
    filter(ids) do id
        j,i = divrem(id-1,m)
        x1-pad < j+0.5 < x2+pad && y1-pad < m-i-0.5 < y2+pad
    end
end

function check7(p,ids,limits)
    m,n = size(p.binding[].data.value)
    sx,sy = p.pixel_scale[]
    # 0.35 of the shorter side plus 0.75 px radius and a 2 px AA allowance.
    pad = max(0.0,2.75/min(sx,sy)-0.15)
    centers = expected7(ids,limits,m)
    expected = expected7(ids,limits,m,pad+0.5)
    @test issubset(centers,p.index_map[])
    @test p.index_map[] == expected == only(p.batch_indices[])
    @test length(p.plots)==1 && only(p.plots) isa Makie.Scatter
    w = p.channels[].work
    @test w.candidates == length(expected) == w.hits+w.calls
    @test w.slots <= nnz(p.binding[].data.value)
    println("dims=",(m,n)," limits=",limits," scale=",(sx,sy)," ",w,
            " center=",length(centers)," extra=",length(expected)-length(centers),
            " submitted=",length(p.index_map[])," plots=",length(p.plots)," peak_rss=",Sys.maxrss())
    return length(centers)
end

function trials7()
    for B in (2,10,100), K in (5,20,80)
        A = sparse7(B,K)
        ids = list7(B,K)
        B==2 && @test ids==findall(!iszero,vec(Matrix(A)))
        t = @timed sparse_chart7(A)
        f,a,p = t.value
        @test p.binding[].data.value===A && p.index_map[]==ids
        @test MatrixMakie.domain(p.rules[].color.prepared)==(0,maximum(nonzeros(A)))
        @test p.channels[].work.slots==nnz(A)
        @test only(p.batch_indices[])==ids
        println("trial B=",B," K=",K," slots=",nnz(A)," ",p.channels[].work,
                " memory=",Base.summarysize(A)," build_bytes=",t.bytes,
                " free=",Int(Sys.free_memory())," peak_rss=",Sys.maxrss())
        @assert length(p.plots)==1 && length(ids)==B*K
        deletematrix!(p)
    end
end
