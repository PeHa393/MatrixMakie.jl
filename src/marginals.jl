function release_variables!(ctx,key)
    g = pop!(ctx.variables,key,nothing)
    isnothing(g) && return
    # External plots keep their last values, without subscribing to a replacement binding.
    Makie.ComputePipeline.unsafe_disconnect_from_parents!(g)
end

function axis_dimension(dim)
    dim === :col && return :x
    dim === :row && return :y
    throw(ArgumentError("expected :col or :row"))
end

"""Reactive axis geometry in display order. Pass the fields directly to native Makie plots."""
function axisvars(p::MatrixPlot, dim)
    ctx = matrix_context(p)
    side = axis_dimension(dim)
    g = get!(Makie.ComputeGraph,ctx.variables,:metadata)
    fields = (:centers,:widths,:lo,:hi,:perm,:blocks,:limits)
    nodes = map(fields) do field
        name = Symbol(side,field)
        if !haskey(g,name)
            map!(L -> getproperty(getproperty(L,side),field), g, ctx.graph.geometry, name)
        end
        g[name]
    end
    return (; ctx, dim, key=ctx.layers[p], NamedTuple{fields}(nodes)...)
end

"""
    gapvars(p, dim)

Get shared read-only Makie nodes for the gaps on `:row` or `:col`. Pass
`lo`, `hi`, `centers`, `widths`, `rects`, `before`, `after` and `levels` directly
to native plots or use `[]` to read their current vectors. Entries correspond
to [`rowgaps`](@ref) or [`colgaps`](@ref), including zero widths. One block
gives empty vectors. After the last layer is deleted the nodes keep their
last values. Native decorations remain under the caller's control.

For spans that may become empty, disable automatic limits on both axes,
e.g. `hspan!(ax, r.lo, r.hi; xautolimits=false, yautolimits=false)`.
"""
function gapvars(p::MatrixPlot, dim)
    ctx = matrix_context(p)
    side = axis_dimension(dim)
    g = get!(Makie.ComputeGraph,ctx.variables,:metadata)
    fields = (:lo,:hi,:centers,:widths,:rects,:before,:after,:levels)
    names = map(k -> Symbol(side,:gap_,k), fields)
    if !haskey(g,first(names))
        map!(g, [ctx.graph.geometry], collect(names)) do L
            gaps = dim === :row ? rowgaps(L) : colgaps(L)
            n = length(gaps)
            lo, hi, centers, widths = ntuple(_ -> Vector{Float64}(undef,n), 4)
            rects = Vector{Makie.Rect2d}(undef,n)
            before, after = Vector{AxisBlock}(undef,n), Vector{AxisBlock}(undef,n)
            levels = Vector{Union{Nothing,Symbol}}(undef,n)
            for (i,b) in enumerate(gaps)
                lo[i], hi[i], centers[i], widths[i] = b.lo, b.hi, b.center, b.width
                rects[i], before[i], after[i], levels[i] = b.rect, b.before, b.after, b.level
            end
            return lo, hi, centers, widths, rects, before, after, levels
        end
    end
    return NamedTuple{fields}(map(k -> g[k], names))
end

"""Map shared metadata to display order, optionally applying f to each original entry."""
axismeta(a, field::Symbol) = axismeta(identity,a,field)
function axismeta(f, a, field::Symbol)
    axis = a.dim === :row ? :rowdata : :coldata
    haskey(a.ctx.variables,:metadata) || throw(ArgumentError("matrix has been deleted"))
    meta = a.ctx.graph.metadata
    haskey(meta[].values[axis],field) || throw(ArgumentError("unknown $axis field :$field"))
    return axis_values(a, :metadata, meta, m -> m.versions[axis][field],
                       m -> map(f,m.values[axis][field]))
end

"""Apply f once to each complete column or row of a bound matrix, then permute for display."""
function axisstat(f, a, field::Symbol)
    haskey(a.ctx.graph.inputs,a.key) || throw(ArgumentError("binding has been deleted"))
    binding = a.ctx.graph[a.key]
    haskey(binding[].data,field) || throw(ArgumentError("unknown matrix :$field"))
    slices = a.dim === :row ? eachrow : eachcol
    return axis_values(a, a.key, binding, b -> b.versions[field], b -> map(f,slices(b.data[field])))
