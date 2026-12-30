using Pkg
Pkg.activate(joinpath(@__DIR__, "../../.."))
using MatrixMakie, CairoMakie, Test
include(pkgdir(MatrixMakie, "examples", "correlation.jl"))
out = normpath(@__DIR__, "../figure", basename(@__DIR__))
phase = only(ARGS)
function picture(name, fig)
    path = joinpath(out, "$name.png")
    png = repr(MIME"image/png"(), fig)
    if isfile(path)
        @assert read(path) == png
    else
        write(path, png)
    end
    println(path)
end
function clusters(tag)
    labels, R = correlation_example()
    order = [11,6,4,2,3,7,8,1,5,9,10]
    cluster = [2,1,1,1,2,1,2,2,2,2,1]
    D = MatrixData(R; rownames=labels, colnames=labels)
    L = MatrixLayout(D; rowperm=order, colperm=order, rowgroups=cluster, colgroups=cluster)
    @assert L.y.blocks == L.x.blocks == [1:5,6:11]
    fig, ax, p = matrixplot(D; layout=L, glyph=Bubble(), mask=!Diag,
        encode=(size=c -> 0.93 * sqrt(abs(c.value)), color=:value => Scale(domain=(-1, 1))),
        colormap=:RdBu, gridvisible=true, blockvisible=true, blockmask=Diag,
        blockwidth=2, axis=(aspect=DataAspect(),))
    q = matrixplot!(p; glyph=NumberGlyph(), mask=Diag, encode=(text=c -> c.rowname, color=:red))
    @assert length(q.index_map[]) == 11 && length(p.index_map[]) == 110
    @assert count(k -> cluster[mod1(k,11)] != cluster[cld(k,11)], p.index_map[]) == 60
    @show last(p.context[].grid.plots)[1][]
    println("5+6 names=11 bubbles=110 cross=60")
    picture("clusters-$tag", fig)
end

A = reshape(1:12, 3, 4)
D = MatrixData(A; rowdata=(group=[:B,:A,:A], area=[2,1,3]),
    coldata=(group=[:Y,:X,:Y,:X],), rowweights=[1,2,1], colweights=[1.5,1,0.5,2])
order = (rowperm=[3,1,2], colperm=[2,4,1,3], rowgroups=:group, colgroups=:group)
L0 = MatrixLayout(D; order..., rowgap=[0.25,0.75], colgap=[0.5])

fields = (group= [:g1,:g3,:g5,:g1,:g1,:g2,:g4,:g6],
          region=[:A, :A, :B, :A, :A, :A, :B, :A],
          campus=[:E, :W, :E, :E, :E, :E, :W, :E],
          team=  [:u, :v, :u, :u, :u, :v, :v, :u])
perm = [4,1,6,2,7,3,5,8]
D3 = MatrixData(reshape(1:16,8,2); rowdata=fields)
L3ref = MatrixLayout(D3; rowperm=perm, rowgroups=:group,
    rowgap=[0.125,0.5,1,0.5,1,0])

chart(data, layout; mask=Diag) = matrixplot(data; layout, gridvisible=true,
    blockvisible=true, blockmask=mask, blockwidth=2, axis=(aspect=DataAspect(),))
if phase in ("p0", "p5")
    @show L0.x.lo L0.x.hi L0.y.lo L0.y.hi L0.y.centers L3ref.y.blocks L3ref.y.lo L3ref.y.hi
    @assert L0.x.lo == [0,1,3.5,5] && L0.x.hi == [1,3,5,5.5]
    @assert L0.y.lo == [4,2.75,0] && L0.y.hi == [5,3.75,2] && L0.y.centers == [4.5,3.25,1]
    @assert size(matrixblocks(L0)) == (3,2) && matrixblocks(L0)[1,2].rect == Rect2d(3.5,4,2,1)
    @assert L3ref.y.blocks == [1:2,3:3,4:4,5:5,6:6,7:7,8:8]
    @assert last(L3ref.y.limits) == 11.125
    @assert L3ref.y.lo[2:7] .- L3ref.y.hi[3:8] == [0.125,0.5,1,0.5,1,0]
    if phase == "p0"
        picture("a-vector", first(chart(D,L0)))
        picture("b-vector", first(chart(D3,L3ref)))
    end
    clusters(phase == "p0" ? "before" : "after")
