module MatrixMakieCairoExt

import MatrixMakie as MM
import Makie, CairoMakie
using CairoMakie: Cairo

# CairoMakie 0.15 otherwise descends into the GL children of an already displayed figure.
CairoMakie.is_cairomakie_atomic_plot(::MM.CellPaths) = true

function CairoMakie.draw_plot(scene::Makie.Scene, screen::CairoMakie.Screen, p::MM.CellPaths)
    p.visible[] || return
    data = p.contours[]
    b = data.batch
    ctx = screen.context
    height = Makie.widths(scene.viewport[])[2]
    colors = p.color[]
    unit = CairoMakie.is_vector_backend(screen.surface) ? 1.0 : Makie.px_per_unit(screen)
    Cairo.set_line_join(ctx, Cairo.CAIRO_LINE_JOIN_ROUND)
    for (i, (path, s)) in enumerate(b.paths)
        x,y = Makie.project(scene, data.centers[i])
        Cairo.save(ctx)
        try
            Cairo.translate(ctx, x, height-y)
            if b.mode === :flatten
                points = MM.flatten_path(path, s*unit)
                Cairo.scale(ctx, 1/unit, -1/unit)
                Cairo.move_to(ctx, first(points)...)
                for j in 2:length(points)
                    Cairo.line_to(ctx, points[j]...)
                end
                last(path.commands) isa Makie.ClosePath && Cairo.close_path(ctx)
            else
                Cairo.scale(ctx, s, -s)
                for cmd in path.commands
                    CairoMakie.path_command(ctx, cmd)
                end
            end
        finally
            Cairo.restore(ctx)
        end
        CairoMakie.set_source(ctx, colors[i])
        if b.kind === :fillpath
            Cairo.fill(ctx)
        else
            Cairo.set_line_width(ctx, b.widths[i])
            Cairo.stroke(ctx)
        end
    end
    return
end

end
