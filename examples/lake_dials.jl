using Printf

# Reuse the finished steps when starting a later tutorial on its own.
dialpoint(r, θ) = (r * sin(θ) * cs, (r * cos(θ) - 0.19) * cs)

function season_arc!(pen; angle=0, radius=0.40, width=0.076, color="#D57113")
    arc(a, b) = [dialpoint(radius, t) for t in range(a, b; length=49)]
    Makie.lines!(pen, arc(-π/2, π/2); color="#DEE7EE", linewidth=width * cs)
    if !iszero(angle)
        Makie.lines!(pen, arc(0, angle); color, linewidth=width * cs)
    end
    Makie.scatter!(pen, dialpoint(radius, angle)...; color, markersize=width * cs)
end

function season_dial!(pen; outer=0, inner=0, needle=0, width=0.076,
                      drycolor="#D57113", wetcolor="#087FBB", ink="#132C43")
    season_arc!(pen; angle=outer, radius=0.40, width, color=drycolor)
    season_arc!(pen; angle=inner, radius=0.28, width, color=wetcolor)
    Makie.lines!(pen, [dialpoint(0.22, 0), dialpoint(0.46, 0)];
                 color="#93A6B5", linewidth=0.012cs)
    hand = [dialpoint(0, 0), dialpoint(0.45, needle)]
    Makie.lines!(pen, hand; color=:white, linewidth=0.062cs)
    Makie.lines!(pen, hand; color=ink, linewidth=0.032cs)
    Makie.scatter!(pen, dialpoint(0, 0)...; color=ink, markersize=0.10cs)
end

function lake_frame(D; size=(710, 680))
    fig, ax, base = matrixplot(D; glyph=Tile(),
        encode=(color=c -> c.row == c.col ? "#132C43" : c.row > c.col ? "#F3F7FA" : :white,),
        gridvisible=true, gridcolor="#D4DFE8", gridwidth=1,
        axis=(aspect=DataAspect(), xaxisposition=:top, xticksvisible=false,
              yticksvisible=false, xticklabelpad=9, yticklabelpad=10,
              titlealign=:left, titlecolor="#132C43", titlesize=19, titlegap=13),
        figure=(; size, figure_padding=18))
    hidespines!(ax)
    matrixplot!(base; glyph=NumberGlyph(), mask=Diag,
        encode=(text=c -> c.rowname, color=:white, fontsize=16))
    matrixplot!(base; glyph=NumberGlyph(), mask=Lower,
        encode=(text=c -> @sprintf("%+.2f", c.value), color="#465F78", fontsize=16))
    return fig, ax, base
end

function lake_key!(ax, items, place!)
    label(x, y, s; color="#132C43", font=:regular) =
        text!(ax, x, y; text=s, align=(:center, :center), fontsize=16, color, font)
    colors = ("#D57113", "#087FBB", "#132C43")
    for (x, name, color) in zip((-70, 0, 70), ("Dry", "Wet", "Pooled"), colors)
        label(x, 270, name; color, font=:bold)
    end
    for (i, item) in enumerate(items)
        y = 165 - 178 * (i - 1)
        place!(item, 0, y)
        label(0, y + 66, item.label; font=:bold)
        label(-88, y - 29, "−1")
        label(88, y - 29, "+1")
        p = item.params
        for (x, θ, color) in zip((-70, 0, 70), (p.outer, p.inner, p.needle), colors)
            label(x, y - 64, @sprintf("%+.2f", 2θ / π); color, font=:bold)
        end
    end
end
