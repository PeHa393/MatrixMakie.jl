using Pkg
Pkg.activate(joinpath(@__DIR__, "../../.."))
using MatrixMakie
# Compare half-unit intervals from independently specified rectangles and from the batch.
function units!(out, d, fixed, lo, hi)
    for k in Int(2lo):Int(2hi)-1
        push!(out, (d,Int(2fixed),k))
    end
end
D = MatrixData(ones(3,3);rowweights=[1,2,1.5],colweights=[2,0.5,1])
for gap in (0,0.5)
    L = MatrixLayout(D;rowgroups=1:3,colgroups=1:3,rowgap=[gap,0],colgap=[0,gap])
    xs = [(0,2),(2,2.5),(2.5+gap,3.5+gap)]
    ys = [(3.5+gap,4.5+gap),(1.5,3.5),(0,1.5)]
    for bits in 0:511
        coords = [(i,j) for i in 1:3 for j in 1:3 if isodd(bits >> (3i+j-4))]
        expected = Set{NTuple{3,Int}}()
        for (i,j) in coords
            x,X = xs[j]
            y,Y = ys[i]
            units!(expected,1,x,y,Y)
            units!(expected,1,X,y,Y)
            units!(expected,2,y,x,X)
            units!(expected,2,Y,x,X)
        end
        pts = MatrixMakie.block_segments(L,coords)
        actual = NTuple{3,Int}[]
        for k in 1:2:length(pts)
            a,b = pts[k],pts[k+1]
            d = a[1]==b[1] ? 1 : 2
            @assert a[d] == b[d] && a[3-d] < b[3-d]
            units!(actual,d,a[d],a[3-d],b[3-d])
        end
        @assert allunique(actual) && Set(actual) == expected (gap,coords)
    end
    println("gap=$gap 512/512 subsets: exact coverage, no duplicate half-edges")
end