end

if phase in ("p1","p2","p3","p4")
    include(pkgdir(MatrixMakie, "test", "gaps.jl"))
end

if phase == "p1"
    trace = []
    function by_group(e)
        push!(trace, (e.axis,e.index,e.before.originalindices,e.after.originalindices))
        return e.axis == :col ? 0.5 : (e.before.group,e.after.group) == (:A,:B) ? 0.25 : 0.75
    end
    L = MatrixLayout(D;order...,rowgap=by_group,colgap=by_group)
    @show trace L.y.gap L.x.gap
    picture("a-rule",first(chart(D,L)))
    @assert read(joinpath(out,"a-rule.png")) == read(joinpath(out,"a-vector.png"))
end

function gap_allocations(L)
    gs = rowgaps(L)
    point = (0.5,gs[1].center)
    return (@allocated(rowgaps(L)), @allocated(gs[1]), @allocated(gapat(L,point)))
end

if phase == "p2"
    for n in (8,8192)
        m = MatrixLayout(MatrixData(ones(n,1));rowgroups=1:n,rowgap=0.25)
        gap_allocations(m)
        @show n gap_allocations(m)
    end
    let (fig,ax,p) = chart(D,L0)
        hit = gapat(p,3.25,3.875)
        @assert hit.row.index == hit.col.index == 1 && isnothing(cellat(p,3.25,3.875))
        box = Rect2d(hit.col.lo,hit.row.lo,hit.col.width,hit.row.width)
        @assert box == Rect2d(3,3.75,0.5,0.25)
        for (r,c) in ((hit.row.rect,:steelblue),(hit.col.rect,:orange),(box,:crimson))
            poly!(ax,r;color=(c,0.55),strokewidth=0,xautolimits=false,yautolimits=false)
        end
        picture("a-regions",fig)
        limits!(ax,2.5,4,3.25,4.5)
        picture("a-cross",fig)
    end
    picture("a-zero",first(chart(D,MatrixLayout(D;order...,rowgap=[0,0.75],colgap=0.5))))
end

if phase == "p3"
    config = LevelGaps(:region=>1,:campus=>0.5,:team=>0.125)
    L3 = MatrixLayout(D3; rowperm=perm,rowgroups=:group,rowgap=config)
    @show [(g.level,g.width) for g in rowgaps(L3)]
    picture("b-levels",first(chart(D3,L3)))
    @assert read(joinpath(out,"b-vector.png")) == read(joinpath(out,"b-levels.png"))
    square = MatrixData(reshape(1:64,8,8);rowdata=fields,coldata=fields)
    sq = MatrixLayout(square;rowperm=perm,colperm=perm,rowgroups=:group,colgroups=:group,
                      rowgap=config,colgap=config)
    diagonal = [(i,i) for i in 1:7]
    for (m,tag,expected) in ((Diag,"diag",diagonal),
            (Where(b -> b.rowgroup == b.colgroup),"same",[diagonal; (1,6); (6,1)]))
        fig,ax,p = chart(square,sq;mask=m)
        ids = [(b.row,b.col) for b in MatrixMakie.selected_blocks(matrixblocks(sq),m)]
        @show ids
        @assert sort(ids) == sort(expected)
        pts = last(p.context[].grid.plots)[1][]
        @assert pts == MatrixMakie.block_segments(sq,expected)
        @assert length(pts) == 8length(expected) - 4 # two pairs touch at the zero-gap corner
        picture("b-$tag",fig)
    end
end

deco = (xautolimits=false,yautolimits=false,inspectable=false)

