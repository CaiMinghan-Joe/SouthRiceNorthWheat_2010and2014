* Test the interaction between education and historical rice share.
* Historical interaction is exploratory, schooling centered for rice main effect.
logit exercise c.edu_c##c.rice10 i.plants $C2 c.ln_gdp_hist c.urban2000_10 i.year, vce(cluster provcd) nolog
savecoef H3_interaction
test c.edu_c#c.rice10
post diag ("H3_interaction") ("interaction_wald_p") (r(p))
margins, dydx(edu_c) at(rice10=(`r25' `r75'))
savemarg H3_interaction AME_quartiles
savecontrast H3_interaction P75_minus_P25
margins, dydx(edu_c) at(rice10=(0(.5)8.5)) saving("$R2/data/figure_historical_AME.dta", replace)

* Recreate the two manuscript H3 tests using the archived wave-specific health coding.
* The previous coding treated raw health 1, 2, and 3-5 as distinct groups in 2010.
* The harmonized H3 model above remains the source for the corrected analyses.
tempvar archival_health3
gen byte `archival_health3' = health3
replace `archival_health3' = 1 if year==2010 & health_raw==1
replace `archival_health3' = 2 if year==2010 & health_raw==2
replace `archival_health3' = 3 if year==2010 & inrange(health_raw,3,5)
local archival_controls = subinstr("$C2","i.health3","i.`archival_health3'",1)
quietly logit exercise c.edu_c##c.rice10 i.plants `archival_controls' c.ln_gdp_hist c.urban2000_10 i.year, vce(cluster provcd) nolog
quietly test c.edu_c#c.rice10
post result ("H3_manuscript_coding") ("Wald") ("education_x_rice10") (.) (.) (r(p)) (.) (.) (e(N)) (e(N_clust))
quietly margins, dydx(edu_c) at(rice10=(`r25' `r75'))
savecontrast H3_manuscript_coding P75_minus_P25

postclose result
postclose diag
foreach f in main_model_results main_model_diagnostics descriptive {
    use "$R2/data/`f'.dta", clear
    export delimited using "$R2/tables/`f'.csv", replace
}
display "MAIN_MODELS_COMPLETE"
log close

