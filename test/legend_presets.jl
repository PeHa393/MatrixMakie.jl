module LegendPresets

using Test, CairoMakie, MatrixMakie
const MM = MatrixMakie
labels(k) = [e.label for e in k.entries]
sizes(k) = [e.params.size for e in k.entries]
function visible(k)
    ax = k.axis
    ax.yticklabelsvisible[] && return reverse(ax.yticks[][2])
    ax.xticklabelsvisible[] && return ax.xticks[][2]
    k.arrangement.labelmode === :none && return String[]
    return first(ax.scene.plots).text[]
end
listeners(x) = length(Makie.Observables.listeners(x))
snapshot(p) = (copy(p.context[].axis.parent.content), listeners(p.attributes.onchange),
               listeners(Makie.ComputePipeline.get_observable!(p.rules)), copy(p.context[].picks))
capture(f, name) = haskey(ENV,"M1_RUN") && save(joinpath(ENV["M1_RUN"], name * ".png"), f; px_per_unit=1)

@testset "M1 fixed values and prepared input domains" begin
    f, ax, p = matrixplot([25 100]; glyph=Bubble(), encode=(size=:value => Scale(domain=(25,nothing)),))
    key = matrixlegend(f[1,2], p; channel=:size, nsamples=4)
    fixed = matrixlegend(f[1,3], p; channel=:size, values=25:5:100)
    q = matrixplot!(p; glyph=Bubble(), encode=(size=:value => Scale(domain=(25,100)),))
    control = matrixlegend(f[1,4], q; channel=:size, nsamples=4)
    @test parse.(Float64,labels(key)) == 25:25:100
    @test last(sizes(fixed)) == 1
    updatedata!(p, [25 175])
    @test parse.(Float64,labels(key)) == 25:50:175
    @test labels(fixed) == string.(25:5:100) && last(sizes(fixed)) == 0.5
    @test parse.(Float64,labels(control)) == 25:25:100
    @show labels(key) labels(fixed) labels(control)
    updatedata!(p, fill(NaN,1,2))
    @test isempty(key.entries) && !key.axis.scene.visible[] && length(control.entries) == 4
    updatedata!(p, [25 25])
    @test key.axis.scene.visible[] && length(key.entries) == 1
    deletematrix!(p)

    src = Source(:value, x -> x/1000)
    f, ax, p = matrixplot([1000 100000]; glyph=Bubble(),
        encode=(size=src => Scale(log10), color=src => Scale(sqrt)))
    auto = matrixlegend(f[1,2],p; channel=:size)
    key = matrixlegend(f[1,3],p; channel=:size, nsamples=4)
    @test sizes(auto) ≈ [0,0.5,1]
    @test sizes(key) ≈ log10.([1,34,67,100])/2
    raw = matrixlegend(f[1,4],p; channel=:size, values=[10000])
    @test only(sizes(raw)) ≈ 0.5 && only(labels(raw)) == "10000"
    bar = matrixlegend(f[1,5],p; nsamples=4)
    @test bar.ticks[][1] ≈ (sqrt.([1,34,67,100]) .- 1) ./ 9
    deletematrix!(p)
end

struct Custom{D} end
MM.prepare(c::Custom, xs) = c
(::Custom)(x) = x/10
MM.domain(::Custom{true}) = (0,10)
MM.get_ticks(::Custom) = [1,8]
MM.get_ticklabels(::Custom, xs) = string.("x", xs)

@testset "M1 recommended ticks, grouped and shared scales" begin
    f, ax, p = matrixplot([1 3; 10 30]; glyph=Bubble(),
        encode=(size=:value => Scale(by=:row, range=(0.2,1)),))
    rel = matrixlegend(f[1,2], p; channel=:size, nsamples=5)
    @test labels(rel) == ["0%","25%","50%","75%","100%"]
    @test sizes(rel) ≈ 0.2:0.2:1
    row = matrixlegend(f[1,3], p; channel=:size, group=2, nsamples=5)
    @test parse.(Float64,labels(row)) == 10:5:30
    enc = (size=:value => Scale(share=:both),)
    q = matrixplot!(p; glyph=Bubble(), encode=enc)
    shared = matrixlegend(f[1,4],q; channel=:size, nsamples=4)
    r = matrixplot!(p, [1 2; 3 31]; glyph=Bubble(), encode=enc)
    @test parse.(Float64,labels(shared)) == 1:10:31
    updatedata!(r,[1 2; 3 61])
    inputs = shared.inputs
    Makie.update!(q; mask=Upper)
    xlims!(ax,0,1)
    @test inputs === shared.inputs && parse.(Float64,labels(shared)) == 1:20:61
    deletematrix!(p)
    for bounded in (true,false)
        f, ax, p = matrixplot([1 9]; glyph=Bubble(), encode=(size=:value => Custom{bounded}(),))
        @test labels(matrixlegend(f[1,2],p; channel=:size)) == ["x1","x8"]
        if bounded
            k = matrixlegend(f[1,3],p; channel=:size, nsamples=3)
            @test sizes(k) ≈ [0,0.5,1] && labels(k) == ["x0.0","x5.0","x10.0"]
        else
            @test_throws "values" matrixlegend(f[1,3],p; channel=:size, nsamples=3)
        end
        deletematrix!(p)
    end
