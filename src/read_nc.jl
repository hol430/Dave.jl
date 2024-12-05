using DataFrames
using NCDatasets

export read_nc

function index_of_float(arr, target, tolerance)
    # Define a custom comparison function that checks if the difference is within tolerance
    return findfirst(x -> abs(x - target) <= tolerance, arr)
end

function read_nc_1d(var::NCDatasets.CFVariable)
    if dimnames(var)[1] != "time"
        error(string("Variable ", var, " is a 1D variable. Expected dimension to be time, but is: '",dimnames(var)[1], "'"))
    end
    data = var[:]
    date = coord(var, "time")[:]
    return DataFrame(Symbol("date") => date, Symbol(name(var)) => data)
end

function read_nc_3d(var::NCDatasets.CFVariable, lon::Union{Float64, Nothing} = nothing, lat::Union{Float64, Nothing} = nothing, EPS::Float64 = 1e-2)

    # Get the names of the coordinate variables.
    lon_name = name(coord(var, "longitude"))
    lat_name = name(coord(var, "latitude"))

    # Get the index of each dimension, taking the ordering into account.
    lon_index = findfirst(x -> x == lon_name, dimnames(var))
    lat_index = findfirst(x -> x == lat_name, dimnames(var))
    time_index = 6 - lat_index - lon_index

    # These are the indices along each dimension which we will read.
    # The default is to read the entire axis along each dimension.
    read_indices = [
        1:size(var)[1],
        1:size(var)[2],
        1:size(var)[3]
    ]

    # Get name of the longitude variable and read longitude values.
    lons = coord(var, lon_name)[:]
    if lon !== nothing
        # Get index of the user-defined longitude.
        ilon = index_of_float(lons, lon, EPS)
        if ilon === nothing
            # The user-defined longitude does not exist in this file.
            error("Longitude ", lon, " does not exist in input file; valid longitudes are: ", sort(lons))
        end

        # Set the appropriate index.
        read_indices[lon_index] = ilon:ilon
    end

    # Get name of the latitdue variable and read latitude values.
    lats = coord(var, "latitude")[:]
    if lat !== nothing
        # Get index of the user-defined latitude.
        ilat = index_of_float(lats, lat, EPS)
        if ilat === nothing
            # The user-defined latitude does not exist in this file.
            error("Latitude ", lat, " does not exist in input file; validl latitudes are: ", sort(lats))
        end

        # Set the appropriate index.
        read_indices[lat_index] = ilat:ilat
    end

    # Read data from input file.
    data = var[read_indices[1], read_indices[2], read_indices[3]]
    date = coord(var, name(coord(var, "time")))[:]

    # Get indices of each value as a 1D list of CartesianIndex instances.
    indices = vec([CartesianIndex(i, j, k) for i in read_indices[1], j in read_indices[2], k in read_indices[3]])

    # Get the value of each dimension corresponding to each datum.
    lat_values = [lats[i[lat_index]] for i in indices]
    lon_values = [lons[i[lon_index]] for i in indices]
    time_values = [date[i[time_index]] for i in indices]

    # Flatten the data into a 1D array and store it in a data frame.
    # This will have 1 column for each dimension, plus the data column.
    df = DataFrame(Symbol("date") => time_values, Symbol("Lon") => lon_values, Symbol("Lat") => lat_values, Symbol(name(var)) => vec(data))

    # Remove missing values.
    filter!(row -> !ismissing(row[Symbol(name(var))]), df)

    dates = Date.(df.date)
    if (length(unique(dates)) == length(unique(df.date)))
        # Data is daily, so discard the time component.
        df.date = dates
    end

    # Change column type from Float64? to Float64 (there's no missing data now).
    df[!, Symbol(name(var))] = convert.(Float64, df[!, Symbol(name(var))])
    return df
end

function has_variable(filename::String, var_name::String)::Bool
    NCDataset(filename) do nc
        return var_name in keys(nc)
    end
end

function read_nc(filename::String, var_name::String, lon::Union{Float64, Nothing} = nothing, lat::Union{Float64, Nothing} = nothing)
    NCDataset(filename) do nc
        var = nc[var_name]

        if ndims(var) == 1
            return read_nc_1d(var)
        elseif ndims(var) == 3
            return read_nc_3d(var, lon, lat)
        end

        error(string("Variable ", var_name, " has ", ndims(var), " dimensions. Only 1- or 3-dimensional variables are currently supported"))
    end
end
