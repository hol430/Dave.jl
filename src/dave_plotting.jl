# import Plots
import PlotlyJS
import Plots
import Statistics

export ozflux_plot, ozflux_plot_subannual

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
                     dark_mode::Bool = false,
                     ylab2::Union{String, Nothing} = nothing)

    # Ensure the required column names exist in the DataFrame
    check_names(data, [xname ynames...])

    # Extract the x-data.
    x = data[!, xname]

    same_yaxis = ylab2 === nothing
    yaxis_name = "y"
    yaxis2_name = same_yaxis ? yaxis_name : "y2"

    # Create traces for each column in ynames.
    traces = [PlotlyJS.scatter(x = x, y = data[!, yname], mode = "lines", name = yname, yaxis = yname == ynames[1] ? yaxis_name : yaxis2_name) for yname in ynames]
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

    layout = PlotlyJS.Layout(
        title = PlotlyJS.attr(text = title, x = 0.5, font = font),
        xaxis_title = PlotlyJS.attr(text = xlab, font = font),
        yaxis = PlotlyJS.attr(title = ylab, side = "left"),
        font = font,
        legend_title = "Legend",
        plot_bgcolor = plot_bgcolour,
        paper_bgcolor = paper_bgcolour
    )

    if (!same_yaxis)
        layout = merge(layout, PlotlyJS.Layout(
            yaxis2 = PlotlyJS.attr(
                title = ylab2,
                overlaying = "y",
                side = "right")
            )
        )
    end

    plt = PlotlyJS.Plot(traces, layout)

    return plt
end

function plot_base(data::DataFrames.DataFrame,
                   xname::String, ynames::Array{String},
                   xlab::String, ylab::String, title::String,
                   subtitle::Union{String, Nothing} = nothing,
                   dark_mode::Bool = true,
                   ylab2::Union{String, Nothing} = nothing)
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

function ozflux_plot_timeseries(site::String, vars::Array{String},
                                data::DataFrame, xname::String,
                                xlab::String, ynames::Vector{String};
                                plotly::Bool = false, dark_mode::Bool = false,
                                same_yaxis::Bool = true)

    if !same_yaxis && length(vars) != 2
        error("Cannot use separate y-axis for >2 variables")
    end
                    
    ylab::String = ""
    title::String = ""
    ylab2::Union{String, Nothing} = nothing
    if length(vars) == 1 || !same_yaxis
        quant = find_quantity(first(vars))
        ylab = "$(quant.name) ($(quant.units))"
        title = "$site $(quant.long_name)"
    else
        title = site
        ylab = "Data"
    end

    subtitle = nothing
    if length(ynames) == 2
        # If plotting two series on the y-axis always show an R2.
        y1 = ynames[1]
        y2 = ynames[2]
        r2 = Statistics.cor(data[!, y1], data[!, y2]) ^ 2
        # Number of sig figs in displayed R2 values.
        r2_precision = 2
        subtitle = "R<sup>2</sup> = $(round(r2, digits = r2_precision))"
        # Having two ynames means either 1 variables (predidcted vs. observed),
        # or two variables. If two variables, we change the title to something
        # more appropriate, and potentially choose a 
        if length(vars) == 2
            if !same_yaxis
                quant2 = find_quantity(vars[2])
                ylab2 = "$(quant2.name) ($(quant2.units))"
            end
            title = "$site $y1 vs $y2"
        end
    end

    # Use plotly backend.
    if (plotly)
        return plot_plotly(data, xname, ynames, xlab, ylab, title, subtitle, dark_mode, ylab2)
    end

    # Base (ie static) plot.
    return plot_base(data, xname, ynames, xlab, ylab, title, subtitle, dark_mode, ylab2)
end

function ozflux_plot(repo::String, site::String, vars::Array{String};
                     plotly::Bool = false, dark_mode::Bool = false,
                     require_obs::Bool = false, same_yaxis::Bool = true)
    # Read all data into a single data frame.
    (data, ynames) = read_var(repo, site, vars, require_obs)

    return ozflux_plot_timeseries(site, vars, data, "date", "Date", ynames,
                                  plotly = plotly, dark_mode = dark_mode,
                                  same_yaxis = same_yaxis)
end

function ozflux_plot(repo::String, site::String, var::String;
                     plotly::Bool = false, dark_mode::Bool = false,
                     require_obs::Bool = false)

    return ozflux_plot(repo, site, [var], plotly = plotly,
                       dark_mode = dark_mode, require_obs = require_obs)
end

function ozflux_plot_subannual(repo::String, site::String, vars::Array{String},
                               aggregator::Function = Statistics.mean;
                               plotly::Bool = false, dark_mode::Bool = false,
                               require_obs::Bool = false,
                               same_yaxis::Bool = true)

    # Read all data into a single data frame.
    (data, ynames) = read_var(repo, site, vars, require_obs)
    data = aggregate_years(data, aggregator)

    return ozflux_plot_timeseries(site, vars, data, "day", "Day of Year",
                                  ynames, plotly = plotly,
                                  dark_mode = dark_mode,
                                  same_yaxis = same_yaxis)
end

function ozflux_plot_subannual(repo::String, site::String, var::String;
                               plotly::Bool = false, dark_mode::Bool = false,
                               require_obs::Bool = false,
                               same_yaxis::Bool = true)
    return ozflux_plot_subannual(repo, site, [var], plotly = plotly,
                                 dark_mode = dark_mode,
                                 require_obs = require_obs,
                                 same_yaxis = same_yaxis)
end