end

@testset "M1 label selection and validation" begin
    f, ax, p = matrixplot([25 100]; glyph=Bubble(), encode=(size=:value => Scale(range=(0.1,0.9)),))
    v = 25:5:100
    names = string.(v,"%")
    k = matrixlegend(f[1,2], p; channel=:size, values=v, labels=names, title="Share")
    diameters() = [only(s.markersize[])[1] for s in k.axis.scene.plots if s isa Makie.Scatter]
    ds = diameters()
    for (mode,idx) in ((:all,1:16), (:ends,[1,16]), (3,1:3:16), (:none,1:0), (4,1:4:16), (1,1:16))
        Makie.update!(k; labelmode=mode)
        @test visible(k) == names[idx]
        @test labels(k) == names && k.axis.title[] == "Share" && diameters() == ds
        @show mode visible(k)
    end
    s = matrixlegend(f[1,3], p; samples=[(size=x,) for x in (missing,0.3,0.1,0.2,missing)],
                     labels=1:5, labelmode=:ends)
    @test visible(s) == ["2","4"] && sizes(s) == [0.3,0.1,0.2]
    Makie.update!(s; spec=GlyphLegend(; samples=[(size=0.3,)]))
    @test visible(s) == ["1"]
    q = matrixplot!(p; glyph=NumberGlyph())
    text = matrixlegend(f[1,4],q; samples=[(text="A",)], labelmode=:none)
    @test isempty(visible(text)) && length(text.axis.scene.plots) == 1
    pos = f[1,5]
    seen = String[]
    callback = (_,items,_) -> append!(seen,[e.label for e in items])
    opts = (channel=:size, nsamples=3, size=(120,40))
    delete!(matrixlegend(pos, p; layout=callback, opts...))
    do_key = matrixlegend(pos, p; opts...) do args...
        callback(args...)
    end
    @test seen == repeat(labels(do_key),2)
    discrete = matrixplot!(p; glyph=Bubble(), encode=(size=:value => Levels(25=>0.2,100=>0.5),))
    before = snapshot(p)
    for mode in (:unknown,true,false,0,-1,2.0)
        @test_throws ArgumentError matrixlegend(pos,p; channel=:size,labelmode=mode)
    end
    for n in (true,false,-1,0,1,2.0,:bad)
        @test_throws ArgumentError matrixlegend(pos,p; channel=:size,nsamples=n)
    end
    for bad in ((label="one",), (samples=[(;)],), (cells=[(1,1)],), (channel=:size,values=v))
        @test_throws ArgumentError matrixlegend(pos,p; bad...,nsamples=4)
    end
    @test_throws ArgumentError matrixlegend(pos,p,:value; values=v,nsamples=4)
    @test_throws ArgumentError matrixlegend(pos,discrete; channel=:size,nsamples=4)
    @test_throws ArgumentError matrixlegend(pos,p; channel=:size,values=v,labels=["A","B"],labelmode=:ends)
    @test_throws ArgumentError matrixlegend(pos,p; opts...,layout=callback,labelmode=:all)
    @test snapshot(p) == before
    @show length(before[1]) before[2:3] length(snapshot(p)[1]) snapshot(p)[2:3]
    deletematrix!(p)
end

