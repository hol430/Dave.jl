export read_var, set_obs_data_path!, clear_obs_data_path!, get_obs_data_path

PREDICTED_NAME = "predicted"
const OBS_DATA_DIR_OVERRIDE = Ref{Union{Nothing, String}}(nothing)

function guess_layer(quant::Quantity)::Union{String,Nothing}
    # TODO: have list of known variables.
    var = lowercase(replace(quant.id, "dave_" => ""))
    if var == "lai"
        return "total"
    end
    return nothing
end

function get_pred_layer(quant::Quantity, predictions::DataFrame)::String
    names_to_try = ["total"; replace(quant.id, "dave_" => ""); quant.id; "mean"]
    for name in names_to_try
        if name in names(predictions)
            return name
        end
    end
    error("Unsure which layer to look at in variable ", quant.name)
end

function set_obs_data_path!(path::String)::Nothing
    if !isdir(path)
        error("Observed data directory does not exist: $path")
    end
    OBS_DATA_DIR_OVERRIDE[] = abspath(path)
    return nothing
end

function clear_obs_data_path!()::Nothing
    OBS_DATA_DIR_OVERRIDE[] = nothing
    return nothing
end

function get_obs_data_path()::String
    if OBS_DATA_DIR_OVERRIDE[] !== nothing
        return OBS_DATA_DIR_OVERRIDE[]
    end

    env_path = get(ENV, "DAVE_OBS_PATH", "")
    if !isempty(env_path)
        env_path_abs = abspath(env_path)
        if !isdir(env_path_abs)
            error("DAVE_OBS_PATH is set but is not a directory: $env_path_abs")
        end
        return env_path_abs
    end

    error("Observed data path is not configured. Call set_obs_data_path!(\"/path/to/data\") or set DAVE_OBS_PATH to a directory containing observed data files.")
end

function get_obs_file_path(filename::String = "ozflux-obs.nc")::String
    return joinpath(get_obs_data_path(), filename)
end

function get_obs_var_name(quant::Quantity)::String
    return replace(quant.id, "dave_" => "")
end

# Perform the merge, allowing for floating point errors in Lon/Lat columns
function fuzzy_merge(df1::DataFrame, df2::DataFrame, threshold::Float64 = 1e-2)::DataFrame
    # Create a new column for the match status, allowing for small differences
    # in longitude/latitude.
    d = floor(Int, -log10(threshold))
    df1.Lon_Lat = [(round(lon, digits = d), round(lat, digits = d)) for (lon, lat) in zip(df1.Lon, df1.Lat)]
    df2.Lon_Lat = [(round(lon, digits = d), round(lat, digits = d)) for (lon, lat) in zip(df2.Lon, df2.Lat)]
    select!(df2, Not(:Lon, :Lat))

    # Perform the merge on the new Lon_Lat and date columns.
    df = innerjoin(df1, df2, on = [:Lon_Lat, :date])

    # Drop the temporary Lon_Lat column after the merge
    return select(df, Not(:Lon_Lat))
end

function read_var(repo::String, site::String, quant::Quantity,
                  read_obs::Bool = true, require_obs::Bool = true,
                  predicted_name::String = "predicted",
                  observed_name::String = "observed")
    if require_obs && !read_obs
        error("If require_obs is true, read_obs must also be true")
    end

    layer = quant.layer === nothing ? guess_layer(quant) : quant.layer
    mappings = layer === nothing ? nothing : [layer => predicted_name]
    predictions = read_ozflux(repo, site, quant, mappings)
    if layer === nothing
        layer = get_pred_layer(quant, predictions)
        predictions = predictions[:, ["date", "Lon", "Lat", layer]]
        rename!(predictions, Symbol(layer) => predicted_name)
    end

    if !read_obs
        return predictions
    end

    # Get lat/lon for this site.
    if (length(unique(predictions.Lon)) > 1)
        error("Data for quantity ", quant.name, " at site ", site, " in repo ", repo, " appears to contain multiple (", length(unique(predictions.Lon)), ") longitudes")
    end
    if (length(unique(predictions.Lat)) > 1)
        error("Data for quantity ", quant.name, " at site ", site, " in repo ", repo, " appears to contain multiple (", length(unique(predictions.Lat)), ") latitudes")
    end
    lon = unique(predictions.Lon)[1]
    lat = unique(predictions.Lat)[1]

    # Get path to observed data file.
    obs_file = get_obs_file_path()
    obs_var_name = get_obs_var_name(quant)
    has_obs = has_variable(obs_file, obs_var_name)
    if !has_obs
        if require_obs
            error("No observations available for quantity ", quant.name)
        end
        return predictions
    end
    observations = read_nc(obs_file, obs_var_name, lon, lat)
    if nrow(observations) == 0 && require_obs
        error("No observations found for quantity $(quant.name) at site $site")
    end
    rename!(observations, Symbol(obs_var_name) => observed_name)

    # Merge observations and predictions.
    data = fuzzy_merge(observations, predictions)
    if nrow(data) == 0 && require_obs
        error("Merging observations with predictions for quantity $(quant.name) at site $site resulted in a data table with 0 rows.")
    end
    return data
end

function read_var(repo::String, site::String, vars::Array{String},
    require_obs::Bool = true)::Tuple{DataFrame, Vector{String}}

    read_obs = length(vars) == 1
    if require_obs && !read_obs
        error("require_obs cannot be true when plotting multiple variables")
    end

    ynames::Vector{String} = []

    # Read all data into a single data frame.
    data::Union{DataFrame, Nothing} = nothing
    for var in vars
        quant = find_quantity(var)
        predicted_name = read_obs ? PREDICTED_NAME : quant.name
        ynames = [ynames..., predicted_name]
        var_data = read_var(repo, site, quant, read_obs, require_obs,
                            predicted_name)
        if data === nothing
            data = var_data
        else
            data = fuzzy_merge(data, var_data)
        end
    end

    return (data, ynames)
end

function aggregate_years(data::DataFrame, aggregator::Function)
    # Create a day of year column.
    data[:, :day] = dayofyear.(data.date)

    cols_to_aggregate = names(data, Not([:date, :day]))

    # Group by day and apply the aggregator.
    result = combine(groupby(data, :day),
                     [col => aggregator => col for col in cols_to_aggregate]...)
    return result
end
