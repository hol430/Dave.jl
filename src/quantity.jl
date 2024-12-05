export Quantity

struct Quantity
    id::String
    name::String
    long_name::String
    units::String
    layer::Union{String, Nothing}
end

function Quantity(id::String, name::String, long_name::String, units::String)
    Quantity(id, name, long_name, units, nothing)
end