function check_bounds(k, f)
    ax = k.axis
    tick = ax.xticklabelsvisible[] || ax.yticklabelsvisible[]
    axis = k.arrangement.vertical ? ax.yaxis : ax.xaxis
    plot = tick ? axis.elements[:ticklabels] : first(ax.scene.plots)
    boxes = Makie.string_boundingboxes(plot)
    limits = tick ? f.scene.viewport[] : ax.scene.viewport[]
    @test length(boxes) == length(visible(k))
    for i in 1:2
        @test all(b -> minimum(b)[i] >= -0.5 && maximum(b)[i] <= limits.widths[i]+0.5, boxes)
    end
    d = k.arrangement.vertical ? 2 : 1
    sorted = sort(boxes; by=b -> minimum(b)[d])
    @test all(maximum(a)[d] <= minimum(b)[d] for (a,b) in zip(sorted,Iterators.drop(sorted,1)))
end

@testset "M1 horizontal and vertical labels on every side" begin
    f = Figure(size=(920,440))
    _, _, p = matrixplot([1 2 3]; glyph=Bubble())
    examples = (
        (Bubble(), [(size=s,) for s in (0.3,0.55,0.8)], ["25","50","75"]),
        (Sector(), [(fraction=x,) for x in (0.25,0.5,0.75)], ["25%","50%","75%"]),
        (Bar(), [(height=h,) for h in (-0.4,0.0,0.4)], ["−1","0","+1"]),
        (Marker(:circle), [(marker=s,) for s in (:circle,:rect,:utriangle)], ["A","B","C"]),
        (Tile(), [(color=c,) for c in ("#9CD5CB","#3AA49A","#115965")], ["Low","Mid","High"]),
        (NumberGlyph(), [(text=t,fontsize=20) for t in ("A","B","C")], ["< 2","2 – 5","≥ 5"]),
        (Lollipop(), [(height=h,) for h in (-0.36,0.0,0.36)], ["−1","0","+1"]),
        (Dial(), [(angle=a,) for a in (π,π/2,0)], ["0","50","100"]))
    keys = []
    for (i,(glyph,samples,names)) in enumerate(examples)
        col = mod1(i,4)
        vertical = i > 4
        labelposition = (:top,:bottom,:left,:right)[col]
        vertical || Label(f[1,col+1], repr(labelposition); font=:bold)
        col == 1 && Label(f[vertical ? 3 : 2,1], vertical ? "Vertical" : "Horizontal"; font=:bold)
        q = matrixplot!(p; glyph, style=(glyph=(color="#147E79",),))
        k = matrixlegend(f[vertical ? 3 : 2,col+1], q; samples, labels=names, vertical, labelposition,
                         gap=8, title=string(nameof(typeof(glyph))))
        @test visible(k) == names
        push!(keys,k)
    end
    Makie.colorbuffer(f; px_per_unit=1)
    capture(f,"sides")
    for k in keys
        check_bounds(k,f)
    end
    vp(k) = k.axis.scene.viewport[]
    @test all(i -> minimum(vp(keys[i]))[2] > maximum(vp(keys[i+4]))[2], 1:4)
    @show vp.(keys)
    deletematrix!(p)

    f, ax, p = matrixplot([1 2]; glyph=Bubble(), figure=(size=(980,550),),
        encode=(size=:value => Scale(range=(0.2,0.8)),))
    names = ["Long first category","Two\nlines","Final group"]
    k = matrixlegend(f[2,1], p, :value; values=[1,1.5,2], vertical=false, labels=names, gap=6)
    cache = k.inputs
    for pos in (:bottom,:left,:right,:top)
        Makie.update!(k; labelposition=pos)
        Makie.colorbuffer(f; px_per_unit=1)
        check_bounds(k,f)
        @test ax.scene.viewport[].widths[2] > 200 && ax.scene.viewport[].widths[1] > 600 && k.inputs === cache
    end
    Makie.update!(k; labelmode=:ends,labelposition=:bottom)
    @test k.axis.xticks[][2] == names[[1,3]] && k.axis.xaxisposition[] == :bottom
    Makie.update!(k; labelposition=nothing)
    @test visible(k) == names[[1,3]] && isempty(k.axis.xticks[][1])
    Makie.update!(k; labelmode=:none)
    @test length(k.axis.scene.plots) == 3 && !k.axis.xticklabelsvisible[]
    Makie.update!(k; labelmode=:all,vertical=true)
    @test visible(k) == names && k.axis.yaxisposition[] == :right && !k.axis.xticklabelsvisible[]
    spec = GlyphLegend(; cells=[(1,1)])
    @test matrixlegend(f[1,2],p,spec; vertical=false).axis.xticklabelsvisible[]
    before = snapshot(p)
    for bad in ((vertical=1,), (labelposition=:up,), (size=(40,40),),
                ((; key=>d) for key in (:gap,:labelgap) for d in (-1,Inf,NaN))...)
        @test_throws ArgumentError matrixlegend(f[1,3],p; channel=:size,bad...)
        @test_throws ArgumentError Makie.update!(k; bad...)
    end
    @test_throws ArgumentError matrixlegend(f[1,3],p,spec; layout=identity,size=(20,20),vertical=true)
    @test snapshot(p) == before && visible(k) == names
    deletematrix!(p)
