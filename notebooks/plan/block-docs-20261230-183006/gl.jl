using Pkg
Pkg.activate(joinpath(@__DIR__, "../../.."))
using MatrixMakie, CairoMakie
import GLMakie
@show VERSION pkgversion(GLMakie) pathof(MatrixMakie)
function exercise(page,tutorial)
    GLMakie.activate!()
    screen = display(GLMakie.Screen(visible=false), page.fig)
    try
        Makie.colorbuffer(screen)
        move(pt) = (events(page.fig).mouseposition[] = Tuple(Float64.(pt)))
        if startswith(tutorial, "guide")
            p = page.dots
            x, y = cellcenter(p, 3, 3; space=:figure)
            width = cellrect(p, 3, 3; space=:figure).widths[1]
            for (what, pt, wanted) in (("star", (x,y), page.flags),
                    ("bubble", (x+0.30width,y), p),
                    ("empty", cellcenter(p, 3, 6; space=:figure), nothing),
                    ("gap", (x+2.625width,y), nothing))
                move(pt)
                hit = pickcell(p)
                cell = mousecell(p)
                gap = gapat(p, Makie.mouseposition(page.ax))
                @show what pt isnothing(cell) isnothing(hit) isnothing(gap)
                @assert (isnothing(hit) ? nothing : hit.layer) === wanted
                @assert what == "gap" ? isnothing(cell) && gap.col.index==1 : isnothing(gap)
                @assert what != "empty" || cell.value == 0
            end
        else
            p = page.heat
            w,h = cellrect(p, 3, 8; space=:figure).widths
            x,y = cellcenter(p, 3, 8; space=:figure)
            function click()
                events(page.fig).mousebutton[] = Makie.MouseButtonEvent(Mouse.left, Mouse.press)
                events(page.fig).mousebutton[] = Makie.MouseButtonEvent(Mouse.left, Mouse.release)
            end
            for (what, pt, label) in (("arrow", (x,y), "Wind arrow"), ("ring", (x,y+0.34min(w,h)), "Gust ring"),
                    ("drop", (x+0.36w,y-0.32h), "Rain drop"), ("heat", (x-0.38w,y+0.4h), "Mean speed"))
                Makie.colorbuffer(screen)
                move(pt)
                click()
                @show what pt page.picked[] page.readout.text[]
                @assert startswith(page.picked[], label) && page.selected[] == (3,8)
                @assert occursin("Rain 3.1 mm", page.readout.text[])
            end
            gap = only(rowgaps(p))
            pt = Makie.project(page.ax.scene, Point2d(7.5,gap.center)) + minimum(page.ax.scene.viewport[])
            move(pt)
            click()
            @show pt page.readout.text[]
            @assert page.readout.text[] == "coast → inland" && page.selected[] == (3,8)
            for box in (page.detail.scene.viewport[], page.cutoff.layoutobservables.computedbbox[])
                move(minimum(box) + box.widths / 2)
                click()
                @assert page.readout.text[] == page.report(nothing) && page.selected[] == (3,8)
            end
            for (t,n) in ((19,1),(16,6))
                set_close_to!(page.cutoff,t)
                Makie.colorbuffer(screen)
                move((x,y+0.34min(w,h)))
                click()
                @show t length(page.rings.encoded[].cells) page.picked[]
                @assert length(page.rings.encoded[].cells) == n
                @assert startswith(page.picked[], t == 19 ? "Mean speed" : "Gust ring")
            end
        end
    finally
        if isdefined(page,:hover_listener)
            foreach(off,(page.slider_listener,page.hover_listener,page.click_listener))
        end
        GLMakie.destroy!(screen)
        CairoMakie.activate!()
    end
end
for tutorial in ("guide/axes/picking", "cases/interaction/picking")
    CairoMakie.activate!()
    page = Module()
    Core.eval(page, :(include(path) = Base.include(@__MODULE__, path)))
    cd(mkpath(joinpath(@__DIR__, "../figure", basename(@__DIR__), "trial/gl05", tutorial))) do
        Base.include(page, pkgdir(MatrixMakie, "docs", "tutorials", tutorial * ".jl"))
    end
    Base.invokelatest(exercise, page, tutorial)
end
println("PASS")
