# Q18. Compare the two schedules with identical rules and geometry before clipping.
using MatrixMakie, Test, SparseArrays
import Makie
const MM = MatrixMakie
include("../examples/correlation.jl")

@testset "7.1 CSC scope reference" begin
    S = sparse([1,2,1,2],[1,1,2,2],[2,5,10,0],2,3)
    T = dropzeros!(copy(S))
    @test isequal(S,T) && (nnz(S),nnz(T)) == (4,3)
    for A in (S,T,Matrix(S))
        D = MatrixData(A)
        L = MatrixLayout(D; rowperm=[2,1], colperm=[3,1,2])
        b = MM.DataBinding(0,D.matrices,(value=0,))
        @test [MM.original_index(L,r,c) for c in 1:3 for r in 1:2] == [6,5,2,1,4,3]
        for scope in (:all,:stored,:nonzero)
            src = Source(:value; scope)
            vals = Int[]
            MM.observations!((_,v)->push!(vals,v),src,:global,b,MM.MetadataState(D),L)
            d = MM.domain(MM.prepare(Scale(),src,A))
            n = scope === :all ? 6 : scope === :nonzero ? 3 : A === S ? 4 : A === T ? 3 : 6
            @test sort(vals) == [zeros(Int,n-3);2;5;10]
            @test d == (n>3 ? 0 : 2,10)
            println(typeof(A)," ",scope," domain=",d," observations=",length(vals)," zeros=",count(iszero,vals))
        end
    end
end

function schedule7(eager)
    _, R = correlation_example()
    cache = Dict{Int,NamedTuple}()
    work = Int[]
    for revision in 1:2
        R = copy(R)
        revision == 2 && (R[1,6] = 0.37)
        D = MatrixData(R)
        L = MatrixLayout(D)
        empty!(cache)
        color = MM.prepare(Scale(),Source(:value),R)
        for (frame,x) in enumerate((1:5,3:7,1:5))
            scan = eager && frame==1
            calls = masks = 0
            for j in (scan ? (1:11) : x), i in (scan ? (1:11) : (1:5))
                id = i+11*(j-1)
                haskey(cache,id) && continue
                c = MM.CellContext(D,L,i,j)
                masks += 1
                MM.selected(nothing,c) || continue
                cache[id] = MM.explicit_channels(Bubble(),
                    (size=c->0.8sqrt(abs(c.value)),color=c->color(c.value)), c)
                calls += 1
            end
            cells = [CartesianIndex(i,j) for j in x for i in 1:5]
            params = [merge(MM.defaults(Bubble()),cache[i+11*(j-1)]) for (i,j) in Tuple.(cells)]
            batch = only(MM.glyph_batches(Bubble(),L,(;cells,params),Makie.Vec2d(132,110),:auto))
            @test batch.colors == color.(vec(R[1:5,x]))
            @test length(batch.positions) == 25
            push!(work,calls)
            println((;eager,revision,x,preparations=Int(frame==1),masks,calls,commands=length(batch.positions),resident=length(cache)))
        end
    end
    return work
end

@testset "7.1 Q18 schedule and coverage" begin
    @test schedule7(true) == repeat([121,0,0],2)
    @test schedule7(false) == repeat([25,10,0],2)
    # 640 px at 200 px/unit. An arc with a local apex 120 px right of (0.5,1.5).
    for left in (0.0,1.05)
        apex = (0.5-left)*200+120
        println((;left,source_visible=left<1,apex,commands=1))
        @test 0 < apex < 640
    end
end
