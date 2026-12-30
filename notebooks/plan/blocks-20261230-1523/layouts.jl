using Pkg
Pkg.activate(joinpath(@__DIR__, "../../.."))
using CairoMakie, MatrixMakie
function snapshot(fig, p, name, n)
    B = matrixblocks(p)
    mask = p.context[].grid.options.blockmask
    ids = [(b.row,b.col) for b in MatrixMakie.selected_blocks(B,mask)]
    @assert length(ids) == n
    path = normpath(@__DIR__, "../figure", basename(@__DIR__), name * ".png")
    if isfile(path)
        @assert read(path) == repr(MIME"image/png"(), fig)
    else
        save(path, fig)
    end
    println(path, " ", size(B), " ", ids, " ", last(p.context[].grid.plots)[1][])
end
function chart(D,L)
    f,ax,p = matrixplot(D;layout=L,gridvisible=true,blockvisible=true,blockmask=Diag,
        blockcolor=:midnightblue,blockwidth=3,gridcolor=:white,gridwidth=1,
        colormap=[:aliceblue,:skyblue],axis=(aspect=DataAspect(),xaxisposition=:top,
        xautolimitmargin=(0.02,0.02),yautolimitmargin=(0.02,0.02)), figure=(size=(520,430),))
    hidespines!(ax)
    matrixplot!(p;glyph=NumberGlyph(),encode=(text=c -> string(c.value),color=:midnightblue))
    return f,p
end
D = MatrixData(reshape(1:12,3,4); rowdata=(group=[:B,:A,:A],), coldata=(group=[:Y,:X,:Y,:X],),
    rowweights=[1,2,1],colweights=[1.5,1,0.5,2],rownames=:group,colnames=:group)
L = MatrixLayout(D;rowperm=[3,1,2],colperm=[2,4,1,3],rowgroups=:group,colgroups=:group,colgap=[0.5])
f,p = chart(D,L)
B = matrixblocks(p)
@assert B[1,2].center == Point2d(4.5,3.5) && isnothing(cellat(p,3.25,3.5))
snapshot(f,p,"weighted",2)
updatemeta!(p;rowdata=(group=[:B,:B,:A],))
@assert size(B)==(3,2) && size(matrixblocks(p))==(2,2)
snapshot(f,p,"regrouped",2)
g = [:A,:B,:A]
D3 = MatrixData(reshape(1:9,3,3);rownames=g,colnames=g)
f3,p3 = chart(D3,MatrixLayout(D3;rowgroups=g,colgroups=g))
snapshot(f3,p3,"repeat-diag",3)
matrixgrid!(p3;blockmask=Where(b -> b.rowgroup == b.colgroup))
snapshot(f3,p3,"repeat-same",5)