if phase == "updates"
    let rule = e -> e.data.area[first(e.after.originalindices)]/4
        function aligned(data)
            L = MatrixLayout(data;order...,rowgap=rule,colgap=0.5)
            fig = Figure(size=(670,510))
            ax = Axis(fig[1,1])
            p = matrixplot!(ax,data;layout=L,gridvisible=true,blockvisible=true,blockmask=Diag)
            side = marginalaxis(fig[1,2],p,:row)
            r = gapvars(p,:row)
            line = hlines!(side,r.centers;color=:steelblue,linewidth=2,deco...)
            hlines!(ax,r.centers;color=:steelblue,linestyle=:dash,deco...)
            rows = axisvars(p,:row)
            scatter!(side,map(y -> Point2d.(0.5,y),rows.centers);color=:gray30)
            xlims!(side,0,1)
            hidespines!(side)
            hidedecorations!(side)
            colsize!(fig.layout,2,Fixed(64))
            return fig,ax,p,side,r,line
        end
        fig,ax,p,side,r,line = aligned(D)
        for (area,tag,widths) in (([4,1,3],"update",[1,0.25]),([2,-1,3],"rejected",[1,0.25]),
                                  ([4,2,3],"recovered",[1,0.5]))
            if tag == "rejected"
                @test_throws ArgumentError updatemeta!(p;rowdata=(;area))
            else
                updatemeta!(p;rowdata=(;area))
            end
            picture(tag,fig)
            @show tag r.widths[] r.centers[] line.arg1[]
            @assert r.widths[] == widths && line.arg1[] == r.centers[]
            for v in r.centers[]
                project(a) = Makie.project(a.scene,Point2d(0,v))[2] + a.scene.viewport[].origin[2]
                @assert abs(project(ax)-project(side)) < 0.001
            end
        end
        fresh = MatrixData(A;D.sources...,rowdata=(group=D.rowdata.group,area=[4,2,3]))
        picture("fresh",first(aligned(fresh)))
        for (a,b) in (("update","rejected"),("recovered","fresh"))
            @assert read(joinpath(out,"$a.png")) == read(joinpath(out,"$b.png"))
        end
    end
    let eq = LevelGaps(:region=>1,:campus=>0.5,:team=>0.5)
        L = MatrixLayout(D3;rowperm=perm,rowgroups=:group,rowgap=eq)
        fig,ax,p = matrixplot(D3;layout=L,figure=(size=(480,620),))
        r = gapvars(p,:row)
        colors = map(ls -> [l === :team ? :blue : :orange for l in ls],r.levels)
        labels = map(ls -> [isnothing(l) ? "same" : string(l) for l in ls],r.levels)
        positions = map(ys -> Point2d.(0.08,ys),r.centers)
        line = hlines!(ax,r.centers;xmin=0.23,color=colors,linewidth=2,deco...)
        txt = text!(ax,positions;text=labels,align=(:left,:center),strokecolor=:white,strokewidth=2,deco...)
        before = copy(r.rects[])
        for label in (:team,:campus)
            if label === :campus
                campus = copy(fields.campus)
                campus[1] = :W
                updatemeta!(p;rowdata=(;campus))
            end
            picture("level-$label-labels",fig)
            @show label line.arg1[] line.color[] txt.text[] txt.arg1[] r.levels[]
            @assert line.arg1[] == r.centers[] && txt.arg1[] == positions[]
            @assert r.rects[] == before && first(r.levels[]) === label
            @assert first(txt.text[]) == string(label)
            @assert Makie.to_color(first(line.color[])) == Makie.to_color(label === :team ? :blue : :orange)
            @assert [b.originalindices for b in r.before[]] == [[4,1],[6],[2],[7],[3],[5]]
        end
    end
end

