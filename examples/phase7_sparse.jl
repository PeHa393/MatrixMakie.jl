if abspath(PROGRAM_FILE) == @__FILE__
    using Pkg
    Pkg.activate(joinpath(@__DIR__, ".."))
    using CairoMakie
    include("save4.jl")
end
using SparseArrays, MatrixMakie
import Makie

function sparse7(B, K)
    I, J, V = Int[], Int[], Int[]
    for b in 0:B-1
        q = mod(37b,B)
        for t in 0:K-1
            push!(I,10b+1+mod(t,8))
            push!(J,20q+1+div(t,8))
            push!(V,2+mod(b+t,9))
        end
        push!(I,10b+9)
        push!(J,20q+11)
        push!(V,0)
    end
    A = sparse(I,J,V,10B,20B)
    @assert nnz(A) == B*(K+1) && count(!iszero, nonzeros(A)) == B*K
    return A
end

const d4frames = (full=(0,20000,0,10000), mid=(0,2000,9000,10000),
                  a=(0,20,9990,10000), b=(740,760,9980,9990),
                  empty=(20,40,9990,10000))

function sparse_ticks7(lo,hi,n)
    left,right = max(1,ceil(Int,lo+0.5)),min(n,floor(Int,hi+0.5))
    ids = left>right ? Int[] : unique(round.(Int,range(left,right;length=5)))
    return ids .- 0.5,string.(ids)
end

function sparse_chart7(A; limits=(0,size(A,2),0,size(A,1)))
    m,n = size(A)
    function rowticks(lo,hi)
        y,names = sparse_ticks7(m-hi,m-lo,m)
        return m .- reverse(y),reverse(names)
    end
    matrixplot(A; glyph=Bubble(), mask=Nonzero(:value), matrixticks=false,
        encode=(size=0.7cs+1.5px, color=:value => identity), colormap=:viridis,
        axis=(; limits, width=1000, height=500, title="Sparse associations",
               titlealign=:left, xlabel="Column", ylabel="Row",
               xticks=(lo,hi)->sparse_ticks7(lo,hi,n), yticks=rowticks,
               xticklabelspace=22.0, yticklabelspace=54.0,
               xgridvisible=false, ygridvisible=false),
        figure=(size=(1180,660),figure_padding=24))
end

if abspath(PROGRAM_FILE) == @__FILE__
    A = sparse7(1000,80)
    f,a,p = sparse_chart7(A)
    matrixlegend(f[1,2],p; source=:value)
    for (frame,limits) in pairs(d4frames)
        a.limits[] = limits
        save4(Makie.colorbuffer(f; px_per_unit=2),"d4-$frame"; prefix="phase7")
        println(frame," viewport=",a.scene.viewport[]," limits=",a.finallimits[])
    end
    a.limits[] = d4frames.a
    @assert cellat(p,0.5,9999.5).value == 2
end
