* Fit historical-context models.

forvalues k=0/2 {
    local ctx ""
    if `k'>=1 local ctx "c.ln_gdp_hist"
    if `k'==2 local ctx "c.ln_gdp_hist c.urban2000_10"
    logit exercise c.edu c.rice10 i.plants $C2 `ctx' i.year, vce(cluster provcd) nolog
    savecoef H`k'_context
    margins, dydx(edu rice10 plants)
    savemarg H`k'_context AME
}

