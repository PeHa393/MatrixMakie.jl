using Pkg
Pkg.activate(joinpath(@__DIR__, "../../.."))
using CairoMakie, MatrixMakie
include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
labels, R = correlation_example()
order = [11,6,4,2,3,7,8,1,5,9,10]
cluster = [2,1,1,1,2,1,2,2,2,2,1]
D = MatrixData(R; rownames=labels, colnames=labels)
L = MatrixLayout(D; rowperm=order, colperm=order, rowgroups=cluster, colgroups=cluster)
g = cluster[order]
Ds = MatrixData(R[order, order]; rownames=labels[order], colnames=labels[order])
Ls = MatrixLayout(Ds; rowgroups=g, colgroups=g)
@assert L.y.blocks == L.x.blocks == Ls.y.blocks == Ls.x.blocks == [1:5,6:11]
before = ARGS == ["before"]
options = before ? (;) : (blockmask=Diag,)
fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), mask=!Diag,
    encode=(size=c -> 0.93 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
    colormap=:RdBu, gridvisible=true, blockvisible=true, options...,
    blockwidth=2, axis=(aspect=DataAspect(),))
q = matrixplot!(p; glyph=NumberGlyph(), mask=Diag, encode=(text=c -> c.rowname, color=:red))
grid, block = p.context[].grid.plots
points = copy(grid[1][])
function snapshot(name)
    file = normpath(@__DIR__, "../figure", basename(@__DIR__), "$name.png")
    if isfile(file)
        @assert read(file) == repr(MIME"image/png"(), fig)
    else
        save(file, fig)
    end
    @assert length(q.index_map[]) == 11 && length(p.index_map[]) == 110
    cross = count(k -> cluster[mod1(k,11)] != cluster[cld(k,11)], p.index_map[])
    @assert cross == 60 && points == grid[1][]
    println(file, " names=11 bubbles=110 cross=$cross grid=", length(points), " edges=", block[1][])
end
if before
    snapshot("all-before")
else
    B = matrixblocks(p)
    @assert size(B) == (2,2)
    b = B[1,2]
    @assert view(R,b.originalrows,b.originalcols) == Ds.value[1:5,6:11]
    @assert cellat(p,cellcenter(p,1,6)).value == R[11,7]
    snapshot("diagonal")
    matrixgrid!(p;blockmask=[(1,2)])
    snapshot("one")
    matrixgrid!(p;blockmask=Where(b -> b.rowgroup == b.colgroup))
    snapshot("same")
    matrixgrid!(p;blockmask=nothing)
    snapshot("all-after")
end
