# Standalone visual study using the existing M1 callback, without new package keywords.
using Pkg
Pkg.activate(joinpath(@__DIR__, "..", "..", "..", ".."))
using CairoMakie, MatrixMakie

const out = joinpath(@__DIR__, "..", "..", "figure")
const ink = "#182D41"
const teal = "#147E79"

function compact(; cellsize=48, gap=5)
    values = 25:25:100
    data = MatrixData(value=[-1.0 -0.35 0.35 1.0], pct=collect(values)')
    palette = ["#477CB2", "#98CBE1", "#E6F2F4", "#FFE69B", "#F88B52", "#CC352F"]
    _, _, p = matrixplot(data; glyph=Bubble(), colormap=palette, style=(glyph=(color=:black,),),
        encode=(color=:value => Scale(), size=:pct => Scale(domain=(0,100), range=(0,0.9))))
    f = Figure(size=(630, 105), figure_padding=12)
    Label(f[1,1], "Scaled expression"; fontsize=27)
    Label(f[1,2], "Proportion cell expr. (%)"; fontsize=27)
    rowgap!(f.layout, 4)
    colgap!(f.layout, 32)
    bar = GridLayout(f[2,1])
    cb = matrixlegend(bar[1,2], p; channel=:color, vertical=false)
    cb.ticksvisible = cb.ticklabelsvisible = cb.labelvisible = false
    cb.spinewidth = 0
    cb.size = 26
    Label(bar[1,1], "Min"; fontsize=27)
    Label(bar[1,3], "Max"; fontsize=27)
    colgap!(bar, 6)

    key = matrixlegend(f[2,2], p; channel=:size, values, cellsize, size=(304,52)) do ax, items, place!
        diameters = [item.params.size * cellsize for item in items]
        span = sum(diameters) + gap * (length(items)-1)
        x = -span/2 - 7
        text!(ax, x-7, 0; text=first(items).label, fontsize=27, align=(:right,:center))
        for (item,d) in zip(items,diameters)
            place!(item, x+d/2, 0)
            x += d + gap
        end
        text!(ax, x-gap+7, 0; text=last(items).label, fontsize=27, align=(:left,:center))
    end
    circles() = key.axis.scene.plots[2:end-1]
    drawn_diameters() = [only(s.markersize[])[1] for s in circles()]
    @assert drawn_diameters() ≈ cellsize * 0.9 .* values ./ 100
    centers = [only(s[1][])[1] for s in circles()]
    d = drawn_diameters()
    @assert diff(centers) ≈ (d[1:end-1] .+ d[2:end]) ./ 2 .+ gap
    @assert all(e -> e.params.color === :black, key.entries)
    @assert all(c -> c isa Real, p.encoded[].colors) && length(p.index_map[]) == 4
    save(joinpath(out, "m1-preset-range.png"), f; px_per_unit=2)
    Makie.update!(p; encode=(color=:value => Scale(), size=:pct => Scale(sqrt; domain=(0,100), range=(0,0.9))))
    @assert drawn_diameters() ≈ cellsize * 0.9 .* sqrt.(values ./ 100)
    @assert length(key.axis.scene.plots) == 6
    deletematrix!(p)
    @assert isnothing(cb.parent) && isnothing(key.axis.parent)
end

# Fixed spacing for the short labels in this sheet only.
function arrangements()
    f = Figure(size=(1000, 452), figure_padding=16)
    axes = Axis[]
    positions = (:top, :bottom, :left, :right)
    examples = (
        (Bubble(), [(size=s,) for s in (0.3,0.55,0.8)], ["25","50","75"]),
        (Sector(), [(fraction=x,) for x in (0.25,0.5,0.75)], ["25%","50%","75%"]),
        (Bar(), [(height=h,) for h in (-0.4,0.0,0.4)], ["−1","0","+1"]),
        (Marker(:circle), [(marker=s,) for s in (:circle,:rect,:utriangle)], ["A","B","C"]),
        (Tile(), [(color=c,) for c in ("#9CD5CB","#3AA49A","#115965")], ["Low","Mid","High"]),
        (NumberGlyph(), [(text=t,fontsize=20) for t in ("A","B","C")], ["< 2","2 – 5","≥ 5"]),
        (Lollipop(), [(height=h,) for h in (-0.36,0.0,0.36)], ["−1","0","+1"]),
        (Dial(), [(angle=a,) for a in (π,π/2,0)], ["0","50","100"]))
    Label(f[1,1], "labelposition"; fontsize=17, color=ink)
    for (i,side) in enumerate(positions)
        Label(f[1,i+1], repr(side); fontsize=17, font=:bold, color=ink)
    end
    for (j,vertical) in enumerate((false,true))
        Label(f[j+1,1], "vertical = $vertical"; fontsize=17, color=ink)
        for (i,side) in enumerate(positions)
            glyph, samples, labels = examples[4*(j-1)+i]
            _, _, p = matrixplot(ones(1,1); glyph, style=(glyph=(color=teal,),))
            dx,dy = ((0,18), (0,-18), (-18,0), (18,0))[i]
            align = ((:center,:bottom), (:center,:top), (:right,:center), (:left,:center))[i]
            Box(f[j+1,i+1]; color="#F3F7F9", strokewidth=0, cornerradius=6)
            h = vertical ? 238 : 124
            key = matrixlegend(f[j+1,i+1], p; samples, labels, cellsize=32, size=(192,h)) do ax, items, place!
                text!(ax, 0, h/2-18; text=string(nameof(typeof(glyph))), align=(:center,:center),
                      fontsize=15, font=:bold, color=ink)
                for (k,item) in enumerate(items)
                    x = vertical ? 0 : (k-2) * (dx == 0 ? 54 : 61)
                    y = vertical ? (2-k) * (dy == 0 ? 50 : 64) : 0
                    x -= 0.55dx
                    y -= 0.55dy + 13
                    place!(item, x, y)
                    text!(ax, x+dx, y+dy; text=item.label, align, fontsize=15, color=ink)
                end
            end
            key.axis.backgroundcolor = :transparent
            key.axis.tellheight = true
            push!(axes, key.axis)
            @assert [e.label for e in key.entries] == labels
        end
    end
    colgap!(f.layout, 12)
    rowgap!(f.layout, 14)
    save(joinpath(out, "m1-preset-sides.png"), f; px_per_unit=1.5)
    for i in 1:4
        @assert minimum(axes[i].scene.viewport[])[2] > maximum(axes[i+4].scene.viewport[])[2]
    end
end

@show VERSION pkgversion(Makie) pkgversion(CairoMakie) pathof(MatrixMakie)
compact()
arrangements()
