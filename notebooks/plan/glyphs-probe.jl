using Pkg
Pkg.activate(joinpath(@__DIR__, "../.."))
using MatrixMakie, GLMakie
import CairoMakie
GLMakie.activate!()
const MM = MatrixMakie
dir = mkpath(joinpath(@__DIR__, "figure", "glyphs-probe-$(time_ns())"))
@show dir
f,a,p = matrixplot([0.25 0.75]; glyph=Bubble(), encode=(color=:value=>Scale(domain=(0,1)),),
                    matrixticks=false, figure=(size=(240,120),figure_padding=0))
hidedecorations!(a)
hidespines!(a)
input = MM.CellColor[0.25,Makie.to_color(:gray45)]
for cmap in (:viridis,:plasma)
    Makie.update!(p;colormap=cmap)
    palette = (p.marker_colorrange[], p.fill_map[], p.fill_low[], p.fill_high[])
    original = MM.plot_colors(Bubble(),input,p.rules[],palette...)
    legend = MM.plot_colors(nothing,input,nothing,palette...)
    @show original legend
    @assert isequal(original,[0.25,NaN]) && last(legend)==last(input)
    linesegments!(a,[Point2f(0.1,0.5),Point2f(0.9,0.5),Point2f(1.1,0.5),Point2f(1.9,0.5)];
                  linewidth=4,color=legend)
    save(joinpath(dir,"color-$cmap.svg"),f;backend=CairoMakie)
end
pen = MM.legend_pen(120,120)
try
    linesegments!(pen,[(-30,0),(30,0)];color=:gray45,linestyle=:dash)
    println("Pen supports linestyle")
catch e
    e isa MethodError || rethrow()
    println("Pen lacks linestyle ",typeof(e))
end
f = Figure(size=(240,120),figure_padding=0)
a = Axis(f[1,1];limits=(0,240,0,120))
hidedecorations!(a)
hidespines!(a)
base = linesegments!(a,[Point2f(10,60),Point2f(110,60)];linewidth=2,color=:gray45,linestyle=:dash)
stick = linesegments!(a,[Point2f(60,60),Point2f(60,108)];linewidth=3,color=:steelblue)
linesegments!(a,[Point2f(130,60),Point2f(230,60)];linewidth=2,color=:gray45)
screen = GLMakie.Screen(visible=false,scalefactor=1)
try
    display(screen,f)
    @show stick.linestyle[] base.linestyle[]
    for style in (:dash,nothing)
        if isnothing(style) && "--rebuild" in ARGS
            delete!(a,base)
            linesegments!(a,[Point2f(10,60),Point2f(110,60)];linewidth=2,color=:gray45,linestyle=nothing)
        else
            Makie.update!(base;linestyle=style)
        end
        frame = Makie.colorbuffer(screen)
        save(joinpath(dir,"lines-$style.png"),frame)
        file = joinpath(dir,"lines-$style.svg")
        save(file,f;backend=CairoMakie)
        println(style," GL ink ",count(c->c.r<0.85,frame[60,11:110])," / ",
                count(c->c.r<0.85,frame[60,131:230])," SVG dash=",occursin("dasharray",read(file,String)))
    end
finally
    GLMakie.destroy!(screen)
end
