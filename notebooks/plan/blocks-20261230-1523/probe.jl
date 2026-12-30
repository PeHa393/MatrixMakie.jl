using Pkg
Pkg.activate(joinpath(@__DIR__, "../../.."))
using Test, CairoMakie, MatrixMakie
import Makie
# Reuse fixture definitions without executing unrelated test sets.
function fixtures(ex)
    ex isa Expr && ex.head == :macrocall && first(ex.args) == Symbol("@testset") && return nothing
    ex isa Expr && ex.head == :call && first(ex.args) == :include && return nothing
    return ex
end
tests = pkgdir(MatrixMakie, "test")
include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
for file in ("runtests.jl", "metadata.jl", "layers.jl")
    include(fixtures, joinpath(tests, file))
end
stage = only(ARGS)
function measure(L)
    B = matrixblocks(L)
    sink = Ref{Any}()
    make = @allocated (sink[] = matrixblocks(L))
    one = @allocated (sink[] = B[1,1])
    return (; dims=size(B), make, one)
end
function edge_cost(L, mask)
    B = matrixblocks(L)
    n = count(_ -> true, MatrixMakie.selected_blocks(B, mask))
    points = MatrixMakie.block_segments(L, mask)
    bytes = @allocated MatrixMakie.block_segments(L, mask)
    return (; dims=size(B), n, endpoints=length(points), bytes)
end
if stage == "p1"
    for n in (32,1024)
        L = MatrixLayout(MatrixData(zeros(Bool,n,n));rowgroups=1:n,colgroups=1:n)
        measure(L)
        println(measure(L))
    end
    include(joinpath(tests, "blocks.jl"))
    include(joinpath(tests, "marginals.jl"))
else
    include(fixtures, joinpath(tests, "blocks.jl"))
    if stage == "p2"
        for n in (32,512)
            L = MatrixLayout(MatrixData(zeros(Bool,n,n));rowgroups=1:n,colgroups=1:n)
            for mask in ([(1,1),(2,3)],Diag,Where(b -> b.row == b.col))
                edge_cost(L, mask)
                println(typeof(mask), " ", edge_cost(L,mask))
            end
        end
        path = joinpath(tests, "grid.jl")
        include(fixtures, path)
        source = read(path, String)
        include_string(Main, source[first(findfirst("@testset \"5.2d", source)):end], path)
    else
        @assert stage == "p3"
        include(joinpath(tests, "grid.jl"))
    end
end