if phase == "p5"
    # Makie 0.24.17 tries to reduce empty span coordinates when computing limits.
    try
        emptyax = Axis(Figure()[1,1])
        hspan!(emptyax,Float64[],Float64[])
        autolimits!(emptyax)
        println("Empty span accepted")
    catch err
        println("Empty native span with auto limits: ",sprint(showerror,err))
    end

    let rule = e -> e.index == 1 ? 0.25 : 0.75
        L = MatrixLayout(D;order...,rowgap=rule,colgap=0.5)
        fig,ax,p = chart(D,L)
        fig2,ax2,p2 = chart(D,L)
        r,c = gapvars(p,:row),gapvars(p,:col)
        r2,c2 = gapvars(p2,:row),gapvars(p2,:col)
        for a in (ax,ax2)
            autolimits!(a)
        end
        @show ax.targetlimits[]
        hs = hspan!(ax,r.lo,r.hi;color=(:steelblue,0.24),strokewidth=0,deco...)
        vs = vspan!(ax,c.lo,c.hi;color=(:orange,0.24),strokewidth=0,deco...)
        hl = hlines!(ax,r.centers;color=:gray40,linestyle=:dash,deco...)
        vl = vlines!(ax,c.centers;color=:gray40,linestyle=:dash,deco...)
        positive(v) = map(rs -> filter(b -> all(>(0),b.widths),rs),v.rects)
        hp = poly!(ax2,positive(r2);color=(:steelblue,0.24),strokewidth=0,deco...)
        vp = poly!(ax2,positive(c2);color=(:orange,0.24),strokewidth=0,deco...)
        for (window,flip) in (((-2,8,-1,7),false),((1,5,1,4),false),((0,4,2,5),true))
            for (a,f) in ((ax,fig),(ax2,fig2))
                limits!(a,window...)
                a.xreversed = a.yreversed = flip
                Makie.colorbuffer(f)
            end
            @show window flip hs.rects[] vs.rects[] hl.points[] vl.points[] hp.arg1[] vp.arg1[]
            @assert hp.arg1[] == r.rects[] && vp.arg1[] == c.rects[]
            for (d,s,l) in ((1,hs,hl),(2,vs,vl))
                u,v = window[2d-1:2d]
                @assert all(b -> minimum(b)[d] ≈ u && maximum(b)[d] ≈ v, s.rects[])
                @assert all(i -> l.points[][i][d] ≈ (isodd(i) ? u : v),eachindex(l.points[]))
            end
            @assert gapat(p,3.25,3.875).row.index == 1
            if first(window) == -2
                picture("viewport",fig)
                picture("matrix",fig2)
            end
        end
        for a in (ax,ax2)
            a.xreversed = a.yreversed = false
        end
        for (tag,row,col) in (("start",D.rowdata.group,D.coldata.group),
                              ("empty",fill(:A,3),fill(:X,4)),
                              ("restored",D.rowdata.group,D.coldata.group))
            data = MatrixData(A;D.sources...,rowdata=(group=row,area=D.rowdata.area),coldata=(group=col,))
            fresh = MatrixLayout(data;order...,rowgap=rule,colgap=0.5)
            ctrl,base,baseplot = chart(data,fresh)
            for layer in (p,p2)
                updatemeta!(layer;rowdata=(group=row,),coldata=(group=col,))
            end
            for (a,f) in ((ax,fig),(ax2,fig2),(base,ctrl))
                autolimits!(a)
                Makie.colorbuffer(f)
            end
            @show tag ax.targetlimits[] r.centers[] c.centers[] hl.points[] vl.points[] hp.arg1[] vp.arg1[]
            @assert ax.targetlimits[] == ax2.targetlimits[] == base.targetlimits[]
            @assert length(hl.points[]) == 2length(hs.rects[]) == 2length(hp.arg1[]) == 2length(r.centers[])
            @assert length(vl.points[]) == 2length(vs.rects[]) == 2length(vp.arg1[]) == 2length(c.centers[])
            picture(tag,fig)
            if tag == "empty"
                picture("empty-matrix",fig2)
                picture("control-empty",ctrl)
                r0 = gapvars(baseplot,:row)
                hspan!(base,r0.lo,r0.hi;deco...)
                hlines!(base,r0.centers;deco...)
                poly!(base,positive(r0);deco...)
                autolimits!(base)
                Makie.colorbuffer(ctrl)
                @assert base.targetlimits[] == ax.targetlimits[]
                picture("initial-empty",ctrl)
            end
        end
        updatemeta!(p2;colweights=ones(4))
        @assert first(hp.arg1[]).widths[1] == 4.5
        Z = MatrixLayout(D;order...,rowgap=[0,0.75],colgap=0.5)
        updatedata!(p2=>D;layout=Z)
        @assert only(hp.arg1[]) == last(rowgaps(p2)).rect
        matrixvisible!(p2,false)
        @assert hp.visible[] && !isnothing(gapat(p2,3.25,2.5))
        deletematrix!(p2)
        @assert hp in ax2.scene.plots && only(hp.arg1[]) == last(rowgaps(Z)).rect
        Makie.colorbuffer(fig2)
    end
end
