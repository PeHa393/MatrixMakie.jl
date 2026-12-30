using Test, GLMakie, MatrixMakie, Printf
import Makie
include("phase5_probe.jl")
include("gap_fixture.jl")
include("../examples/phase5_interaction.jl")

function on_screen(run,f)
    screen = display(GLMakie.Screen(visible=false),f)
    try
        frame() = Makie.colorbuffer(screen)
        frame()
        run(frame)
    finally
        GLMakie.destroy!(screen)
    end
end

function sample(p,xy)
    a = p.context[].axis
    events(a).mouseposition[] = Tuple(xy)
    native,k = Makie.pick(a.scene,xy)
    hit = pickcell(p)
    if !isnothing(hit)
        @test hit.plot === native && hit.index == k
    end
    return mousecell(p),hit,native,k
end

@testset "5.4b Native tiles and current masks" begin
    A = [1 2 3;4 5 6]
    D = MatrixData(A;colweights=[2,2,1])
    L = MatrixLayout(D;rowperm=[2,1],colperm=[3,1,2])
    f,a,p = matrixplot(D;layout=L,axis=(limits=(0,6,0,2),))
    gap = MatrixLayout(D;rowperm=[2,1],colperm=[3,1,2],colgroups=[1,1,2],colgap=1)
    on_screen(f) do frame
        for (layout,mask) in ((L,nothing),(L,Upper),(gap,nothing),(gap,Where(_ -> false)),(L,nothing))
            updatedata!(p=>D;layout)
            Makie.update!(p;mask)
            frame()
            for r in 1:2,c in 1:3
                pos,hit,plot,k = sample(p,cellcenter(p,r,c;space=:figure))
                id = [6 2 4;5 1 3][r,c]
                @test pos.i+2(pos.j-1) == id
                if isnothing(mask) || (mask === Upper && r < c)
                    @test hit.layer === p && hit.cell.value == A[id]
                    if layout === L && isnothing(mask)
                        @test plot isa Makie.Heatmap && k == c+3*(2-r) && [5,1,3,6,2,4][k] == id
                    else
                        @test plot isa Makie.Scatter && p.rectangle_indices[][k] == id
                    end
                else
                    @test isnothing(hit)
                end
            end
            if layout === gap
                @test all(isnothing,sample(p,cellcenter(p,1,1;space=:figure) .+ Vec2d(a.scene.viewport[].widths[1]/6,0))[1:2])
            end
        end
        B = Matrix{Union{Missing,Int}}(A)
        B[2,3] = missing
        updatedata!(p,B)
        frame()
        xy = cellcenter(p,1,1;space=:figure)
        @test isnothing(sample(p,xy)[2])
        Makie.update!(p;missingcolor=:gray)
        frame()
        @test ismissing(sample(p,xy)[2].cell.value)
    end
end

function displaced!(pen; kind, color)
    if kind == :dot
        Makie.scatter!(pen,1cw,0;markersize=0.45cs,color)
    elseif kind == :line
        Makie.linesegments!(pen,[(0.3cw,0),(0.7cw,0)];linewidth=9,color)
    else
        Makie.text!(pen,0,0;text=kind,fontsize=40,color)
    end
end