end

@testset "M1 colorbar endpoint ownership and reverse mapping" begin
    f, ax, p = matrixplot([-1 1]; glyph=Bubble(), figure=(size=(820,540),),
        encode=(color=:value=>Scale(range=(1,0)),strokecolor=:value=>Scale()),
        style=(glyph=(strokewidth=2,),), lowclip=:gray, highclip=:red)
    before = snapshot(p)
    for (vertical,pos) in ((true,:top),(true,:bottom),(false,:left),(false,:right))
        @test_throws ArgumentError matrixlegend(f[1,2],p; vertical,labelposition=pos)
    end
    @test before == snapshot(p)
    cb = matrixlegend(f[2,1],p; vertical=false,labelmode=:ends,values=[-1,1],labels=["Min","Max"],
                      title="Reversed",labelgap=8)
    @test cb isa Colorbar && cb.ticks[] == ([0,1],["Max","Min"]) && !cb.ticklabelsvisible[]
    @test cb.lowclip[] == p.lowclip[] && cb.highclip[] == p.highclip[]
    side = matrixlegend(f[1,2],p; channel=:strokecolor,nsamples=5,labelmode=2,labelposition=:left)
    @test !side.flipaxis[] && side.ticks[][1] ≈ 0:0.25:1
    @test findall(!isempty,side.ticks[][2]) == [1,3,5]
    inner = matrixlegend(f[3,1],p; vertical=false,labelmode=:ends,values=[-0.5,0,0.5])
    @test inner.ticklabelsvisible[] && inner.ticks[] == ([0.25,0.5,0.75],["0.5","","-0.5"])
    lower = matrixlegend(f[4,1],p,Makie.automatic; vertical=false,labelposition=:bottom,nsamples=4,labelmode=:none)
    @test !lower.flipaxis[] && !lower.ticklabelsvisible[] && length(first(lower.ticks[])) == 4
    top = matrixlegend(f[5,1],p; vertical=false,labelposition=:top,labelmode=:ends,values=[0])
    @test top.flipaxis[] && top.ticklabelsvisible[] && top.ticks[] == ([0.5],["0"])
    external = matrixlegend(f[1,3],p; labelmode=:ends,nsamples=3)
    for w in (820,960)
        Makie.resize!(f,w,540)
        Makie.colorbuffer(f; px_per_unit=1)
        for (bar,d) in ((cb,1),(external,2))
            endpoints = last(bar.blockscene.plots)
            lo, hi = Makie.string_boundingboxes(endpoints)
            box = bar.layoutobservables.computedbbox[]
            @test 0 <= minimum(lo)[d] < maximum(lo)[d] < minimum(box)[d]
            @test maximum(box)[d] < minimum(hi)[d] < maximum(hi)[d] <= f.scene.viewport[].widths[d]
            @test endpoints.text[] == bar.ticks[][2][[1,end]]
        end
    end
    capture(f,"colorbar")
    updatedata!(p,fill(NaN,1,2))
    @test !cb.blockscene.visible[] && !external.blockscene.visible[]
    updatedata!(p,[-2 2])
    @test cb.blockscene.visible[] && cb.ticklabelsvisible[] && cb.ticks[][1] == [0.25,0.75]
    updatedata!(p,[-1 1])
    Makie.update!(p; colormap=:plasma)
    @test !cb.ticklabelsvisible[] && cb.colormap[] == p.colormap[]
    foreach(delete!, (cb,side,inner,lower,top,external))
    @test snapshot(p) == before
    cb = matrixlegend(f[2,1],p; vertical=false,labelmode=:ends)
    deletematrix!(p)
    @test isnothing(cb.parent) && f.content == [ax]
end

