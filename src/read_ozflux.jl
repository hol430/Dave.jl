using DelimitedFiles
using DataFrames
using CSV
using Dates

export read_ozflux

# Read the data for a particular quantity/site/repo, renaming the columns as
# specified by the column name mappings.
function read_ozflux(repo::String, site::String, quant::Quantity, mappings::Union{Vector{Pair{String, String}}, Nothing} = nothing)::DataFrame
    filename = "$(quant.id).out"
    outdir = "out" # fixme
    path = joinpath(repo, "benchmarks", "ozflux", site, outdir, filename)
    data, header = readdlm(path, header = true)
    df = DataFrame(data, Symbol.(header[1, :]))
    df.date = Date.(df.Year, 1, 1) .+ Day.(df.Day)

    select!(df, Not([:Year, :Day]))

    # Drop the patch column if the data contains only a single patch.
    if "patch" in names(df) && length(unique(df.patch)) == 1
        select!(df, Not([:patch]))
    end

    # Drop the stand column if the data contains only a single stand.
    if "stand" in names(df) && length(unique(df.stand)) == 1
        select!(df, Not([:stand]))
    end

    if mappings !== nothing
        # Rename columns as required.
        [rename!(df, old => new) for (old, new) in mappings]

        # Drop columns which were not renamed.
        cols = ["date"; "Lon"; "Lat"; [new for (_, new) in mappings]]
        df = df[:, cols]
    else
        # Make date the first column.
        cols = ["date", setdiff(names(df), ["date"])]
    end

    # df = CSV.read(path, DataFrame)
    # df.date = Date.(df.year, )
    return df
end

# Read the data for a particular quantity/site/repo, selecting only the
# specified columns.
function read_ozflux(repo::String, site::String, quant::Quantity, cols::Vector{String})
    return read_ozflux(repo, site, quant, [(col, col) for col in cols])
end
