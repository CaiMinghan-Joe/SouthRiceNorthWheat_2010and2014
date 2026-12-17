* Test regional and income heterogeneity.
* Pooled regional interaction: do not set region counterfactually while
* keeping province FE fixed. Region main effect is absorbed by province FE.
melogit exercise c.edu i.part#c.edu i.plants $C2 $FE2 || cid_wave:, vce(cluster provcd) nolog
savecoef G1_region
test 1.part#c.edu
post diag ("G1_region") ("interaction_wald_p") (r(p))
margins, dydx(edu) over(part) predict(mu fixedonly)
savemarg G1_region AME_observed
savecontrast G1_region North_minus_South
margins, over(part) at(edu=(1 2 3 4 5 6)) predict(mu fixedonly) saving("$R2/data/figure_region_predictions.dta", replace)

foreach g in 0 1 {
    melogit exercise c.edu i.plants $C2 $FE2 if part==`g' || cid_wave:, vce(cluster provcd) nolog
    savecoef G1_split`g'
    margins, dydx(edu plants) predict(mu fixedonly)
    savemarg G1_split`g' AME_fixed
}

* Original income split retained, rebuilt using corrected pooled median.
melogit exercise c.edu##i.inc_high i.plants $C2 $FE2 || cid_wave:, vce(cluster provcd) nolog
savecoef G2_income
test 1.inc_high#c.edu
post diag ("G2_income") ("interaction_wald_p") (r(p))
margins, dydx(edu) over(inc_high) predict(mu fixedonly)
savemarg G2_income AME_observed
savecontrast G2_income High_minus_Low
margins, over(inc_high) at(edu=(1 2 3 4 5 6)) predict(mu fixedonly) saving("$R2/data/figure_income_predictions.dta", replace)
foreach g in 0 1 {
    melogit exercise c.edu i.plants $C2 $FE2 if inc_high==`g' || cid_wave:, vce(cluster provcd) nolog
    savecoef G2_split`g'
    margins, dydx(edu plants) predict(mu fixedonly)
    savemarg G2_split`g' AME_fixed
}