@testset "M1 bubble preset and independent styling" begin
    data = MatrixData(value=[-1.0 -0.3 0.3 1.0], pct=[25 50 75 100])
    palette = ["#477CB2","#98CBE1","#E6F2F4","#FFE69B","#F88B52","#CC352F"]
    mapping(fun) = (color=:value=>Scale(), size=:pct=>Scale(fun;domain=(0,100),range=(0,0.9)))
    _, ax, p = matrixplot(data; glyph=Bubble(), colormap=palette, encode=mapping(identity),
                          style=(glyph=(color=:orange,strokewidth=2),))
    f = Figure(size=(590,130),figure_padding=18)
    base = snapshot(p)
    old = (p.glyph_style[],copy(p.marker_colors[]),copy(p.index_map[]))
    default = matrixlegend(f[1,2],p; preset=:size_range)
    @test default.spec.channel == :size && sizes(default) ≈ 0:0.3:0.9
    @test all(e -> e.params.color === :black && e.params.strokewidth == 0, default.entries)
    @test !default.arrangement.vertical && parse.(Float64,visible(default)) == [0,100]
    delete!(default)
    cb = matrixlegend(f[1,1],p; channel=:color,vertical=false,labelmode=:ends,
                      values=[-1,1],labels=["Min","Max"],title="Scaled expression")
    cb.size = 22
    cb.labelfont = :bold
    cb.labelsize = 15
    cb.labelpadding = 14
    k = matrixlegend(f[1,2],p; preset=:size_range, values=25:25:100, cellsize=48,
                     source=:pct, channel=:size, title="Proportion cell expr. (%)")
    circles() = filter(s -> s isa Makie.Scatter,k.axis.scene.plots)
    diameters() = [only(s.markersize[])[1] for s in circles()]
    centers() = [only(s[1][])[1] for s in circles()]
    @test diameters() ≈ Float32[10.8,21.6,32.4,43.2]
    @test diff(centers()) ≈ [21.2,32,42.8] rtol=1e-6
    @test visible(k) == ["25","100"] && cb isa Colorbar
    @show diameters() diff(centers())
    Makie.colorbuffer(f;px_per_unit=1)
    check_bounds(k,f)
    capture(f,"range")
    other = matrixlegend(f[2,1:2],p; preset=:size_range, nsamples=6, gap=8, cellsize=36,
                         color=:transparent,strokecolor=:red,strokewidth=1)
    @test all(e -> e.params.color === :transparent && e.params.strokecolor === :red,other.entries)
    @test length(other.entries) == 6 && all(e -> e.params.color === :black,k.entries)
    hollow = filter(s -> s isa Makie.Scatter,other.axis.scene.plots)
    outer = [only(s.markersize[])[1] + 2s.strokewidth[] for s in hollow]
    @test diff([only(s[1][])[1] for s in hollow]) ≈ (outer[1:end-1]+outer[2:end])/2 .+ 8 rtol=1e-6
    @test (p.glyph_style[],p.marker_colors[],p.index_map[]) == old
    Makie.update!(p; encode=mapping(sqrt))
    @test first(diameters()) ≈ 21.6f0
    @test_throws ArgumentError Makie.update!(k; nsamples=5)
    Makie.update!(other; nsamples=16, labelmode=3, labelposition=:bottom, vertical=false)
    @test length(other.entries) == 16 && length(visible(other)) == 6
    Makie.resize!(f,900,290)
    Makie.colorbuffer(f; px_per_unit=1)
    check_bounds(other,f)
    dense = matrixlegend(f[3,1:2],p; preset=:size_range,values=25:5:100,labels=string.(25:5:100,"%"),
                         cellsize=32,gap=5,labelmode=3,labelposition=:bottom)
    Makie.colorbuffer(f;px_per_unit=1)
    @test length(dense.entries) == 16 && visible(dense) == string.(25:15:100,"%")
    check_bounds(dense,f)
    capture(f,"dense")
    delete!(dense)
    @test_throws ArgumentError Makie.update!(other; nsamples=1)
    @test length(other.entries) == 16
    delete!(other)
    @test k.axis.parent === f && cb.parent === f
    delete!(k)
    delete!(cb)
    @test snapshot(p) == base && isempty(f.content)
    deletematrix!(p)
end

