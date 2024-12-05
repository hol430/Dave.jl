# import Plots
import PlotlyJS
import Plots
import Statistics

export ozflux_plot

function check_names(data::DataFrames.DataFrame, cols::Matrix{String})
    for name in cols
        if !(name in names(data))
            error("Column '$name' not found in the DataFrame.")
        end
    end
end

function plot_plotly(data::DataFrames.DataFrame,
    xname::String, ynames::Array{String},
    xlab::String, ylab::String, title::String,
    subtitle::Union{String, Nothing} = nothing,
    dark_mode::Bool = false)
    # Ensure the required column names exist in the DataFrame
    check_names(data, [xname ynames...])

    # Extract the x-data.
    x = data[!, xname]

    # Create traces for each column in ynames.
    traces = [PlotlyJS.scatter(x = x, y = data[!, yname], mode = "lines", name = yname) for yname in ynames]
    traces = vec(traces)

    # Create the plot.
    if dark_mode
        text_colour = "white"
        background = "#1f1f1f"
        #background = rgba(0, 0, 0, 0) # transparent
        paper_bgcolour = background
        plot_bgcolour = background
    else
        text_colour = nothing
        background = nothing
        paper_bgcolour = nothing
        plot_bgcolour = nothing
    end

    if subtitle !== nothing
        title = "$title<br><sub>$subtitle</sub>"
    end
    font = PlotlyJS.attr(color = text_colour)

    plt = PlotlyJS.Plot(traces, PlotlyJS.Layout(
        title = PlotlyJS.attr(text = title, x = 0.5, font = font),
        xaxis_title = PlotlyJS.attr(text = xlab, font = font),
        yaxis_title = PlotlyJS.attr(text = ylab, font = font),
        font = font,
        legend_title = "Legend",
        plot_bgcolor = plot_bgcolour,
        paper_bgcolor = paper_bgcolour,
    ))

    return plt
end

function plot_base(data::DataFrames.DataFrame,
                   xname::String, ynames::Array{String},
                   xlab::String, ylab::String, title::String,
                   subtitle::Union{String, Nothing} = nothing,
                   dark_mode::Bool = true)
    # Ensure the required column names exist in the DataFrame
    check_names(data, [xname ynames...])

    # Extract the required data.
    x = data[!, xname]
    ys = [data[!, yname] for yname in ynames]

    # Create the plot
    plt = Plots.plot(title = title, xlabel = xlab, ylabel = ylab,
                     subtitle = subtitle)

    # Plot each series.
    for (yname, y) in zip(ynames, ys)
        Plots.plot!(plt, x, y, label = yname)
    end

    # Return the generated plot.
    return plt
end

function ozflux_plot(repo::String, site::String, vars::Array{String},
                     plotly::Bool = false, dark_mode::Bool = false,
                     require_obs::Bool = false)
    read_obs = length(vars) == 1
    if require_obs && !read_obs
        error("require_obs cannot be true when plotting multiple variables")
    end

    plt = nothing
    data::Union{DataFrame, Nothing} = nothing
    ynames::Vector{String} = []
    quant::Union{Quantity, Nothing} = nothing
    for var in vars
        quant = find_quantity(var)
        predicted_name = read_obs ? "predicted" : quant.name
        var_data = read_var(repo, site, quant, read_obs, require_obs,
                            predicted_name)
        if data === nothing
            data = var_data
        else
            data = fuzzy_merge(data, var_data)
        end
        ynames = [ynames..., predicted_name]
    end

    xname = "date"
    if read_obs
        ynames = ["observed", "predicted"]
    end
    ynames = [y for y in ynames if y in names(data)]
    xlab = "Date"

    ylab::String = ""
    title::String = ""
    if length(vars) == 1 && quant !== nothing
        ylab = "$(quant.name) ($(quant.units))"
        title = "$site $(quant.long_name)"
    else
        title = site
        ylab = "Data"
    end

    subtitle = nothing
    if length(ynames) == 2
        y1 = ynames[1]
        y2 = ynames[2]
        r2 = Statistics.cor(data[!, y1], data[!, y2]) ^ 2
        # Number of sig figs in displayed R2 values.
        r2_precision = 2
        subtitle = "r<sup>2</sup> = $(round(r2, digits = r2_precision))"
        if length(vars) == 2
            title = "$site $y1 vs $y2"
        end
    end

    if (plotly)
        plt = plot_plotly(data, xname, ynames, xlab, ylab, title, subtitle, dark_mode)
    else
        plt = plot_base(data, xname, ynames, xlab, ylab, title, subtitle, dark_mode)
    end
    return plt
end

function ozflux_plot(repo::String, site::String, var::String,
    plotly::Bool = false, dark_mode::Bool = false, require_obs::Bool = false)

    ozflux_plot(repo, site, [var], plotly, dark_mode, require_obs)
end
