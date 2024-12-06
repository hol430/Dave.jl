export known_outputs

known_outputs = [
    Quantity("lai", "LAI", "Leaf Area Index", "m2 m-2")
    Quantity("dave_lai", "LAI", "Leaf Area Index", "m2 m-2")
    Quantity("dave_gpp", "GPP", "Gross Primary Productivity", "gC m-2")
    Quantity("dave_resp", "Respiration", "Ecosystem Respiration", "gC/m2/day")
    Quantity("dave_npp", "NPP", "Net Primary Productivity", "gC/m2/day")
    Quantity("dave_nee", "NEE", "Net Ecosystem Exchange", "gC/m2/day")
    Quantity("dave_sw", "Soil Moisture", "Soil water content as fraction of available water holding capacity", "0-1")
    Quantity("dave_swmm", "Soil Moisture", "Soil water content", "mm")
    Quantity("dave_swvol", "Soil Moisture", "Volumetric soil water content", "m3/m3")
    Quantity("dave_evaporation", "Evaporation", "Soil Evaporation", "mm")
    Quantity("dave_transpiration", "Transpiration", "Transpiration", "mm")
    Quantity("dave_basalarea_inc", "Δ Basal Area", "Basal Area Increment", "cm^2")
    Quantity("dave_met_insol", "Shortwave Radiation", "Surface Downwelling Shortwave Radiation", "W m-2", "insol")
    Quantity("dave_met_par", "PAR", "Photosynthetically-active Radiation", "J m-2 day-1", "par")
]

function find_quantity(id::String)::Quantity
    for quant in known_outputs
        if quant.id == id
            return quant
        end
    end

    name = replace(id, "dave_" => "")
    return Quantity(id, name, name, "?")
end
