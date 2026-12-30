function cell_position(p, pt, space)
    space === :data && return pt
    scene = p.context[].axis.scene
    localpt = Makie.project(scene,pt)
    space === :pixel && return localpt
    space === :figure && return localpt + minimum(scene.viewport[])
    throw(ArgumentError("space must be :data, :pixel or :figure"))
end

cellcenter(p::MatrixPlot, row, col; space=:data, index=:display) =
    cell_position(p, cellcenter(matrixlayout(p),row,col; index), space)
cellanchor(p::MatrixPlot, row, col, anchor; space=:data, index=:display) =
    cell_position(p, cellanchor(matrixlayout(p),row,col,anchor; index), space)

function cellrect(p::MatrixPlot, row, col; space=:data, index=:display)
    rect = cellrect(matrixlayout(p),row,col; index)
    space === :data && return rect
    a = cell_position(p, Makie.Point2d(minimum(rect)),space)
    b = cell_position(p, Makie.Point2d(maximum(rect)),space)
    return Makie.Rect2d(min.(a,b),abs.(b-a))
end

"""Look up the current layer's cell in data coordinates, ignoring masks and visibility."""
function cellat(p::MatrixPlot, x::Real, y::Real)
    L = matrixlayout(p)
    col = interval_index(L.x, x, false)
    row = interval_index(L.y, y, true)
    (isnothing(row) || isnothing(col)) && return nothing
    return CellContext(p.binding[].data, p.metadata[].values, L, row, col)
end

cellat(p::MatrixPlot, xy) = cellat(p, xy[1], xy[2])

function interactive(ctx)
    ax = ctx.axis
    ctx.graph.matrix_visible[] || return false
    v = ax.scene.viewport[]
    xy = Makie.events(ax).mouseposition[]
    return all(minimum(v) .<= xy .<= maximum(v))
end

"""Return the current layer's cell under the pointer, even over an unpainted area."""
function mousecell(p::MatrixPlot)
    ctx = matrix_context(p)
    return interactive(ctx) ? cellat(p,Makie.mouseposition(ctx.axis)) : nothing
end

function picked_cell(ctx, plot, index)
    native = plot
    if plot isa Makie.Plot && parent(plot) isa CellPaths
        wrapper = parent(plot)
        plot in wrapper.plots || return nothing
        plot = wrapper
    end
    owner = get(ctx.picks,plot,nothing)
    isnothing(owner) && return nothing
    layer, batch = owner
    layer.layer_visible[] && plot.visible[] || return nothing
    ids = if haskey(layer,:use_heatmap)
        plot isa Makie.Heatmap ? layer.heatmap_indices[] : layer.rectangle_indices[]
    else
        layer.batch_indices[][batch]
    end
    checkbounds(Bool,ids,index) && ids[index] > 0 || return nothing
    L = ctx.graph.geometry[]
    j,i = divrem(ids[index]-1,length(L.y.perm))
    row,col = display_indices(L,i+1,j+1,:original)
    cell = CellContext(layer.binding[].data,ctx.graph.metadata[].values,L,row,col)
    return (;layer,plot=native,index,cell)
end

"""Resolve the backend's single topmost pick. Background, decorations and unsupported picks return nothing."""
function pickcell(p::MatrixPlot)
    ctx = matrix_context(p)
    interactive(ctx) || return nothing
    return picked_cell(ctx,Makie.pick(ctx.axis.scene)...)
end
