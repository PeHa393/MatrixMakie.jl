using Pkg
Pkg.activate(joinpath(@__DIR__, ".."))
using CairoMakie, MatrixMakie, Printf
import Makie
include("phase4_common.jl")

labels, R = correlation_example()
D = MatrixData(R; rownames=labels, colnames=labels)
q = [10, 9, 5, 1, 8, 7, 6, 3, 2, 4, 11]
L = MatrixLayout(D; rowperm=q, colperm=q)
area = (size=Source(:value, abs) => Scale(sqrt; domain=(0, 1), range=(0, 0.8)),
        color=corr.color)
numbers = (text=c -> @sprintf("%.2f", c.value), color=corr.color)
names_on_diagonal = Layer(NumberGlyph(); mask=Diag, encode=(text=c -> c.rowname, color=:red, fontsize=16))
upper_bubbles = Layer(Bubble(); encode=area, mask=Upper, colormap=:RdBu)

function panel(title, subtitle; order=nothing, grid=true)
    fig = Figure(size=(810, 810), figure_padding=26)
    ax = Axis(fig[1, 1]; title, subtitle, limits=(0, 11, 0, 11), width=616, height=616,
              titlealign=:left, titlesize=22, titlegap=16, subtitlecolor="#475C70",
              subtitlesize=15, xticks=0:11, yticks=0:11)
    if isnothing(order)
        hidedecorations!(ax; grid=!grid)
    else
        ax.xaxisposition = :top
        ax.xticks = (0.5:1:10.5, labels[order])
        ax.yticks = (0.5:1:10.5, reverse(labels[order]))
        ax.xticklabelrotation = π/2
        ax.xticklabelcolor = ax.yticklabelcolor = :red
        ax.xticksvisible = ax.yticksvisible = false
        ax.xgridvisible = ax.ygridvisible = false
        if grid
            ax.xminorticks = ax.yminorticks = IntervalsBetween(2)
            ax.xminorgridvisible = ax.yminorgridvisible = true
        end
    end
    hidespines!(ax)
    return fig, ax
end

function mixed!(fig, ax; fontsize=16)
    bubbles = matrixplot!(ax, D, upper_bubbles; layout=L)
    digits = matrixplot!(bubbles; glyph=NumberGlyph(), mask=Lower, encode=numbers,
                         colormap=:RdBu, style=(glyph=(; fontsize),))
    names = matrixplot!(digits, names_on_diagonal)
    matrixlegend(fig[1, 2], digits; source=:value)
    return bubbles, digits, names
end

function diagonal!(pen; color)
    Makie.linesegments!(pen, [(-0.4cs, -0.4cs), (0.4cs, 0.4cs)]; color, linewidth=1.5)
end

function draw_regions()
    for (id, title, glyph, encode) in (("a1", "Correlation coefficients", NumberGlyph(), numbers),
                                       ("a3", "Bubble area and correlation strength", Bubble(), area))
        fig, ax = panel(title, "Color shows the signed correlation between each pair of variables."; order=1:11)
        p = matrixplot!(ax, D; glyph, encode, colormap=:RdBu)
        matrixlegend(fig[1, 2], p; source=:value)
        save4(fig, id)
    end

    order = [2, 3, 6, 4, 11, 7, 10, 9, 5, 8, 1]
    fig, ax = panel("Lower triangle", "Square area shows the absolute correlation."; order, grid=false)
    squares = matrixplot!(ax, D; layout=MatrixLayout(D; rowperm=order, colperm=order),
                          glyph=Marker(Makie.Rect), mask=Lower, encode=area, colormap=:RdBu)
    matrixlegend(fig[2, 1], squares; source=:value, vertical=false)
    resize_to_layout!(fig)
    save4(fig, "a4")

    fig, ax = panel("Upper triangle", "Narrow ellipses show strong correlations. The diagonal represents 1.00.";
                    order=q, grid=false)
    ellipses = matrixplot!(ax, D; layout=L, glyph=ellipse!, mask=Upper, encode=corr, colormap=:RdBu)
    matrixplot!(ellipses; glyph=diagonal!, mask=Diag, encode=(color=corr.color,), colormap=:RdBu)
    matrixlegend(fig[1, 2], ellipses; source=:value)
    save4(fig, "a5")

    fig, ax = panel("Correlation by pair", "Brown indicates negative values and teal indicates positive values.")
    squares = matrixplot!(ax, D; layout=L, glyph=Marker(Makie.Rect), mask=!Diag, encode=area,
                          colormap=["#AB763C", "#EAC793", "#FFFFFF", "#89CFC4", "#25877F"])
    matrixplot!(squares; glyph=NumberGlyph(), mask=!Diag, encode=(text=numbers.text, color=:black))
    matrixplot!(squares, names_on_diagonal)
    save4(fig, "a6")

    fig, ax = panel("Two views of each pair", "Read the bubble above the diagonal and the exact value below.")
    mixed!(fig, ax)
    save4(fig, "a7")
end

if abspath(PROGRAM_FILE) == @__FILE__
    draw_regions()
end
