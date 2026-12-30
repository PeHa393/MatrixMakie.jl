const GRID_DEFAULTS = (gridvisible=false, gridcolor=:gray80, gridwidth=0.5,
                       blockvisible=false, blockcolor=:black, blockwidth=1.5, gridmask=nothing)
const GRID_KEYS = keys(GRID_DEFAULTS)

function checked_grid(options)
    for kind in (:grid, :block)
        width = options[Symbol(kind,:width)]
        width isa Real && isfinite(width) && width >= 0 || throw(ArgumentError("invalid $kind width"))
        options[Symbol(kind,:visible)] isa Bool || throw(ArgumentError("invalid $kind visibility"))
        Makie.to_color(options[Symbol(kind,:color)])
    end
    structural(options.gridmask) || throw(ArgumentError("gridmask requires a structural region"))
    return options
end

function grid_options(theme, style, kwargs)
    base = fields_of(get(theme, :style, (;)))
    out = GRID_DEFAULTS
    for (kind, suffix, field) in ((:grid,:visible,:visible),(:grid,:color,:color),(:grid,:width,:linewidth),
                                  (:block,:visible,:visible),(:block,:color,:color),(:block,:width,:linewidth))
        name = Symbol(kind,suffix)
        value = get(fields_of(get(base,kind,(;))),field,out[name])
        value = Makie.to_value(get(theme,name,value))
        value = get(fields_of(get(style,kind,(;))),field,value)
        out = merge(out, (; name => get(kwargs,name,value)))
    end
    return checked_grid(merge(out, (gridmask=get(kwargs,:gridmask,nothing),)))
end

# Merge touching intervals along each direction. Positive gaps split the lines.
function grid_segments(L, blocks, mask=nothing)
    points = Makie.Point2d[]
    for vertical in (true,false)
        a,b = vertical ? (L.x,L.y) : (L.y,L.x)
        point(u,v) = vertical ? Makie.Point2d(u,v) : Makie.Point2d(v,u)
        edges = Dict{Float64,Vector{Int}}()
        for block in a.blocks
            for i in (blocks ? (first(block),last(block)) : block)
                for x in (a.lo[i],a.hi[i])
                    blocks && x != minimum(@view a.lo[block]) && x != maximum(@view a.hi[block]) && continue
                    push!(get!(edges,x,Int[]),i)
                end
            end
        end
        if isnothing(mask)
            lo,hi = first(b.lo),first(b.hi)
            for k in 2:length(b.lo)
                if b.lo[k] > hi || b.hi[k] < lo
                    for x in keys(edges)
                        push!(points,point(x,lo),point(x,hi))
                    end
                    lo,hi = b.lo[k],b.hi[k]
                else
                    lo,hi = min(lo,b.lo[k]),max(hi,b.hi[k])
                end
            end
            for x in keys(edges)
                push!(points,point(x,lo),point(x,hi))
            end
        else
            for (x,adjacent) in edges
                for j in (vertical ? reverse(eachindex(b.lo)) : eachindex(b.lo))
                    any(i -> selected(mask, vertical ? (row=j,col=i) : (row=i,col=j)), adjacent) || continue
                    p = point(x,b.lo[j])
                    if !isempty(points) && last(points) == p && points[end-1][vertical ? 1 : 2] == x
                        points[end] = point(x,b.hi[j])
                    else
                        push!(points,p,point(x,b.hi[j]))
                    end
                end
            end
        end
    end
    return points
end

function native_grid!(ctx, active)
    ax, saved = ctx.axis, ctx.grid.restored
    if active
        for k in (:xgridvisible,:ygridvisible,:xminorgridvisible,:yminorgridvisible)
            if getproperty(ax,k)[]
                push!(saved,k)
                setproperty!(ax,k,false)
            end
        end
    else
        for obj in ax.scene.plots
            obj isa MatrixPlot && obj.context[] !== ctx || continue
            other = obj.context[].grid
            if other.options.gridvisible || other.options.blockvisible
                append!(other.restored,saved)
                empty!(saved)
                return
            end
        end
        for k in saved
            getproperty(ax,k)[] || setproperty!(ax,k,true)
        end
        empty!(saved)
    end
end

function install_grid!(ctx)
    g, ax, grid = ctx.graph, ctx.axis, ctx.grid
    o = grid.options
    o.gridvisible || o.blockvisible || return
    native_grid!(ctx,true)
    Makie.add_input!((_,x) -> Ref{Any}(x),g,:gridmask,o.gridmask)
    map!(g, [:geometry,:gridmask], :gridpoints) do L, mask
        grid_segments(L,false,mask)
    end
    map!(L -> grid_segments(L,true), g, :geometry, :blockpoints)
    for kind in (:grid,:block)
        flag = Symbol(kind,:visible)
        show = Symbol(:show_,kind)
        Makie.add_input!(g,flag,o[flag])
        map!(&,g,[:matrix_visible,flag],show)
        lines = Makie.linesegments!(ax, g[Symbol(kind,:points)]; visible=g[show],
            color=o[Symbol(kind,:color)],linewidth=o[Symbol(kind,:width)],
            inspectable=false, xautolimits=false, yautolimits=false)
        push!(grid.plots,lines)
    end
    # Insert once at the background/foreground boundary, preserving user plot order.
    plots = ax.scene.plots
    k = findfirst(p -> haskey(ctx.layers,p), plots)
    k += plots[k].glyph[] isa Tile
    for (i,lines) in enumerate(grid.plots)
        filter!(q -> q !== lines,plots)
        insert!(plots,k+i-1,lines)
    end
    sync_draw_order!(ax.scene)
end

"""Change shared grid or block options from any live layer. Use gridmask=Lower, Upper | Diag or nothing."""
function matrixgrid!(p::MatrixPlot; kwargs...)
    issubset(keys(kwargs),GRID_KEYS) || throw(ArgumentError("unknown matrix grid option"))
    ctx = matrix_context(p)
    grid = ctx.grid
    old = grid.options
    o = checked_grid(merge(old,(;kwargs...)))
    grid.options = o
    if isempty(grid.plots)
        install_grid!(ctx)
    else
        active = o.gridvisible || o.blockvisible
        active == (old.gridvisible || old.blockvisible) || native_grid!(ctx,active)
        Makie.update!(ctx.graph; o.gridvisible,o.blockvisible,o.gridmask)
        for (kind,lines) in zip((:grid,:block),grid.plots)
            Makie.update!(lines; color=o[Symbol(kind,:color)],linewidth=o[Symbol(kind,:width)])
        end
    end
    return p
end

function release_grid!(ctx)
    for lines in ctx.grid.plots
        delete!(ctx.axis,lines)
    end
    empty!(ctx.grid.plots)
    native_grid!(ctx,false)
end
