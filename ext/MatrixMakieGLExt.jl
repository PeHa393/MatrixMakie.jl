module MatrixMakieGLExt
import MatrixMakie as MM
import Makie, GLMakie

# GLMakie 0.13 shares a process-wide atlas. Never evict an entry owned by another plot.
const admitted = Dict{UInt32,Makie.BezierPath}()
const budget = Ref(64)

# Makie 0.24 omits the implicit lead-in to an arc from its marker bounding box.
function marker_path(path)
    commands = nothing
    for (i,cmd) in enumerate(path.commands)
        if cmd isa Makie.EllipticalArc
            pt = Makie.point_at_angle(cmd,cmd.a1)
            if !(Makie.endpoint(path.commands[i-1]) ≈ pt)
                isnothing(commands) && (commands = path.commands[1:i-1])
                push!(commands,Makie.LineTo(pt))
            end
        end
        isnothing(commands) || push!(commands,cmd)
    end
    return isnothing(commands) ? path : Makie.BezierPath(commands)
end

function strategy(b, previous, markers=Makie.BezierPath[])
    b.mode === :flatten && return :flatten
    if b.kind === :strokepath
        b.mode === :path && throw(ArgumentError("GL cannot stroke a native path, use :auto or CairoMakie"))
        return :lines
    end
    b.mode === :auto && previous in (:budget, :variable, :collision) && return previous
    atlas = Makie.get_texture_atlas()
    seen = Dict{UInt32,Makie.BezierPath}()
    for (source, _) in b.paths
        path = marker_path(source)
        push!(markers,path)
        key = Makie.fast_stable_hash(path)
        prior = get(admitted, key, get(seen, key, nothing))
        if isnothing(prior) ? haskey(atlas.mapping, key) : prior.commands != path.commands
            b.mode === :auto && return :collision
            throw(ArgumentError("cannot verify GL atlas entry, use :auto or CairoMakie"))
        end
        seen[key] = path
        b.mode === :auto && length(seen) > 8 && return :variable
    end
    if length(admitted) + count(k -> !haskey(admitted,k), keys(seen)) > budget[]
        b.mode === :auto && return :budget
        throw(ArgumentError("GL path budget reached, use :auto or CairoMakie"))
    end
    for (key,path) in seen
        get!(() -> deepcopy(path), admitted, key)
    end
    return :marker
end

function geometry(data, colors, choice, markers, unit)
    b = data.batch
    pen = MM.legend_pen(1,1)
    pen.scale = b.projection
    for (i,(path,s)) in enumerate(b.paths)
        pen.stage = 0
        pen.center = data.centers[i]
        pen.index = b.indices[i]
        color = colors[i]
        if choice === :marker
            Makie.scatter!(pen,0,0; marker=markers[i], markersize=s, color)
        else
            pts = MM.flatten_path(path,s*unit) ./ unit
            if b.kind === :fillpath
                Makie.poly!(pen,pts; color)
            else
                Makie.lines!(pen,pts; linewidth=b.widths[i], color)
            end
        end
    end
    kind = choice === :marker ? :scatter : b.kind === :fillpath ? :mesh : :path
    return isempty(pen.batches) ? MM.GlyphBatch(;kind) : only(pen.batches)
end

function MM.refresh_paths!(screen::GLMakie.Screen, p::MM.CellPaths)
    data = p.contours[]
    b = data.batch
    markers = Makie.BezierPath[]
    choice = strategy(b, p.path_choice[], markers)
    g = geometry(data, p.color[], choice, markers, Float64(screen.px_per_unit[]))
    Makie.update!(p.attributes; path_choice=choice)
    # Keep the vector identity stable when GL attaches after the graph was published.
    empty!(p.native_ids[])
    append!(p.native_ids[], choice === :marker ? g.indices : g.vertices)
    args = MM.batch_arguments(g, Makie.RGBAf.(g.colors), Makie.Circle, Makie.RGBAf.(g.strokes))
    scene = Makie.parent_scene(p)
    if !isempty(p.plots)
        child = only(p.plots)
        if MM.compatible(child, g, args)
            Makie.update!(child; arg1=MM.batch_data(g), args...)
            return child
        end
        delete!(scene, pop!(p.plots))
    end
    child = MM.batch_plot(g.kind)(p, MM.batch_data(g); Makie.generic_plot_attributes(p)..., args...)
    insert!(screen, scene, child)
    MM.sync_draw_order!(scene)
    return child
end

function Base.insert!(screen::GLMakie.Screen, scene::Makie.Scene, p::MM.CellPaths)
    child = MM.refresh_paths!(screen,p)
    haskey(screen.cache, objectid(child)) || insert!(screen,scene,child)
    Makie.on(p, screen.px_per_unit) do _
        MM.refresh_paths!(screen,p)
    end
    return
end
end
