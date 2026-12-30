function sample6s(p,i,j,dx,dy,kind;owner=p,position=(i,j))
    a=p.context[].axis
    xy=cellcenter(p,i,j;space=:figure,index=:original) .+ Vec2d(dx,dy)
    events(a).mouseposition[]=Tuple(xy)
    plot,k=Makie.pick(a.scene,xy)
    hit=pickcell(p)
    point=mousecell(p)
    println("xy=",xy," viewport=",a.scene.viewport[]," native=",isnothing(plot) ? nothing : Makie.plotkey(plot),
            " #",k," position=",isnothing(point) ? nothing : (point.i,point.j),
            " original=",isnothing(hit) ? nothing : (hit.cell.i,hit.cell.j,hit.cell.value))
    @test (isnothing(point) ? nothing : (point.i,point.j))==position
    if isnothing(kind)
        @test isnothing(hit)
    else
        @test plot isa kind && !isnothing(hit)
        isnothing(hit) && error("missing matrix pick")
        @test hit.plot===plot && hit.index==k && hit.layer===owner
        @test (hit.cell.i,hit.cell.j)==(i,j)
        @test hit.cell.value==owner.binding[].data.value[i,j]
    end
    return hit
end

function bridge6s!(pen;curve)
    if curve
        arc=Makie.EllipticalArc(120,-280,450,280,0,0,π)
        Makie.lines!(pen,Makie.BezierPath([arc]);color=(:red,0.75),linewidth=9)
    else
        Makie.poly!(pen,Rect2d(-50,-20,185,40);color=(:steelblue,0.65))
    end
    # Centerline is inside the cell. The outer 4 pixels extend into its right gap.
    Makie.lines!(pen,Makie.BezierPath([Makie.MoveTo(98,-60),Makie.LineTo(98,-30)]);
                 color=:green,linewidth=12)
end