@testset "5.4b Cross-cell picks, occlusion and batch changes" begin
    f,a,p = matrixplot([1 2 3;4 5 6];figure=(size=(700,480),),gridvisible=true,gridwidth=12)
    ctx = p.context[]
    q = matrixplot!(p,[7 8 9;10 11 12];glyph=displaced!,mask=c -> c.i == c.j == 1,
                    encode=(kind=:dot,color=:orange))
    on_screen(f) do frame
        xy = cellcenter(p,1,2;space=:figure)
        pos,hit,_,_ = sample(p,xy)
        @test pos.value == 2 && hit.layer === q && hit.cell.value == 7
        old = hit.plot
        Makie.update!(q;encode=(kind=:line,color=:orange))
        frame()
        @test !haskey(ctx.picks,old)
        xy = cellanchor(p,1,1,:right;space=:figure)
        pos,hit,plot,k = sample(p,xy)
        @test plot === only(q.plots) && k == 2 && hit.cell.value == 7
        overlay = linesegments!(a, Point2f[(1,1),(1,2)]; linewidth=15,inspectable=false)
        frame()
        _,hit,plot,_ = sample(p,xy)
        @test plot === overlay && isnothing(hit)
        save5(frame(),"overlap")
        delete!(a,overlay)
        Makie.update!(q;visible=false)
        frame()
        _,hit,plot,_ = sample(p,xy)
        @test plot === first(ctx.grid.plots) && isnothing(hit)
        matrixgrid!(q;gridvisible=false)
        frame()
        @test sample(q,xy)[2].layer === p
        Makie.update!(q;visible=true,mask=c -> c.row==1,
                      encode=(kind=c->("HH","","X")[c.col],color=:black))
        frame()
        for (c,dx,idx) in ((1,-15,1),(1,15,2),(3,0,3))
            xy = cellcenter(p,1,c;space=:figure) .+ Vec2d(dx,0)
            pos,hit,plot,k = sample(p,xy)
            @test plot === only(q.plots) && k == idx && hit.cell.j == c && hit.layer === q
        end
        matrixvisible!(q,false)
        frame()
        @test all(isnothing,sample(p,xy)[1:2]) && !isnothing(cellat(p,1,1))
        matrixvisible!(p,true)
        delete!(a,p)
        r = matrixplot!(q;glyph=Bubble(),encode=(color=:red,))
        frame()
        xy = cellcenter(r,2,1;space=:figure)
        @test sample(q,xy)[2].layer === r
        foreign = matrixplot!(a,ones(2,3))
        frame()
        @test isnothing(sample(q,xy)[2])
        deletematrix!(q)
        @test isempty(ctx.picks) && foreign in a.scene.plots
    end
end

@testset "5.4b E7 on the full C4 layout" begin
    D = correlations()
    L = MatrixLayout(D;rowgroups=:group,colgroups=:group,rowgap=[0.5,0.25,0.75],colgap=[0.2,0.8,0.4])
    f,a,p = matrixplot(D;layout=L,gridvisible=true,blockvisible=true)
    on_screen(f) do frame
        # Check the same centers and gap with full and conditional outlines.
        for (empty, outlines) in ((false,nothing),(true,nothing),(false,nothing),(false,Diag),(true,Diag))
            matrixgrid!(p;blockmask=outlines)
            Makie.update!(p;mask=empty ? Where(_->false) : nothing)
            frame()
            for r in 1:11,c in 1:11
                pos,hit,_,_ = sample(p,cellcenter(p,r,c;space=:figure))
                @test (pos.i,pos.j) == (r,c)
                @test empty ? isnothing(hit) : hit.layer === p && (hit.cell.i,hit.cell.j)==(r,c)
            end
            xy = Makie.project(a.scene,Point2d(3.1,9.25)) .+ minimum(a.scene.viewport[])
            @test all(isnothing,sample(p,xy)[1:2])
        end
    end
end

@testset "5.4c E2 stationary pointer and all 21 probes" begin
    f,a,p,stars,cb = star_chart()
    ids = [i+11(j-1) for j in 1:11 for i in 1:j-1 if abs(R[i,j])>=0.70]
    keep = [12,23,24,35,56,58,79]
    @test setdiff(ids,keep) == [34,36,46,47,57,60,70,80,81,84,93,104,108,114]
    on_screen(f) do frame
        base() = (p.positions[],p.diameters[],p.marker_colors[],p.marker_colorrange[],cb.ticks[])
        baseline = deepcopy(base())
        @test all(x -> length(x)==121,baseline[1:3])
        Makie.update!(stars;visible=false)
        reference = copy(frame())
        Makie.update!(stars;visible=true)
        for (name,t,v,n) in (("070",0.70,true,21),("080",0.80,true,7),("hidden",0.80,false,0),
                             ("restored",0.80,true,7),("reset",0.70,true,21))
            switch!(a,stars,t,v)
            image = frame()
            @test base() == baseline && cb in f.content && length(stars.index_map[])==n
            if name=="080"
                @test pickcell(stars).layer === p && mousecell(p).value == R[46]
            end
            if !v
                @test image[round(Int,end*0.3):end,:] == reference[round(Int,end*0.3):end,:]
            end
            name=="reset" || save5(image,"e2-$name")
            countstars = 0
            for id in ids
                i,j = Tuple(CartesianIndices(R)[id])
                xy = cellcenter(p,i,j;space=:figure)
                pos,hit,plot,k = sample(p,xy)
                expectstar = v && abs(R[id])>=t
                @test expectstar == (v && (t==0.70 || id in keep))
                @test (pos.i,pos.j,pos.value) == (i,j,R[id])
                @test hit.layer === (expectstar ? stars : p)
                @test (hit.cell.i,hit.cell.j,hit.cell.value) == (i,j,R[id])
                countstars += hit.layer === stars
                println("E2 ",name," ",id," ",xy," ",hit.layer === stars ? "star" : "bubble",
                        " ",typeof(plot)," ",k," ",hit.cell.value)
            end
            @test countstars==n
            sample(p,cellcenter(p,2,5;space=:figure))
        end
    end
