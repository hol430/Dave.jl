using Dave
using DataFrames
using Test
using Dates

test_repo = joinpath(tempdir(), "testdir")
site = "CumberlandPlain"
var = "test_sample"
filename = "$var.out"

function setup()
    filepath = joinpath(test_repo, "benchmarks", "ozflux", site, "out", filename)
    mkpath(dirname(filepath))
    open(filepath, "w") do file
        write(file, "  Lon     Lat Year Day col1 col2\n")
        write(file, "151.25 -33.85 2000   0  0.0  1.0\n")
        write(file, "151.25 -33.85 2000   1  0.1  2.0\n")
        write(file, "151.25 -33.85 2000   2  0.2  4.0\n")
    end
end

function teardown()
    rm(test_repo, force = true, recursive = true)
end

macro test_with_teardown(test_expr)
    return quote
        try
            setup()
            $test_expr
        finally
            teardown()
        end
    end
end

function test_read_ozflux()
    quant = Quantity(var, var, var, "")
    data = read_ozflux(test_repo, site, quant)

    # Test correct number of dimensions.
    @test nrow(data) == 3
    @test ncol(data) == 5

    # Test values.
    @test data.Lon == fill(151.25, 3)
    @test data.Lat == fill(-33.85, 3)
    @test data.date == Date(2000, 1, 1) .+ Day.([0, 1, 2])
    @test data.col1 ≈ [0.0, 0.1, 0.2]
    @test data.col2 ≈ [1.0, 2.0, 4.0]
end

@testset "Dave.jl" begin
    # Write your tests here.

    # Generate a sample .out file.
    @test_with_teardown test_read_ozflux()
    @test_with_teardown begin
        @inferred read_ozflux(test_repo, site, Quantity(var, var, var, ""))
    end
end