end

function axis_values(a, key, input, version, evaluate)
    g = get!(Makie.ComputeGraph,a.ctx.variables,key)
    result, display = gensym(:values), gensym(:display)
    Makie.register_computation!(g,[input],[result]) do inputs, _, cached
        data = only(inputs)
        v = version(data)
        !isnothing(cached) && first(only(cached)) == v && return nothing
        return (Ref{Any}((v,evaluate(data))),)
    end
    map!((values,order) -> Ref{Any}(last(values)[order]),g,[g[result],a.perm],display)
    return g[display]
end

struct MarginalLink <: Function
    axis::Makie.Axis
    dim::Symbol
    peers::Vector{Makie.Axis}
    handles::Vector{Makie.Observables.ObserverFunction}
    local_handles::Vector{Makie.Observables.ObserverFunction}
end

function (link::MarginalLink)(area)
    a = link.axis
    b = a.scene.viewport[]
    l,h = minimum(area),maximum(area)
    s,t = minimum(b),maximum(b)
    a.scene.viewport[] = link.dim === :x ? Makie.BBox(l[1],h[1],s[2],t[2]) :
                                          Makie.BBox(s[1],t[1],l[2],h[2])
end

# The marginal scene calls off on deletion, including when it goes away before the matrix.
function Makie.Observables.off(obs::Makie.Observables.AbstractObservable,link::MarginalLink)
    removed = invoke(Makie.off,Tuple{Makie.Observables.AbstractObservable,Any},obs,link)
    removed || return false
    links = link.dim === :x ? :xaxislinks : :yaxislinks
    for peer in link.peers
        filter!(a -> a !== link.axis,getproperty(peer,links))
        filter!(a -> a !== peer,getproperty(link.axis,links))
    end
    filter!(h -> h.f !== link,link.handles)
    foreach(Makie.off,link.local_handles)
    return true
end

function release_margins!(ctx)
    for handle in copy(ctx.margins)
        filter!(other -> other !== handle, handle.f.axis.blockscene.deregister_callbacks)
        Makie.off(handle)
    end
end

"""Create a native Axis linked to the matrix's column (:col) or row (:row) viewport."""
function marginalaxis(position, p::MatrixPlot, dim; kwargs...)
    ctx = matrix_context(p)
    d = axis_dimension(dim)
    main = ctx.axis
    reverse = Symbol(d,:reversed)
    scale = Symbol(d,:scale)
    margin = Symbol(d,:autolimitmargin)
    links = Symbol(d,:axislinks)
    current = getproperty(main,reverse)[]
    limits = Makie.convert_limit_attribute(get(kwargs,:limits,(nothing,nothing)))
    shared = limits[d === :x ? 1 : 2]
    (isnothing(shared) || all(isnothing,shared)) ||
        throw(ArgumentError("set shared limits on the matrix axis"))
    (get(kwargs,reverse,current) == current && get(kwargs,scale,identity) === getproperty(main,scale)[] === identity &&
     isnothing(get(kwargs,:aspect,nothing)) && isnothing(get(kwargs,:autolimitaspect,nothing))) ||
        throw(ArgumentError("marginal axis conflicts with the shared direction"))
    before = main.targetlimits[]
    mx,my = Makie.convert_limit_attribute(main.limits[])
    side_limits = d === :x ? (mx,limits[2]) : (limits[1],my)
    side = Makie.Axis(position; reverse=>current, margin=>getproperty(main,margin)[], kwargs..., limits=side_limits)
    peers = [main; getproperty(main,links)]
    d === :x ? Makie.linkxaxes!(main,side) : Makie.linkyaxes!(main,side)
    main.targetlimits[] = before
    for handle in ctx.margins
        handle.f.dim === d && push!(handle.f.peers,side)
    end
    link = MarginalLink(side, d, peers, ctx.margins, Makie.Observables.ObserverFunction[])
    push!(ctx.margins, Makie.on(link,side.blockscene,main.scene.viewport;update=true))
    for node in (side.layoutobservables.computedbbox,side.finallimits,side.aspect)
        push!(link.local_handles,Makie.on(_ -> link(main.scene.viewport[]),node))
    end
    push!(link.local_handles,Makie.on(v -> setproperty!(side,reverse,v),getproperty(main,reverse)))
    return side
end