end

@testset "5.4b Live ordering, metadata and across-gap picks" begin
    D = MatrixData([1 2 3;4 5 6];rowdata=(name=["R","S"],),rownames=:name)
    gap = MatrixLayout(D;colgroups=[1,2,2],colgap=1)
    f,a,p = matrixplot(D;layout=gap)
    q = matrixplot!(p,fill(10,2,3);glyph=displaced!,mask=c->c.row==c.col==1,
                    encode=(kind=:dot,color=:red))
    front = matrixplot!(p;glyph=Bubble(),encode=(size=0.6,color=:blue))
    on_screen(f) do frame
        pixel = cellcenter(p,1,1;space=:figure)
        pos,hit,_,_ = sample(p,pixel .+ Vec2d(a.scene.viewport[].widths[1]/4,0))
        @test isnothing(pos) && hit.layer === q && hit.cell.rowname=="R"
        Makie.update!(q;encode=(kind="X",color=:black))
        frame()
        @test sample(p,pixel)[2].layer === front
        Makie.update!(front;visible=false)
        D.rowdata.name[1] = "T"
        notifymeta!(q;rowdata=(:name,))
        B = fill(9,2,3)
        B[2,2] = 14
        updatedata!(q=>B;layout=MatrixLayout(D;rowperm=[2,1],colperm=[2,1,3],colgroups=[2,1,2],colgap=1))
        frame()
        hit = sample(p,cellcenter(p,1,1;space=:figure))[2]
        @test hit.layer === q && hit.cell.value == 14 && hit.cell.rowname == "S"
        B[2,2] = 30
        D.rowdata.name[2] = "U"
        notifydata!(q,:value)
        notifymeta!(p;rowdata=(:name,))
        frame()
        after = sample(p,cellcenter(p,1,1;space=:figure))[2]
        @test after.cell.value == 30 && after.cell.rowname == "U" && hit.cell.value == 14
    end
end

@testset "5.4d E5 bubble, blank and mirror ink" begin
    f,a,p = region(7)
    digits = only(filter(x -> x isa MatrixMakie.MatrixPlot && x.mask[] === Lower,a.scene.plots))
    on_screen(f) do frame
        for zoom in (false,true)
            if zoom
                xlims!(a,0,6)
                ylims!(a,5,11)
                frame()
            end
            for (name,x,y,id,layer) in (("bubble",1.5,10.5,98,p),("blank",1.93,10.5,98,nothing),
                                        ("text",0.5,9.5,108,digits))
                target = Makie.project(a.scene,Point2d(x,y)) .+ minimum(a.scene.viewport[])
                xy = id==108 ? text_pixel(a,target) : target
                pos,hit,plot,k = sample(p,xy)
                for c in (pos,cellat(p,x,y))
                    @test c.i+11(c.j-1)==id && c.value==0.79
                    @test (c.rowname,c.colname) == (id==98 ? ("gear","am") : ("am","gear"))
                end
                if isnothing(layer)
                    @test isnothing(hit)
                else
                    @test hit.layer === layer && hit.cell.i+11(hit.cell.j-1)==id && hit.cell.value==0.79
                end
                println("E5 zoom=",zoom," ",name," ",xy," ",id," ",typeof(plot)," ",k)
                if !zoom
                    caption = text!(f.scene,Point2f(35,725);text="Probe    $name    ($x, $y)",
                                    fontsize=16,color="#34475B",space=:pixel)
                    ring = scatter!(f.scene,[Point2f(xy)];color=:transparent,strokecolor="#101C2C",
                                    strokewidth=1.5,marker=Circle,markersize=23,space=:pixel)
                    save5(frame(),"e5-$name")
                    delete!(f.scene,ring)
                    delete!(f.scene,caption)
                    frame()
                end
            end
        end
    end