@testset "M1 built-in preset gallery" begin
    f = Figure(size=(960,315),figure_padding=22)
    data = [1 3 6]
    _, _, base = matrixplot(data)
    function key(i,glyph,preset,encode; A=data,kwargs...)
        p = matrixplot!(base,A;glyph,encode,style=(glyph=(color="#147E79",),))
        row,col = fldmod1(i,4)
        Label(f[2row-1,col],"$(nameof(typeof(glyph)))  ·  $preset"; fontsize=16, font=:bold)
        k = matrixlegend(f[2row,col],p; preset, cellsize=44,kwargs...)
        @test_throws ArgumentError matrixlegend(f[5,1],p; preset,unknown=true)
        @test_throws ArgumentError matrixlegend(f[5,1],p; preset,channel=:unrelated)
        return k
    end
    k = key(1,Bubble(),:size_range,(size=:value=>Scale(range=(0.2,0.85)),); A=[0 50 90],color=:steelblue)
    @test length(k.entries) == 4 && all(e -> e.params.color === :steelblue, k.entries)
    t = key(2,Tile(),:swatches,(color=:value=>Levels(6=>:navy,3=>:steelblue,1=>:skyblue),);gap=0)
    @test labels(t) == ["6","3","1"] && [e.params.color for e in t.entries] == [:navy,:steelblue,:skyblue]
    @test diff([only(s[1][])[1] for s in t.axis.scene.plots]) == [44,44]
    @test matrixlegend(f[5,1],base) isa Colorbar
    delete!(only(base.matrix_legends[]).value)
    @test_throws ArgumentError matrixlegend(f[5,1],base;preset=:swatches)
    shapes = key(3,Marker(:circle),:shapes,
        (marker=:value=>Levels(1=>:circle,3=>:rect,6=>:utriangle),); markersize=0.5)
    @test [e.params.marker for e in shapes.entries] == [:circle,:rect,:utriangle]
    @test all(s -> only(s.markersize[]) == Vec2f(22),shapes.axis.scene.plots)
    grades = key(4,NumberGlyph(),:grades,(text=:value=>Bins([2,5],["A","B","C"]),);fontsize=21,gap=8)
    @test labels(grades) == ["value < 2","2 ≤ value < 5","value ≥ 5"]
    @test [only(s.input_text[]) for s in grades.axis.scene.plots] == ["A","B","C"]
    @test all(e -> e.params.fontsize == 21,grades.entries)
    sector = key(5,Sector(),:fractions,(fraction=:value=>Scale(),); A=[0 50 100],
                 radius=0.36,startangle=0,labels=["0%","50%","100%"])
    @test [e.params.fraction for e in sector.entries] == [0,0.5,1]
    @test all(e -> e.params.radius == 0.36 && e.params.startangle == 0,sector.entries)
    @test only(first(sector.entries).commands)[1].kind == :strokepath
    for (i,glyph) in enumerate((Bar(),Lollipop()))
        extra = i == 2 ? (dotsize=0.2,) : (;)
        signed = key(i+5,glyph,:signed,(height=:value=>Scale(range=(-0.4,0.4)),);
                     A=[-1 0 1],direction=:x,baselinewidth=2,baselinelength=0.6,extra...)
        @test [e.params.height for e in signed.entries] ≈ [-0.4,0,0.4]
        for e in signed.entries
            baseline = first(b for (b,_) in e.commands if b.kind === :line)
            @test baseline.positions[1:2] ≈ Point2d[(0,-13.2),(0,13.2)]
            @test first(baseline.widths) == 2
            if glyph isa Lollipop
                dot = last(e.commands)[1]
                @test only(dot.diameters) ≈ Vec2f(8.8)
                @test only(dot.positions) ≈ Point2d(44*e.params.height,0)
            end
        end
    end
    dial = key(8,Dial(),:angles,(angle=:value=>Scale(range=(π,0)),);
               A=[0 50 100],startangle=-π/4,endangle=5π/4,radius=0.33)
    @test parse.(Float64,labels(dial)) == [0,50,100]
    @test [e.params.angle for e in dial.entries] ≈ [π,π/2,0]
    for (e,dir) in zip(dial.entries,Point2d[(-1,0),(0,1),(1,0)])
        needle = only(b for (b,_) in e.commands if b.kind === :line)
        @test last(needle.positions) ≈ 44*0.33*0.85*dir
    end
    Makie.colorbuffer(f;px_per_unit=1)
    capture(f,"gallery")
    Makie.update!(grades;labelmode=:none)
    @test !grades.axis.xticklabelsvisible[] && length(grades.axis.scene.plots) == 3
    positive = matrixplot!(base;glyph=Bar(),encode=(height=:value=>Scale(range=(0.1,0.4)),))
    one = matrixlegend(f[5,1],positive;preset=:signed)
    @test all(>(0),parse.(Float64,labels(one)))
    deletematrix!(base)
