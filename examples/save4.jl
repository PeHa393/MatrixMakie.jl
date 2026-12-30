function save4(fig, name; prefix="phase4")
    png = if fig isa AbstractMatrix
        io = IOBuffer()
        Makie.PNGFiles.save(io, fig)
        take!(io)
    else
        repr(MIME"image/png"(), fig)
    end
    dir = mkpath(joinpath(@__DIR__, "..", "notebooks", "plan", "figure"))
    path = joinpath(dir, "$prefix-$name.png")
    if isfile(path) && read(path) != png
        previous = filter(n -> startswith(n,"$prefix-$name-") && endswith(n,".png") &&
                          read(joinpath(dir,n)) == png, readdir(dir))
        path = joinpath(dir, isempty(previous) ? "$prefix-$name-$(time_ns()).png" : first(previous))
    end
    isfile(path) || write(path, png)
    println(normpath(path))
end
