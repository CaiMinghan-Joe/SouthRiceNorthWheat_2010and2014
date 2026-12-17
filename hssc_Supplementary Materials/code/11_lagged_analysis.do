* Estimate the lagged two-wave model.
* S4. Two-wave temporal-ordering check. The outcome is 2014 exercise; 2010
* cognition and education enter with 2010 exercise and all 2010 controls.
* This selective two-wave sample is not a causal mediation design.
* -----------------------------------------------------------------------------
use "$R5/data/analysis_primary.dta", clear
bysort year: egen double word_z=std(wordtest)
bysort year: egen double math_z=std(mathtest)
tempfile primary_z cohort2010 eligible2014
save `primary_z'
preserve
keep if year==2010
keep pid
isid pid
save `cohort2010'
restore

use "$R5/data/eligible_rural_before_complete_cases.dta", clear
keep if year==2014
keep pid
isid pid
save `eligible2014'
use `cohort2010', clear
merge 1:1 pid using `eligible2014'
quietly count if _merge==3
post sd ("S4_lag") ("2010_primary_with_2014_eligible_rural") (r(N)) ("retained in the 2014 original-eligible rural file before complete-case and crop restrictions")

use `primary_z', clear
keep pid year exercise edu word_z math_z plants age_c age_c2 gender marriage ln_income health3 sportsArea provcd cid_wave
reshape wide exercise edu word_z math_z plants age_c age_c2 gender marriage ln_income health3 sportsArea provcd cid_wave, i(pid) j(year)
quietly count if !missing(exercise2010,exercise2014)
local npair=r(N)
post sd ("S4_lag") ("two_wave_primary_pairs") (`npair') ("meets the corrected primary-sample rules in both waves")
post sd ("S4_lag") ("retention_from_2010_primary") (`npair'/8452) ("two-wave primary pairs divided by 8,452 primary observations in 2010")
keep if !missing(exercise2010,exercise2014)

capture noisily logit exercise2014 c.edu2010 c.word_z2010 c.math_z2010 i.exercise2010 i.plants2010 c.age_c2010 c.age_c22010 i.gender2010 i.marriage2010 c.ln_income2010 i.health32010 i.sportsArea2010 i.provcd2010, vce(cluster provcd2010) nolog
local rc_lag=_rc
if `rc_lag' {
    post sr ("S4_lag") ("coefficient") ("cognition_2010") (.) (.) (.) (.) (.) (.) (.) ("failed") ("lagged logit return code `rc_lag'")
    post sd ("S4_lag") ("return_code") (`rc_lag') ("2014 exercise on 2010 predictors failed")
}
else {
    estimates save "$R5/estimates/S4_lag.ster", replace
    postall S4_lag coefficient "2014 exercise on 2010 education and standardized cognition, controlling 2010 exercise/covariates; selected two-wave sample"
    margins, dydx(edu2010 word_z2010 math_z2010)
    postmargins S4_lag AME "average probability derivatives in the selected two-wave sample; temporal ordering does not identify mediation"
}

postclose sr
postclose sd
postclose sb

foreach f in supplementary_results supplementary_diagnostics psm_balance {
    use "$R5/data/`f'.dta", clear
    export delimited using "$R5/tables/`f'.csv", replace
}

display "SUPPLEMENTARY_COMPLETE"
log close

