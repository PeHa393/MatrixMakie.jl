using Random

struct Transfer
    gib::Int
    mib_per_s::Int
end

struct Link
    ij::Union{Nothing,Transfer}  # Storage I to compute J
    ji::Union{Nothing,Transfer}  # Compute J to storage I
end

volume(t) = isnothing(t) ? 0 : t.gib
total_gib(link) = volume(link.ij) + volume(link.ji)

function transfer_example()
    rng = Xoshiro(64)
    links = map(CartesianIndices((9, 12))) do index
        j, i = Tuple(index)
        localpair = cld(j, 3) == cld(i, 4)
        function flow(reading)
            busy = reading ? j in (1, 2, 4, 7) : j in (3, 6, 8, 9)
            chance = localpair ? (busy ? 1 : 0.78) : (i in (4, 9) || j == 5 ? 0.63 : 0.20)
            rand(rng) < chance || return nothing
            amount = localpair ? (busy ? rand(rng, 76:120) : rand(rng, 20:72)) : rand(rng, 17:53)
            speed = localpair ? rand(rng, 260:550) : rand(rng, 50:275)
            return Transfer(amount, speed)
        end
        Link(flow(true), flow(false))
    end

    # Keep the small example and the two cross-group pairs fixed across Julia versions.
    links[1:2, 1:2] = [
        Link(Transfer(28, 150), Transfer(28, 450))   Link(Transfer(120, 450), Transfer(65, 150))
        Link(nothing, Transfer(36, 150))             Link(nothing, nothing)
    ]
    links[7, 3] = Link(Transfer(112, 92), Transfer(18, 435))
    links[4, 9] = Link(nothing, Transfer(97, 147))

    rows = ["J" * lpad(j, 2, '0') for j in axes(links, 1)]
    cols = ["I" * lpad(i, 2, '0') for i in axes(links, 2)]
    return links, rows, cols
end
