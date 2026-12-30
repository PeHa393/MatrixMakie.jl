using Random

# Simulated two-hour intervals ending at the time on the column label.
function coastal_wind()
    stations = (name=["North Cape", "Lighthouse", "East Pier", "South Bay",
                      "Estuary", "West Port", "Old Town"],
                zone=[:coast, :coast, :coast, :coast, :inland, :inland, :inland])
    times = [lpad(h, 2, '0') * ":00" for h in 0:2:22]
    rng = Xoshiro(879)
    speed = zeros(7, 12)
    gust, angle, rain = similar(speed), similar(speed), zeros(7, 12)
    for j in axes(speed, 2), i in axes(speed, 1)
        # The wind strengthens and turns later at the inland stations.
        t = j - 5.9 - 0.51i
        v = 2.3 + 0.4 * randn(rng) + (11.7 - 1.1i) * exp(-0.12t^2) + 1.1 * exp(-0.3(j - 2)^2)
        speed[i, j] = round(v; digits=1)
        gust[i, j] = round(1.45 * speed[i, j] + 1.6 * rand(rng); digits=1)
        angle[i, j] = deg2rad(-38 + 148 / (1 + exp(1.1t)) + 7 * randn(rng) - 6i)
    end
    speed[3, 8], gust[3, 8] = 10.5, 18.2
    rain[1, 5:6] = [0.4, 1.8]
    rain[2, 6:7] = [0.2, 2.4]
    rain[3, 7:8] = [0.7, 3.1]
    rain[4, 7:8] = [0.8, 1.7]
    rain[5, 8:9] = [1.4, 0.5]
    rain[6, 9:10] = [0.4, 0.3]
    return (; speed, gust, angle, rain, stations, times)
end

function windmap(D)
    layout = MatrixLayout(D; rowgroups=:zone, rowgap=0.20)
    palette = ["#F5FAFB", "#D5F3F2", "#8ADDD9", "#36B0B4", "#147A91", "#124565"]
    fig, ax, heat = matrixplot(D; layout, encode=(color=:value => Scale(domain=(1, 13)),),
        colormap=palette, gridvisible=true, gridwidth=2, gridcolor=:white,
        figure=(size=(1010, 470), figure_padding=18),
        axis=(xaxisposition=:top, xticksvisible=false, yticksvisible=false,
              xticklabelsize=15, yticklabelsize=15, xticklabelpad=8, yticklabelpad=10,
              titlealign=:left, titlecolor="#193449", titlesize=21, titlegap=12))
    hidespines!(ax)
    bar = matrixlegend(fig[1, 2], heat; title="Mean (m/s)", values=1:2:13)
    bar.width = 16
    bar.spinewidth = 0
    bar.ticklabelsize = 14
    return fig, ax, heat
end

function wind_arrow!(pen; angle, color)
    s, c = sincos(angle)
    point(x, y) = ((x * c - y * s) * cs, (x * s + y * c) * cs)
    Makie.poly!(pen, [point(0.266, 0), point(-0.168, 0.157),
                      point(-0.076, 0), point(-0.168, -0.157)]; color)
end

function gust_ring!(pen)
    circle = [(0.34cos(t) * cs, 0.34sin(t) * cs) for t in range(0, 2π; length=49)]
    Makie.lines!(pen, circle; color="#FFB438", linewidth=0.05cs)
end

function rain_drop!(pen; offset=(0.36, -0.32), scale=1)
    # A white rim keeps the drop visible on the darkest tiles.
    x, y = offset[1] * pen.cw, offset[2] * pen.ch
    side = scale * pen.cs
    for (r, color) in ((0.098side, :white), (0.070side, "#245CE5"))
        arc = [(x + r*cos(t), y + r*sin(t)) for t in range(π/6 * 5, π/6 * 13; length=18)]
        Makie.poly!(pen, [(x, y + 2r); arc]; color)
    end
end

function compass!(ax, items, place!)
    r = 52
    lines!(ax, Circle(Point2f(0), Float32(r)); color="#6593A0", linewidth=2)
    linesegments!(ax, [(-8, 0), (8, 0), (0, -8), (0, 8)]; color="#6593A0", linewidth=2)
    for item in items
        θ = item.params.angle
        place!(item, r*cos(θ), r*sin(θ))
    end
end
