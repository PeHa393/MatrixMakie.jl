using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie
include("phase6_common.jl")
include("phase6_weighted.jl")

const signcolor = Source(:value, sign) => Levels(-1=>:firebrick3, 0=>:gray50, 1=>:steelblue4)
const extent = :value => Scale(domain=(-1,1), range=(-0.4,0.4))
const sector = Layer(Sector(); encode=(
    fraction=Source(:value, abs)=>Scale(domain=(0,1)), color=signcolor))
const dial = Layer(Dial(); encode=(angle=:value=>Scale(domain=(-1,1), range=(π,0)),))
signed_layer(g, direction=:y) = Layer(g; encode=(; height=extent, color=signcolor, direction))

function directions(; control=false)
    data = repeat([-1.0 -0.85 -0.5 -0.25 0.0 0.25 0.5 0.85 1.0], 6, 1)
    cols = ["−1", "−0.85", "−0.5", "−0.25", "0", "+0.25", "+0.5", "+0.85", "+1"]
    font = Sys.iswindows() ? "Microsoft YaHei" : Sys.isapple() ? "PingFang SC" : "Noto Sans CJK SC"
    label(g, dir) = rich(rich(g; font=:bold), rich("  "*dir; font, fontsize=14, color=:gray40))
    rows = [rich("Sector()"; font=:bold), label("Bar()", "水平"), label("Bar()", "垂直"),
            label("Lollipop()", "水平"), label("Lollipop()", "垂直"), rich("Dial()"; font=:bold)]
    axis = (; tickstyle..., xaxisposition=:top, xticklabelrotation=0, xticklabelcolor=:gray30,
            yticks=(0.5:1:5.5, reverse(rows)), yticklabelcolor=:gray18, yticklabelsize=17,
            yticklabelspace=111.0, yticklabelpad=17, xticklabelspace=20.0, xticklabelpad=11)
    fig,ax,p = matrixplot(MatrixData(data;colnames=cols), sector; mask=Where(c -> c.i == 1),
        axis, figure=(size=(909,514),figure_padding=(20,20,20,16)),
        gridvisible=true, gridwidth=0.85, gridcolor=:gray87)
    hidespines!(ax)
    layers = (signed_layer(Bar(),:x), signed_layer(Bar()), signed_layer(Lollipop(),:x), signed_layer(Lollipop()), dial)
    for (k,layer) in zip(2:6,layers)
        style = control && k in (4,5) ? (glyph=(baselinelength=0.86,baselinestyle=:solid),) : (;)
        matrixplot!(p,layer;mask=Where(c -> c.i == k),style)
    end
    return fig,ax
end

function gallery(out)
    mkpath(out)
    function export_chart(fig, ax, name)
        for ext in ("png","svg","pdf")
            file=joinpath(out,"glyphs-$name.$ext")
            save(file,fig; px_per_unit=1.5,pt_per_unit=0.75)
            println(file," figure=",size(fig.scene)," viewport=",ax.scene.viewport[],
                    " bytes=",filesize(file))
        end
    end
    export_chart(directions()..., "directions")
    export_chart(directions(;control=true)..., "directions-solid")
    for (name,layer,w,h,title) in (
        ("b1",sector,638,660,"Correlation by angle"),
        ("b1-wide",sector,924,484,"Correlation by angle"),
        ("b2",signed_layer(Bar()),638,660,"Correlation by signed height"),
        ("b3",signed_layer(Lollipop()),638,660,"Correlation by endpoint"))
        axis=panel(title,"Blue is positive. Red is negative. Magnitude ranges from 0 to 1.",w,h;rotate=true)
        fig,ax,_=matrixplot(correlations(),layer;axis,cells6...,figure=page6(w+120,h+196))
        export_chart(fig,ax,name)
    end
    data,layout=weighted6()
    axis=panel("Signed values in weighted cells","Both axes use weights of 1 or 2.",600,360;rotate=true)
    for (name,g) in (("c2",Bar()),("c2-stick",Lollipop()))
        fig,ax,_=matrixplot(data,signed_layer(g);layout,axis,cells6...,figure=page6(720,556))
        export_chart(fig,ax,name)
    end
    axis=panel("Correlation dials","Needles turn clockwise from −1 at left to +1 at right.",660,660;rotate=true)
    fig,ax,p=matrixplot(correlations(),dial;axis,cells6...,figure=page6(925,860))
    key=matrixlegend(fig[1,2],p,GlyphLegend(:value;values=[-1,-0.5,0,0.5,1],title="Correlation");cellsize=40)
    export_chart(fig,ax,"b7-legend40")
    Makie.update!(key;cellsize=60)
    export_chart(fig,ax,"b7-legend60")
end

if abspath(PROGRAM_FILE) == @__FILE__
    gallery(isempty(ARGS) ? joinpath(@__DIR__,"../notebooks/plan/figure","glyphs-$(time_ns())") : first(ARGS))
end