end

@testset "M1 preset dispatch, rollback and label recovery" begin
    config = (preset=:size_range,source=:value,values=25:25:100)
    enc = (size=:value=>Scale(domain=(0,100)),color=:value=>Scale())
    layer = Layer(Bubble();encode=enc,legend=(Makie.automatic,config))
    f, ax, p = matrixplot([25 100],layer)
    cb,k = [r.value for r in p.matrix_legends[]]
    @test cb isa Colorbar && k.spec.channel === :size
    Makie.colorbuffer(f; px_per_unit=1)
    @test ax.scene.viewport[].widths[2] > 250
    q = matrixplot!(p,layer;legend=(;config...,position=f[1,4]))
    other = only(q.matrix_legends[]).value
    @test k.inputs !== other.inputs && sizes(k) == sizes(other)
    @test all(e -> e.params.color === :black, other.entries)
    Makie.update!(other; labelmode=:none)
    @test visible(k) == ["25","100"] && isempty(visible(other))
    @test layer.options.legend == (Makie.automatic,config)
    delete!(ax,q)
    @test isnothing(other.axis.parent) && cb.parent === f && k.axis.parent === f
    pos = f[1,5]
    ctx = p.context[]
    state() = (snapshot(p),copy(ctx.layers),copy(ax.scene.plots),copy(p.index_map[]),
               copy(p.batch_indices[]),Set(keys(ctx.graph.inputs)))
    old = state()
    for bad in ((preset=:unknown,), (preset=:swatches,), (channel=:color,), (source=:bad,),
                (fontsize=14,), (label="one",), (samples=[(;)],), (cells=[(1,1)],),
                (layout=identity,size=(40,40)), (nsamples=4,), (labels=["a","b"],))
        @test_throws ArgumentError matrixlegend(pos,p;config...,bad...)
        @test state() == old
    end
    @test_throws ArgumentError matrixlegend(pos,p,:value;values=1:3,preset=:size_range)
    @test_throws ArgumentError matrixlegend(pos,p,GlyphLegend(;cells=[(1,1)]);preset=:size_range)
    @test_throws ArgumentError matrixplot!(p,[5 6];glyph=Bubble(),encode=enc,
        legend=((position=pos,preset=:size_range),(position=pos,preset=:angles)))
    @test state() == old
    delete!(k)
    @test cb.parent === f && !isempty(p.index_map[])
    deletematrix!(p)
    @test f.content == [ax]

    f, ax, p = matrixplot([1 10];glyph=Bubble(),encode=(size=:value=>Scale(),color=:value=>Scale()),
        legend=((preset=:size_range,labels=["A","B","C","D"]),
                (channel=:color,nsamples=2,labelmode=:ends,labels=["lo","hi"])))
    k, cb = [r.value for r in p.matrix_legends[]]
    before = (k.inputs,k.entries,k.spec)
    @test_throws ArgumentError Makie.update!(k;nsamples=5)
    @test (k.inputs,k.entries,k.spec) === before
    for empty in (fill(5,1,2),fill(NaN,1,2))
        updatedata!(p,empty)
        @test isempty(k.entries) && !k.axis.scene.visible[] && !cb.blockscene.visible[]
        updatedata!(p,[1 10])
        @test visible(k) == ["A","D"] && k.axis.scene.visible[] && cb.blockscene.visible[]
    end
    Makie.update!(k;nsamples=3,labels=["low","mid","high"])
    @test visible(k) == ["low","high"]
    deletematrix!(p)

    f, ax, p = matrixplot([1 100];glyph=Bubble(),encode=(size=:value=>Scale(log10),))
    k = matrixlegend(f[1,2],p;preset=:size_range)
    @test sizes(k) ≈ [0,0.5,1]
    Makie.update!(p;encode=(size=:value=>Custom{false}(),))
    @test labels(k) == ["x1","x8"]
    Makie.update!(p;encode=(size=:value=>Levels(1=>0.1,100=>0.5),))
    @test !k.axis.scene.visible[]
    @test_throws ArgumentError matrixlegend(f[1,3],p;preset=:size_range)
    deletematrix!(p)
end

end