end

@testset "5.4e Gap geometry, visibility and topmost native ink" begin
    D,order,_ = gap_fixture()
    L = MatrixLayout(D;order...,rowgap=e -> e.index == 1 ? e.data.area[1]/8 : 0.75,colgap=0.5)
    f,a,p = matrixplot(D;layout=L,figure=(size=(700,650),))
    pixel(x,y) = Makie.project(a.scene,Point2d(x,y)) .+ minimum(a.scene.viewport[])
    on_screen(f) do frame
        for step in (:initial,:rejected,:updated,:empty,:reversed)
            if step === :rejected
                @test_throws ArgumentError updatemeta!(p;rowdata=(area=[-1,1,3],))
                @test matrixlayout(p) === L
            elseif step === :updated
                updatemeta!(p;rowdata=(area=[4,1,3],))
            elseif step === :empty
                Makie.update!(p;mask=Where(_ -> false))
            elseif step === :reversed
                Makie.update!(p;mask=nothing)
                limits!(a,5.45,0.1,5.2,0.1)
            end
            frame()
            if step === :reversed
                @test all(pixel(1,1) .> pixel(4,4))
            end
            for i in 1:3,j in 1:4
                xy = cellcenter(p,i,j;space=:figure)
                pos,hit,obj,k = sample(p,xy)
                value = D.value[order.rowperm[i],order.colperm[j]]
                @test (pos.row,pos.col,pos.value) == (i,j,value)
                @test step === :empty ? isnothing(hit) : hit.layer === p && hit.cell.value == value
                @test isnothing(gapat(p,cellcenter(p,i,j)))
                println(step," cell ",(i,j)," pixel=",xy," value=",value," pick=",typeof(obj)," ",k)
            end
            for (x,y) in ((0.5,first(rowgaps(p)).center),(0.5,2.375),(3.25,1.0),
                          (3.25,first(rowgaps(p)).center),(3.25,2.375))
                xy = pixel(x,y)
                pos,hit,obj,k = sample(p,xy)
                gap = gapat(p,x,y)
                @test isnothing(pos) && isnothing(hit) && isnothing(cellat(p,x,y))
                @test !isnothing(gap.row) == (y != 1) && !isnothing(gap.col) == (x == 3.25)
                println(step," gap ",(x,y)," pixel=",xy," pick=",typeof(obj)," ",k)
            end
        end
        matrixvisible!(p,false)
        frame()
        @test !isnothing(gapat(p,3.25,2.375)) && all(isnothing,sample(p,pixel(3.25,2.375))[1:2])
        matrixvisible!(p,true)
        a.xreversed = a.yreversed = false
        autolimits!(a)
        dot!(pen) = Makie.scatter!(pen,0.625cw,0;markersize=0.32cs,color=:red)
        q = matrixplot!(p;glyph=dot!,mask=c -> c.row == 2 && c.col == 2)
        frame()
        target = pixel(3.25,3.25)
        pos,hit,plot,k = sample(p,target)
        @test isnothing(pos) && hit.layer === q && (hit.cell.row,hit.cell.col) == (2,2)
        @test gapat(p,3.25,3.25).col.index == 1
        println("cross-cell pixel=",target," pick=",typeof(plot)," ",k)
        rg,cg = gapvars(p,:row),gapvars(p,:col)
        opts = (inspectable=false,xautolimits=false,yautolimits=false)
        hlines!(a,rg.centers;color=:steelblue,linewidth=3,opts...)
        overlay = vlines!(a,cg.centers;color=:orange,linewidth=7,opts...)
        save5(frame(),"gl-cross")
        pos,hit,plot,k = sample(p,target)
        @test isnothing(pos) && isnothing(hit) && plot === only(overlay.plots)
        println("decorated pixel=",target," pick=",typeof(plot)," ",k)
    end
end
