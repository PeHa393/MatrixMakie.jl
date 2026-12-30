include("correlation.jl")
include("save4.jl")

function ellipse!(pen; angle=0, ratio=1, major=0.86, color=:steelblue)
    d = MatrixMakie.resolve(major, pen, cs)
    Makie.scatter!(pen, 0, 0; marker=Makie.Circle, markersize=(d, d/ratio),
                   rotation=angle, color)
end

corr = (
    angle = Source(:value, sign) => Levels(-1 => -π/4, 0 => 0, 1 => π/4),
    ratio = Source(:value, abs) => Scale(domain=(0,1), range=(1,5)),
    color = :value => Scale(domain=(-1,1))
)
