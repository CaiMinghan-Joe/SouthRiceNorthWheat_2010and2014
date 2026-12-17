****************************************************
* HSSC MANUSCRIPT REPLICATION
****************************************************
version 17.0
clear all
set more off
set linesize 255
set seed 20260910
capture log close _all

* Run from the folder containing this file and clean data.dta.
* Alternatively, pass that folder as the first quoted argument to do.
args package_root
if `"`package_root'"' != "" {
    cd `"`package_root'"'
}

* All inputs and outputs use paths relative to the extracted package.
global ROOT "."
global OUTPUT "$ROOT/output"
global TABLES "$OUTPUT/tables"
global LOGS "$OUTPUT/logs"
global ESTIMATES "$OUTPUT/estimates"

capture confirm file "$ROOT/clean data.dta"
if _rc {
    di as error "clean data.dta was not found. Run from the folder containing this do-file."
    di as error "See README.md for CFPS data-access and redistribution restrictions."
    exit 601
}

capture mkdir "$OUTPUT"
capture mkdir "$TABLES"
capture mkdir "$LOGS"
capture mkdir "$OUTPUT/data"
capture mkdir "$ESTIMATES"
log using "$LOGS/run_replication.log", text replace name(master)

* Load the Stata extensions from the fixed GitHub revision used for testing.
* This step downloads software only. CFPS analysis data are read locally.
capture mkdir "$OUTPUT/ado"
local depbase "https://raw.githubusercontent.com/CaiMinghan-Joe/SouthRiceNorthWheat_2010and2014/3fcc10945359c78e9e28f2ede23997d80184da21/hssc_Supplementary%20Materials/vendor/ado"
foreach name in fairlie.ado khb.ado khbtab.ado lkhb.mlib psmatch2.ado {
    capture confirm file "$OUTPUT/ado/`name'"
    if _rc {
        tempfile dependency
        capture noisily copy "`depbase'/`name'" "`dependency'", replace
        if _rc {
            display as error "Could not download the tested Stata extension `name'."
            display as error "Download that file from `depbase' and put it in output/ado."
            capture log close master
            exit 601
        }
        copy "`dependency'" "$OUTPUT/ado/`name'", replace
    }
}
adopath ++ "$OUTPUT/ado"
mata: mata mlib index

* Prepare the analytical samples.
version 17.0
clear all
set more off

use "$ROOT/clean data.dta", clear
isid pid year
count
assert r(N)==16035
assert initial_eligible_N==20148
count if sample_current_ricewheat==1
assert r(N)==15752
count if sample_allrural==1
assert r(N)==15418
count if sample_primary==1
assert r(N)==15165
assert health3==1 if inrange(health_raw,1,3)
assert health3==2 if health_raw==4
assert health3==3 if health_raw==5
assert missing(health3) if health_raw<0 | missing(health_raw)
assert rice10==rice_hist*10 if !missing(rice10,rice_hist)
assert age_c==age-45 if !missing(age)
assert age_c2==age_c^2 if !missing(age_c)

preserve
keep if sample_primary==1
count if year==2010
assert r(N)==8452
count if year==2014
assert r(N)==6713
egen byte tag_province=tag(provcd)
count if tag_province
assert r(N)==23
drop tag_province
egen byte tag_community_wave=tag(cid_wave)
count if tag_community_wave
assert r(N)==506
drop tag_community_wave
save "$OUTPUT/data/analysis_primary.dta", replace
restore

preserve
keep if sample_allrural==1
foreach v in income_clean income_w ln_income ln_income_raw inc_high income_split_log edu_c edu_center {
    replace `v'=`v'_allrural
}
save "$OUTPUT/data/analysis_allrural.dta", replace
restore

save "$OUTPUT/data/eligible_rural_before_complete_cases.dta", replace
display "PREPARE_ANALYSIS_FILES_COMPLETE"

* Estimate the main models.
version 17.0
clear all
set more off
set linesize 255
set seed 20260910
global R2 "$OUTPUT"
log using "$R2/logs/02_main_models.log", text replace
about
which fairlie
which khb
which psmatch2
global C2 "c.age_c c.age_c2 i.gender i.marriage c.ln_income i.health3 i.sportsArea"
global FE2 "i.provcd i.year"
postfile result str32 model str16 scale str100 term double estimate se p lower upper long N int clusters using "$R2/data/main_model_results.dta", replace
postfile diag str32 model str40 statistic double value using "$R2/data/main_model_diagnostics.dta", replace

program define savecoef
    args model
    estimates save "$R2/estimates/`model'.ster", replace
    matrix BB=e(b)
    matrix VV=e(V)
    local names: colfullnames BB
    local j=0
    foreach term of local names {
        local ++j
        local b=BB[1,`j']
        local se=sqrt(VV[`j',`j'])
        local pp=cond(`se'>0,2*normal(-abs(`b'/`se')),.)
        post result ("`model'") ("coefficient") ("`term'") (`b') (`se') (`pp') (`b'-invnormal(.975)*`se') (`b'+invnormal(.975)*`se') (e(N)) (e(N_clust))
    }
    foreach st in N N_clust ll converged {
        capture post diag ("`model'") ("`st'") (e(`st'))
    }
end

program define savemarg
    args model scale
    matrix TT=r(table)
    local names: colfullnames TT
    local j=0
    foreach term of local names {
        local ++j
        post result ("`model'") ("`scale'") ("`term'") (TT[1,`j']) (TT[2,`j']) (TT[4,`j']) (TT[5,`j']) (TT[6,`j']) (e(N)) (e(N_clust))
    }
end

program define savecontrast
    args model term
    matrix CB=r(b)
    matrix CV=r(V)
    assert colsof(CB)==2
    local d=CB[1,2]-CB[1,1]
    local s=sqrt(CV[1,1]+CV[2,2]-2*CV[1,2])
    local p=2*normal(-abs(`d'/`s'))
    post result ("`model'") ("AME_difference") ("`term'") (`d') (`s') (`p') (`d'-invnormal(.975)*`s') (`d'+invnormal(.975)*`s') (e(N)) (e(N_clust))
end

use "$R2/data/analysis_primary.dta", clear
isid pid year
assert _N==15165
quietly summarize edu
local ec=r(mean)
quietly summarize rice10, detail
local r25=r(p25)
local r75=r(p75)
post diag ("sample") ("education_center") (`ec')
post diag ("sample") ("rice10_p25") (`r25')
post diag ("sample") ("rice10_p75") (`r75')
quietly summarize income_split_log
post diag ("sample") ("income_median_log") (r(mean))

* Descriptive statistics use exactly the primary estimation sample.
preserve
postfile ds str20 group str32 variable double N mean sd min max using "$R2/data/descriptive.dta", replace
foreach g in All South North Wave2010 Wave2014 Rice Wheat {
    local iff "1"
    if "`g'"=="South" local iff "part==0"
    if "`g'"=="North" local iff "part==1"
    if "`g'"=="Wave2010" local iff "year==2010"
    if "`g'"=="Wave2014" local iff "year==2014"
    if "`g'"=="Rice" local iff "plants==0"
    if "`g'"=="Wheat" local iff "plants==1"
    foreach v in exercise exercise_freq edu plants age gender marriage income_raw ln_income health3 sportsArea rice_hist ln_gdp_hist urban2000 wordtest mathtest {
        quietly summarize `v' if `iff'
        post ds ("`g'") ("`v'") (r(N)) (r(mean)) (r(sd)) (r(min)) (r(max))
    }
}
postclose ds
restore

* Canonical baseline ID baseline-9e91decddf7a.
melogit exercise i.provcd i.year || cid_wave:, vce(cluster provcd) nolog
savecoef B0_null
estat icc
return list
melogit exercise c.edu i.plants $C2 $FE2 || cid_wave:, vce(cluster provcd) nolog
savecoef B1_baseline
estat icc
return list
margins, dydx(edu plants) predict(mu fixedonly)
savemarg B1_baseline AME_fixed

* Population-level logit alternative and historical-context progression.
logit exercise c.edu i.plants $C2 $FE2, vce(cluster provcd) nolog
savecoef B2_logit_FE
margins, dydx(edu plants)
savemarg B2_logit_FE AME

forvalues k=0/2 {
    local ctx ""
    if `k'>=1 local ctx "c.ln_gdp_hist"
    if `k'==2 local ctx "c.ln_gdp_hist c.urban2000_10"
    logit exercise c.edu c.rice10 i.plants $C2 `ctx' i.year, vce(cluster provcd) nolog
    savecoef H`k'_context
    margins, dydx(edu rice10 plants)
    savemarg H`k'_context AME
}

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

* Run the Fairlie decomposition.
version 17.0
clear all
set more off
if c(MP) capture set processors 2
set linesize 255
set seed 20260910
global R3 "$OUTPUT"
log using "$R3/logs/03_fairlie.log", text replace
use "$R3/data/analysis_primary.dta", clear
assert _N==15165
isid pid year
global Fbase "edu plants (age: age_c age_c2) gender marriage ln_income (health: health_fair health_poor) sportsArea year14"
global Fhist "$Fbase rice10"
global Ffull "$Fhist ln_gdp_hist urban2000_10"

* All three point models share the complete primary sample and year adjustment.
* The age polynomial and health dummy set are swapped jointly, not separately.
* Contributions and gap use South minus North; shares divide by the raw gap.
* Built-in variances are not used for cross-component inference.
postfile fp str8 model str32 term double estimate double builtin_se double share_raw_gap long N long N_south long N_north long reps using "$R3/data/fairlie_point.dta", replace
forvalues k=0/2 {
    local rhs "$Fbase"
    if `k'==1 local rhs "$Fhist"
    if `k'==2 local rhs "$Ffull"
    set seed 20260910
    fairlie exercise `rhs', by(part) pooled ro reps(1000) nodots
    estimates save "$R3/estimates/F`k'_fairlie.ster", replace
    matrix FB=e(b)
    matrix FV=e(V)
    local fterms: colnames FB
    local gap=e(diff)
    local j=0
    foreach v of local fterms {
        local ++j
        post fp ("F`k'") ("`v'") (FB[1,`j']) (sqrt(FV[`j',`j'])) (100*FB[1,`j']/`gap') (e(N)) (e(N_0)) (e(N_1)) (e(reps))
    }
    foreach v in diff expl pr_0 pr_1 {
        post fp ("F`k'") ("`v'") (e(`v')) (.) (cond(inlist("`v'","diff","expl"),100*e(`v')/`gap',.)) (e(N)) (e(N_0)) (e(N_1)) (e(reps))
    }
}
postclose fp
preserve
use "$R3/data/fairlie_point.dta", clear
export delimited using "$R3/tables/fairlie_point.csv", replace
restore
display "FAIRLIE_POINT_COMPLETE"

* Province clusters are resampled within the original South/North strata.
* Full F2 only: 999 outer draws, 100 random-order matches per draw.
* Each draw refits the pooled reference model. No significance selection.
postfile fb int draw int rc str32 term double estimate double raw_gap long N using "$R3/data/fairlie_bootstrap_draws.dta", replace
set seed 20260910
forvalues b=1/999 {
    preserve
    bsample, strata(part) cluster(provcd)
    capture quietly fairlie exercise $Ffull, by(part) pooled ro reps(100) nodots
    local rc=_rc
    if `rc'==0 {
        matrix BT=e(b)
        local terms: colnames BT
        local j=0
        foreach v of local terms {
            local ++j
            post fb (`b') (0) ("`v'") (BT[1,`j']) (e(diff)) (e(N))
        }
        foreach v in diff expl pr_0 pr_1 {
            post fb (`b') (0) ("`v'") (e(`v')) (e(diff)) (e(N))
        }
    }
    else post fb (`b') (`rc') ("FAILED") (.) (.) (_N)
    restore
    if mod(`b',25)==0 display "FAIRLIE_OUTER_DRAW `b'"
}
postclose fb
use "$R3/data/fairlie_bootstrap_draws.dta", clear
export delimited using "$R3/tables/fairlie_bootstrap_draws.csv", replace
display "FAIRLIE_BOOTSTRAP_COMPLETE"
log close

* Run the robustness checks.
version 17.0
clear all
set more off
set linesize 255
set seed 20260910

global R4 "$OUTPUT"
log using "$R4/logs/04_robustness.log", text replace

* Frozen robustness menu. Facility-control estimates are provisional pending
* source-level audit of conditional community-question skip codes.
local C "c.age_c c.age_c2 i.gender i.marriage c.ln_income i.health3 i.sportsArea"
local FE "i.provcd i.year"
postfile rr str40 robustness_variant_id str24 model str32 term double estimate se p long N int clusters str18 status str120 note using "$R4/data/robustness_results.dta", replace
postfile bb int rep str12 target double ame_edu ame_rice ame_diff byte success using "$R4/data/historical_province_bootstrap_draws.dta", replace

program define post_edu
    args variant model note
    matrix B=e(b)
    matrix V=e(V)
    local pos=colnumb(B,"edu")
    if `pos' > 0 {
        local b=B[1,`pos']
        local s=sqrt(V[`pos',`pos'])
        local p=2*normal(-abs(`b'/`s'))
        post rr ("`variant'") ("`model'") ("edu") (`b') (`s') (`p') (e(N)) (e(N_clust)) ("ok") ("`note'")
    }
end

program define post_ame_edu
    args variant model note
    quietly margins, dydx(edu)
    matrix T=r(table)
    local b=T[1,1]
    local s=T[2,1]
    local p=T[4,1]
    post rr ("`variant'") ("`model'") ("AME_edu") (`b') (`s') (`p') (e(N)) (e(N_clust)) ("ok") ("`note'")
end

* Pre-specified wave estimands and all-rural crop-status sensitivity.
use "$R4/data/analysis_primary.dta", clear
foreach y in 2010 2014 {
    capture noisily melogit exercise c.edu i.plants `C' `FE' if year==`y' || cid_wave:, vce(cluster provcd) nolog
    if _rc post rr ("wave_`y'") ("melogit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; facility control provisional")
    else {
        post_edu wave_`y' melogit "frozen baseline within wave; facility control provisional"
        post_ame_edu wave_`y' melogit "fixed-part AME; facility control provisional"
    }
}

use "$R4/data/analysis_allrural.dta", clear
capture noisily melogit exercise c.edu i.crop_status `C' `FE' || cid_wave:, vce(cluster provcd) nolog
if _rc post rr ("allrural_cropstatus") ("melogit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; crop_status=neither/rice/wheat/mixed")
else {
    post_edu allrural_cropstatus melogit "all rural; i.crop_status retains neither and mixed; facility control provisional"
    post_ame_edu allrural_cropstatus melogit "fixed-part AME; facility control provisional"
}

* Link-function, education-functional-form, and income-transform sensitivities.
use "$R4/data/analysis_primary.dta", clear
capture noisily probit exercise c.edu i.plants `C' `FE', vce(cluster provcd) nolog
if _rc post rr ("probit") ("probit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; facility control provisional")
else {
    post_edu probit probit "province/year FE, province clustered; facility control provisional"
    post_ame_edu probit probit "AME; facility control provisional"
}

capture noisily melogit exercise i.edu_cat i.plants `C' `FE' || cid_wave:, vce(cluster provcd) nolog
if _rc post rr ("education_categorical") ("melogit") ("education_categories") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; categories 6+ combined")
else {
    matrix B=e(b)
    matrix V=e(V)
    local cn: colfullnames B
    foreach z of local cn {
        if strpos("`z'",".edu_cat") {
            local j=colnumb(B,"`z'")
            local b=B[1,`j']
            local s=sqrt(V[`j',`j'])
            local p=2*normal(-abs(`b'/`s'))
            post rr ("education_categorical") ("melogit") ("`z'") (`b') (`s') (`p') (e(N)) (e(N_clust)) ("ok") ("education categories, 6+ combined; facility control provisional")
        }
    }
}

local Craw "c.age_c c.age_c2 i.gender i.marriage c.ln_income_raw i.health3 i.sportsArea"
capture noisily melogit exercise c.edu i.plants `Craw' `FE' || cid_wave:, vce(cluster provcd) nolog
if _rc post rr ("unwinsorized_income") ("melogit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; no income winsorization")
else {
    post_edu unwinsorized_income melogit "uses ln_income_raw; facility control provisional"
    post_ame_edu unwinsorized_income melogit "fixed-part AME; facility control provisional"
}

* Leave-one-province-out uses the frozen primary specification and preserves every attempt.
use "$R4/data/analysis_primary.dta", clear
levelsof provcd, local(provs)
foreach p of local provs {
    capture noisily melogit exercise c.edu i.plants `C' `FE' if provcd!=`p' || cid_wave:, vce(cluster provcd) nolog
    if _rc post rr ("leaveout_p`p'") ("melogit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; facility control provisional")
    else {
        post_edu leaveout_p`p' melogit "excluded province `p'; facility control provisional"
        post_ame_edu leaveout_p`p' melogit "excluded province `p'; fixed-part AME; facility control provisional"
    }
}

* Historical estimands: logit + year FE + province clustering, no province FE.
use "$R4/data/analysis_primary.dta", clear
capture noisily logit exercise c.edu c.rice10 i.plants `C' c.ln_gdp_hist c.urban2016_10 i.year, vce(cluster provcd) nolog
if _rc post rr ("historical_urban2016") ("logit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; urban2016 replacement")
else {
    post_edu historical_urban2016 logit "historical urban2016 replacement; facility control provisional"
    quietly margins, dydx(rice10)
    matrix T=r(table)
    post rr ("historical_urban2016") ("logit") ("AME_rice10") (T[1,1]) (T[2,1]) (T[4,1]) (e(N)) (e(N_clust)) ("ok") ("historical urban2016 replacement; facility control provisional")
}

capture noisily logit exercise c.edu c.rice10 i.plants `C' c.ln_gdp_hist c.urban2000_10 i.year if !inlist(provcd,50,51), vce(cluster provcd) nolog
if _rc post rr ("historical_excl_SC_CQ") ("logit") ("edu") (.) (.) (.) (.) (.) ("failed") ("return code `_rc'; exclude Sichuan/Chongqing")
else {
    post_edu historical_excl_SC_CQ logit "exclude provinces 50 and 51; facility control provisional"
    quietly margins, dydx(rice10)
    matrix T=r(table)
    post rr ("historical_excl_SC_CQ") ("logit") ("AME_rice10") (T[1,1]) (T[2,1]) (T[4,1]) (e(N)) (e(N_clust)) ("ok") ("exclude provinces 50 and 51; facility control provisional")
}

* External 1,999-draw province bootstrap. Quantiles and education centering are
* frozen from the original primary data and retained in each draw.
use "$R4/data/analysis_primary.dta", clear
quietly summarize rice10, detail
local r25=r(p25)
local r75=r(p75)
tempfile base
save `base'
forvalues r=1/1999 {
    use `base', clear
    bsample, cluster(provcd) idcluster(bs_prov)
    capture noisily logit exercise c.edu c.rice10 i.plants `C' c.ln_gdp_hist c.urban2000_10 i.year, nolog
    if _rc {
        post bb (`r') ("H2") (.) (.) (.) (0)
    }
    else {
        capture quietly margins, dydx(edu rice10)
        if _rc post bb (`r') ("H2") (.) (.) (.) (0)
        else {
            matrix T=r(table)
            post bb (`r') ("H2") (T[1,1]) (T[1,2]) (.) (1)
        }
    }
    use `base', clear
    bsample, cluster(provcd) idcluster(bs_prov)
    capture noisily logit exercise c.edu_c##c.rice10 i.plants `C' c.ln_gdp_hist c.urban2000_10 i.year, nolog
    if _rc post bb (`r') ("H3") (.) (.) (.) (0)
    else {
        capture quietly margins, dydx(edu_c) at(rice10=(`r25' `r75'))
        if _rc post bb (`r') ("H3") (.) (.) (.) (0)
        else {
            matrix T=r(table)
            local d=T[1,2]-T[1,1]
            post bb (`r') ("H3") (T[1,1]) (.) (`d') (1)
        }
    }
    if mod(`r',100)==0 display "BOOTSTRAP_REP=`r'"
}
postclose bb
postclose rr

use "$R4/data/robustness_results.dta", clear
export delimited using "$R4/tables/robustness_results.csv", replace

use "$R4/data/main_model_results.dta", clear
quietly summarize estimate if model=="H2_context" & scale=="AME" & term=="edu", meanonly
local point_h2_edu=r(mean)
quietly summarize estimate if model=="H2_context" & scale=="AME" & term=="rice10", meanonly
local point_h2_rice=r(mean)
quietly summarize estimate if model=="H3_interaction" & scale=="AME_difference" & term=="P75_minus_P25", meanonly
local point_h3_diff=r(mean)

use "$R4/data/historical_province_bootstrap_draws.dta", clear
postfile hs str8 target str24 term double estimate long attempted successful failures double bootstrap_se lower upper using "$R4/data/historical_province_bootstrap_summary.dta", replace
quietly count if target=="H2"
local attempted_h2=r(N)
quietly count if target=="H2" & success==1
local successful_h2=r(N)
foreach v in ame_edu ame_rice {
    quietly summarize `v' if target=="H2" & success==1
    local bse=r(sd)
    quietly _pctile `v' if target=="H2" & success==1, p(2.5 97.5)
    local lo=r(r1)
    local hi=r(r2)
    if "`v'"=="ame_edu" local point=`point_h2_edu'
    if "`v'"=="ame_rice" local point=`point_h2_rice'
    post hs ("H2") ("`v'") (`point') (`attempted_h2') (`successful_h2') (`attempted_h2'-`successful_h2') (`bse') (`lo') (`hi')
}
quietly count if target=="H3"
local attempted_h3=r(N)
quietly count if target=="H3" & success==1
local successful_h3=r(N)
quietly summarize ame_diff if target=="H3" & success==1
local bse=r(sd)
quietly _pctile ame_diff if target=="H3" & success==1, p(2.5 97.5)
post hs ("H3") ("P75_minus_P25") (`point_h3_diff') (`attempted_h3') (`successful_h3') (`attempted_h3'-`successful_h3') (`bse') (r(r1)) (r(r2))
postclose hs
use "$R4/data/historical_province_bootstrap_summary.dta", clear
export delimited using "$R4/tables/historical_province_bootstrap_summary.csv", replace
display "ROBUSTNESS_COMPLETE"
log close

* Estimate the supplementary models.
version 17.0
clear all
set more off
set linesize 255
set seed 20260910

global R5 "$OUTPUT"
log using "$R5/logs/05_supplementary.log", text replace
display "Stata version: " c(stata_version)
which psmatch2
which khb

local C "c.age_c c.age_c2 i.gender i.marriage c.ln_income i.health3 i.sportsArea"
local FE "i.provcd i.year"

postfile sr str32 model str24 scale str100 term double estimate se p lower upper long N int clusters str16 status str244 note using "$R5/data/supplementary_results.dta", replace
postfile sd str32 model str48 statistic double value str244 note using "$R5/data/supplementary_diagnostics.dta", replace
postfile sb str12 stage str32 variable double treated_mean control_mean smd variance_ratio using "$R5/data/psm_balance.dta", replace

program define postall
    args model scale note
    matrix B=e(b)
    matrix V=e(V)
    local names: colfullnames B
    local n=.
    local c=.
    capture local n=e(N)
    capture local c=e(N_clust)
    local j=0
    foreach term of local names {
        local ++j
        local b=B[1,`j']
        local s=sqrt(V[`j',`j'])
        local pp=cond(`s'>0,2*normal(-abs(`b'/`s')),. )
        post sr ("`model'") ("`scale'") ("`term'") (`b') (`s') (`pp') (`b'-invnormal(.975)*`s') (`b'+invnormal(.975)*`s') (`n') (`c') ("ok") ("`note'")
    }
end

program define postmargins
    args model scale note
    matrix T=r(table)
    local names: colfullnames T
    local n=.
    local c=.
    capture local n=e(N)
    capture local c=e(N_clust)
    local j=0
    foreach term of local names {
        local ++j
        post sr ("`model'") ("`scale'") ("`term'") (T[1,`j']) (T[2,`j']) (T[4,`j']) (T[5,`j']) (T[6,`j']) (`n') (`c') ("ok") ("`note'")
    }
end

* -----------------------------------------------------------------------------
* S1. Prespecified 1:2 propensity-score matching (ATET).
* Treatment is completed junior secondary or above (edu>=3). Matching uses
* the original covariate set plus province and wave indicators. Default
* replacement is retained; no outcome-driven caliper or trimming is introduced.
* -----------------------------------------------------------------------------
use "$R5/data/analysis_primary.dta", clear
isid pid year
gen byte edu_high=edu>=3
capture confirm variable year14
if _rc gen byte year14=year==2014
tab provcd, gen(pv_)
unab pvall: pv_*
local pvbase: word 1 of `pvall'
local pvlist: list pvall - pvbase
local psmvars "plants age_c age_c2 gender marriage ln_income health_fair health_poor sportsArea year14 `pvlist'"
sort pid year
quietly count if edu_high==1
post sd ("S1_PSM") ("treated_before") (r(N)) ("education at least junior secondary")
quietly count if edu_high==0
post sd ("S1_PSM") ("controls_before") (r(N)) ("education below junior secondary")

capture noisily psmatch2 edu_high `psmvars', outcome(exercise) logit neighbor(2) common
local rc_psm=_rc
if `rc_psm' {
    post sr ("S1_PSM") ("ATET") ("edu_high") (.) (.) (.) (.) (.) (.) (.) ("failed") ("psmatch2 return code `rc_psm'; frozen 1:2 common-support specification")
    post sd ("S1_PSM") ("return_code") (`rc_psm') ("psmatch2 failed")
}
else {
    local att=r(att)
    local seatt=r(seatt)
    local patt=2*normal(-abs(`att'/`seatt'))
    quietly count if _treated==1 & _support==1
    local nt=r(N)
    quietly count if _treated==0 & _weight>0 & _support==1
    local nc=r(N)
    post sr ("S1_PSM") ("ATET") ("edu_high") (`att') (`seatt') (`patt') (`att'-invnormal(.975)*`seatt') (`att'+invnormal(.975)*`seatt') (`nt') (.) ("ok") ("1:2 nearest-neighbor matching with replacement and common support; psmatch2 approximate SE")
    post sd ("S1_PSM") ("treated_on_support") (`nt') ("treated observations retained on common support")
    post sd ("S1_PSM") ("unique_controls_used") (`nc') ("control observations with positive matching weight")
    foreach g in 0 1 {
        quietly count if _treated==`g' & _support==0
        post sd ("S1_PSM") ("offsupport_group`g'") (r(N)) ("group 0=below junior secondary; group 1=junior secondary or above")
        quietly summarize _pscore if _treated==`g'
        post sd ("S1_PSM") ("pscore_min_group`g'") (r(min)) ("estimated propensity-score range")
        post sd ("S1_PSM") ("pscore_max_group`g'") (r(max)) ("estimated propensity-score range")
    }

    foreach v of local psmvars {
        quietly summarize `v' if _treated==1
        local mt=r(mean)
        local vt=r(Var)
        quietly summarize `v' if _treated==0
        local mc=r(mean)
        local vc=r(Var)
        local smd=100*(`mt'-`mc')/sqrt((`vt'+`vc')/2)
        local vr=cond(`vc'>0,`vt'/`vc',.)
        post sb ("before") ("`v'") (`mt') (`mc') (`smd') (`vr')

        quietly summarize `v' [aw=_weight] if _treated==1 & _support==1
        local mt=r(mean)
        local vt=r(Var)
        quietly summarize `v' [aw=_weight] if _treated==0 & _support==1 & _weight>0
        local mc=r(mean)
        local vc=r(Var)
        local smd=100*(`mt'-`mc')/sqrt((`vt'+`vc')/2)
        local vr=cond(`vc'>0,`vt'/`vc',.)
        post sb ("after") ("`v'") (`mt') (`mc') (`smd') (`vr')
    }

    preserve
    gen byte score_bin=min(floor(_pscore*20)+1,20) if !missing(_pscore)
    collapse (count) N=_pscore (mean) mean_pscore=_pscore (sum) on_support=_support, by(_treated score_bin)
    rename _treated edu_high
    save "$R5/data/psm_overlap_bins.dta", replace
    export delimited using "$R5/tables/psm_overlap_bins.csv", replace
    restore

    keep pid year exercise edu edu_high _treated _support _weight _pscore _id _nn _n1 _n2
    save "$R5/data/psm_matched_working.dta", replace
}

* -----------------------------------------------------------------------------
* S2. Community-wave leave-one-out mean education instrument.
* The instrument is constructed from every nonmissing education report in the
* original-eligible rural file, before primary crop and complete-case filters.
* -----------------------------------------------------------------------------
use "$R5/data/eligible_rural_before_complete_cases.dta", clear
keep if !missing(edu)
bysort cid_wave: egen double community_edu_sum=total(edu)
bysort cid_wave: gen long community_edu_n=_N
bysort cid_wave: keep if _n==1
keep cid_wave community_edu_sum community_edu_n
tempfile community_edu
save `community_edu'

use "$R5/data/analysis_primary.dta", clear
merge m:1 cid_wave using `community_edu', assert(match using) keep(match) nogen
gen double loo_edu=(community_edu_sum-edu)/(community_edu_n-1) if community_edu_n>1
quietly count if community_edu_n<=1
post sd ("S2_IV") ("singleton_primary_observations") (r(N)) ("excluded because a leave-one-out community-wave mean is undefined")
quietly egen byte tag_singleton=tag(cid_wave) if community_edu_n<=1
quietly count if tag_singleton==1
post sd ("S2_IV") ("singleton_community_waves") (r(N)) ("eligible-rural nonmissing-education community-wave groups of size one")
drop tag_singleton

capture noisily regress edu c.loo_edu i.plants `C' `FE' if !missing(loo_edu), vce(cluster provcd)
local rc_fs=_rc
if `rc_fs' {
    post sr ("S2_IV_firststage") ("coefficient") ("loo_edu") (.) (.) (.) (.) (.) (.) (.) ("failed") ("first-stage return code `rc_fs'")
    post sd ("S2_IV") ("firststage_return_code") (`rc_fs') ("clustered linear first stage failed")
}
else {
    estimates save "$R5/estimates/S2_IV_firststage.ster", replace
    gen byte iv_sample=e(sample)
    matrix B=e(b)
    matrix V=e(V)
    local j=colnumb(B,"loo_edu")
    local b=B[1,`j']
    local s=sqrt(V[`j',`j'])
    local pp=2*ttail(e(df_r),abs(`b'/`s'))
    post sr ("S2_IV_firststage") ("coefficient") ("loo_edu") (`b') (`s') (`pp') (`b'-invttail(e(df_r),.025)*`s') (`b'+invttail(e(df_r),.025)*`s') (e(N)) (e(N_clust)) ("ok") ("community-wave leave-one-out mean from pre-complete-case eligible rural sample")
    test loo_edu
    post sd ("S2_IV") ("firststage_cluster_F") (r(F)) ("one excluded instrument; province-clustered test")
    post sd ("S2_IV") ("firststage_p") (r(p)) ("one excluded instrument; province-clustered test")
    local r2u=e(r2)
    quietly regress edu i.plants `C' `FE' if iv_sample
    local r2r=e(r2)
    local partialr2=(`r2u'-`r2r')/(1-`r2r')
    post sd ("S2_IV") ("firststage_partial_R2") (`partialr2') ("incremental conventional R-squared; clustered F is the inference statistic")
    quietly count if iv_sample
    post sd ("S2_IV") ("analysis_N") (r(N)) ("primary rows with defined leave-one-out instrument")

    capture noisily ivprobit exercise i.plants `C' `FE' (edu=loo_edu) if iv_sample, vce(cluster provcd)
    local rc_iv=_rc
    if `rc_iv' {
        post sr ("S2_IV_probit") ("coefficient") ("edu") (.) (.) (.) (.) (.) (.) (.) ("failed") ("ivprobit return code `rc_iv'; instrument validity is not inferred from relevance")
        post sd ("S2_IV") ("ivprobit_return_code") (`rc_iv') ("maximum-likelihood IV-probit failed")
    }
    else {
        estimates save "$R5/estimates/S2_IV_probit.ster", replace
        postall S2_IV_probit coefficient "maximum-likelihood IV-probit; latent-index coefficients; province-clustered VCE"
        capture noisily margins, dydx(edu) predict(pr)
        local rc_marg=_rc
        if `rc_marg' {
            post sr ("S2_IV_probit") ("AME") ("edu") (.) (.) (.) (.) (.) (e(N)) (e(N_clust)) ("failed") ("IV-probit probability AME return code `rc_marg'")
        }
        else postmargins S2_IV_probit AME "average probability derivative from the fitted IV-probit; not evidence that the exclusion restriction holds"
        capture noisily estat endogenous
    }
}

* -----------------------------------------------------------------------------
* S3. KHB rescaling-adjusted nested-model decomposition with verified comparable
* word and math algorithms; scores are standardized separately within each wave.
* -----------------------------------------------------------------------------
use "$R5/data/analysis_primary.dta", clear
bysort year: egen double word_z=std(wordtest)
bysort year: egen double math_z=std(mathtest)
quietly count if missing(word_z,math_z)
post sd ("S3_KHB") ("cognition_missing") (r(N)) ("wordtest/mathtest special codes were removed during source reconstruction")
capture noisily khb probit exercise c.edu || c.word_z c.math_z, concomitant(i.plants `C' `FE') vce(cluster provcd) summary disentangle
local rc_khb=_rc
if `rc_khb' {
    post sr ("S3_KHB") ("coefficient") ("edu") (.) (.) (.) (.) (.) (.) (.) ("failed") ("khb return code `rc_khb'")
    post sd ("S3_KHB") ("return_code") (`rc_khb') ("KHB probit failed")
}
else {
    estimates save "$R5/estimates/S3_KHB_core.ster", replace
    ereturn list
    matrix list e(b)
    postall S3_KHB coefficient "KHB probit total, direct and rescaling-adjusted difference; cognition is not treated as causally identified mediation"

    capture noisily khb probit exercise c.edu || c.word_z c.math_z, concomitant(i.plants `C' `FE') vce(cluster provcd) disentangle postdisentangle
    local rc_dis=_rc
    if `rc_dis' {
        post sr ("S3_KHB_disentangle") ("component") ("cognition_components") (.) (.) (.) (.) (.) (.) (.) ("failed") ("postdisentangle return code `rc_dis'")
    }
    else {
        estimates save "$R5/estimates/S3_KHB_disentangle.ster", replace
        ereturn list
        matrix list e(b)
        postall S3_KHB_disentangle component "KHB contribution of standardized word and math scores to the nested-model coefficient difference"
    }
}

* -----------------------------------------------------------------------------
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

* Estimate gender heterogeneity.
version 17.0
clear all
set more off
set linesize 255
set seed 20260914

* Package paths are defined by the master do-file.
capture log close _all
log using "$OUTPUT/logs/06_gender_heterogeneity.log", text replace

postfile out str24 model str32 statistic double estimate se p lower upper long N int clusters using "$OUTPUT/data/gender_heterogeneity.dta", replace
use "$OUTPUT/data/analysis_primary.dta", clear
isid pid year

melogit exercise c.edu##i.gender i.plants c.age_c c.age_c2 i.marriage c.ln_income i.health3 i.sportsArea i.provcd i.year || cid_wave:, vce(cluster provcd) nolog
local nn=e(N)
local cc=e(N_clust)
margins, dydx(edu) over(gender) predict(mu fixedonly)
matrix MB=r(b)
matrix MV=r(V)
forvalues j=1/2 {
    if `j'==1 local lbl "female_education_AME"
    if `j'==2 local lbl "male_education_AME"
    local b=MB[1,`j']
    local s=sqrt(MV[`j',`j'])
    local pp=2*normal(-abs(`b'/`s'))
    post out ("G3_gender") ("`lbl'") (`b') (`s') (`pp') (`b'-invnormal(.975)*`s') (`b'+invnormal(.975)*`s') (`nn') (`cc')
}
local d=MB[1,2]-MB[1,1]
local s=sqrt(MV[1,1]+MV[2,2]-2*MV[1,2])
local pp=2*normal(-abs(`d'/`s'))
post out ("G3_gender") ("male_minus_female") (`d') (`s') (`pp') (`d'-invnormal(.975)*`s') (`d'+invnormal(.975)*`s') (`nn') (`cc')
postclose out

use "$OUTPUT/data/gender_heterogeneity.dta", clear
export delimited using "$OUTPUT/tables/gender_heterogeneity.csv", replace
list, noobs
display "GENDER_HETEROGENEITY_COMPLETE"
log close

* Estimate age-group heterogeneity.
version 17.0
clear all
set more off
set linesize 255
set seed 20260914

* Package paths are defined by the master do-file.
capture log close _all
log using "$OUTPUT/logs/07_age_group_heterogeneity.log", text replace

postfile out str24 model str40 statistic double estimate se p lower upper long N int clusters using "$OUTPUT/data/age_group_heterogeneity.dta", replace
use "$OUTPUT/data/analysis_primary.dta", clear
isid pid year
gen byte age_main=cond(inrange(age,16,39),1,cond(inrange(age,40,59),2,3))
assert inlist(age_main,1,2,3)

global X "i.plants c.age_c c.age_c2 i.gender i.marriage c.ln_income i.health3 i.sportsArea"
melogit exercise c.edu##i.age_main $X i.provcd i.year || cid_wave:, vce(cluster provcd) nolog
local nn=e(N)
local cc=e(N_clust)
margins, dydx(edu) over(age_main) predict(mu fixedonly)
matrix MB=r(b)
matrix MV=r(V)
forvalues j=1/3 {
    if `j'==1 local lbl "age_16_39_education_AME"
    if `j'==2 local lbl "age_40_59_education_AME"
    if `j'==3 local lbl "age_60_plus_education_AME"
    local b=MB[1,`j']
    local s=sqrt(MV[`j',`j'])
    local pp=2*normal(-abs(`b'/`s'))
    post out ("age_primary") ("`lbl'") (`b') (`s') (`pp') (`b'-invnormal(.975)*`s') (`b'+invnormal(.975)*`s') (`nn') (`cc')
}
matrix RR=(-1,1,0 \ -1,0,1)
matrix DD=RR*MB'
matrix WW=RR*MV*RR'
matrix QQ=DD'*syminv(WW)*DD
scalar wald=QQ[1,1]
scalar overall_p=chi2tail(2,wald)
post out ("age_primary") ("overall_probability_AME_test") (wald) (.) (overall_p) (.) (.) (`nn') (`cc')

local d=MB[1,3]-MB[1,2]
local s=sqrt(MV[2,2]+MV[3,3]-2*MV[2,3])
local pp=2*normal(-abs(`d'/`s'))
post out ("age_primary") ("age_60_plus_minus_40_59") (`d') (`s') (`pp') (`d'-invnormal(.975)*`s') (`d'+invnormal(.975)*`s') (`nn') (`cc')
postclose out

use "$OUTPUT/data/age_group_heterogeneity.dta", clear
export delimited using "$OUTPUT/tables/age_group_heterogeneity.csv", replace
list, noobs
display "AGE_GROUP_HETEROGENEITY_COMPLETE"
log close

* Export the tables and verification results.
version 17.0
clear all
set more off
capture log close _all
log using "$OUTPUT/logs/99_finalize_outputs.log", text replace

* Table 1. Analytical sample construction.
use "$ROOT/clean data.dta", clear
quietly summarize initial_eligible_N, meanonly
local n_initial=r(mean)
quietly count
local n_rural=r(N)
quietly count if sample_current_ricewheat==1
local n_ricewheat=r(N)
quietly count if sample_primary==1
local n_primary=r(N)
postfile t1 str64 step long N using "$OUTPUT/data/Table1_sample_construction.dta", replace
post t1 ("Initial eligible observations") (`n_initial')
post t1 ("Restricted to rural residents") (`n_rural')
post t1 ("Restricted to current rice-wheat comparison sample") (`n_ricewheat')
post t1 ("Final analytical sample") (`n_primary')
postclose t1
use "$OUTPUT/data/Table1_sample_construction.dta", clear
export delimited using "$TABLES/Table1_sample_construction.csv", replace

* Table 2. Descriptive statistics on the frozen primary sample.
use "$OUTPUT/data/analysis_primary.dta", clear
postfile t2 str80 manuscript_name str32 variable long N double mean sd min max using "$OUTPUT/data/Table2_descriptive_statistics.dta", replace
local vars "exercise edu plants rice10 ln_gdp_hist urban2000_10 age gender marriage ln_income health3 sportsArea wordtest mathtest"
local names `""Previous-week physical exercise participation" "Educational attainment" "Current household cultivation" "Historical rice share" "Historical economic condition" "Historical urbanisation" "Age" "Sex" "Marital status" "Household income" "Self-rated health" "Community sports facility" "Vocabulary test score" "Mathematics test score""'
local k=0
foreach v of local vars {
    local ++k
    local nm: word `k' of `names'
    quietly summarize `v'
    post t2 ("`nm'") ("`v'") (r(N)) (r(mean)) (r(sd)) (r(min)) (r(max))
}
postclose t2
use "$OUTPUT/data/Table2_descriptive_statistics.dta", clear
export delimited using "$TABLES/Table2_descriptive_statistics.csv", replace

* Table 3. Baseline average marginal effects.
use "$OUTPUT/data/main_model_results.dta", clear
keep if model=="B1_baseline" & scale=="AME_fixed" & inlist(term,"edu","1.plants")
keep term estimate se lower upper p N clusters
gen str48 result=cond(term=="edu","Educational attainment","Current household cultivation (wheat vs rice)")
order result term estimate se lower upper p N clusters
export delimited using "$TABLES/Table3_baseline.csv", replace

* Table 4. Historical-context progression plus interaction diagnostics.
use "$OUTPUT/data/main_model_results.dta", clear
keep if inlist(model,"H0_context","H1_context","H2_context") & scale=="AME" & inlist(term,"edu","rice10","1.plants")
keep model term estimate se lower upper p N clusters
export delimited using "$TABLES/Table4_historical_context.csv", replace

* Fairlie bootstrap summary and Table 5.
use "$OUTPUT/data/fairlie_bootstrap_draws.dta", clear
keep if rc==0 & !missing(estimate)
levelsof term, local(fairlie_terms)
postfile fci str32 term double lower upper using "$OUTPUT/data/fairlie_bootstrap_ci.dta", replace
foreach v of local fairlie_terms {
    preserve
    quietly keep if term=="`v'"
    sort estimate

    * Apply the original linear percentile rule, using one-based rank 1+(N-1)*p.
    local lower_rank = 1+(_N-1)*.025
    local upper_rank = 1+(_N-1)*.975
    local lo = floor(`lower_rank')
    local hi = floor(`upper_rank')
    local lower = estimate[`lo'] + (`lower_rank'-`lo')*(estimate[ceil(`lower_rank')]-estimate[`lo'])
    local upper = estimate[`hi'] + (`upper_rank'-`hi')*(estimate[ceil(`upper_rank')]-estimate[`hi'])
    post fci ("`v'") (`lower') (`upper')
    restore
}
postclose fci
collapse (count) successful=draw (sd) bootstrap_se=estimate, by(term)
merge 1:1 term using "$OUTPUT/data/fairlie_bootstrap_ci.dta", assert(match) nogen
save "$OUTPUT/data/fairlie_bootstrap_summary.dta", replace
export delimited using "$TABLES/fairlie_bootstrap_summary.csv", replace
rename lower bootstrap_lower
rename upper bootstrap_upper
tempfile fairboot
save `fairboot'
use "$OUTPUT/data/fairlie_point.dta", clear
keep if model=="F2"
merge 1:1 term using `fairboot', nogen keep(master match)
order term estimate share_raw_gap bootstrap_se bootstrap_lower bootstrap_upper N N_south N_north reps successful
export delimited using "$TABLES/Table5_fairlie.csv", replace
quietly summarize bootstrap_lower if term=="plants", meanonly
local fairlie_plants_lower=r(mean)

* Table 6. Prespecified robustness checks reported in the manuscript.
use "$OUTPUT/data/robustness_results.dta", clear
keep if (inlist(robustness_variant_id,"wave_2010","wave_2014","allrural_cropstatus","probit","unwinsorized_income") & inlist(term,"AME_edu","AME_edu_RE_marginal")) | (substr(robustness_variant_id,1,10)=="leaveout_p" & term=="AME_edu_RE_marginal")
keep robustness_variant_id model term estimate se p N clusters status note
export delimited using "$TABLES/Table6_robustness.csv", replace

* PSM balance summaries used in Table 7 and the supplement.
use "$OUTPUT/data/psm_balance.dta", clear
keep if stage=="after"
gen double abs_smd=abs(smd)
quietly summarize abs_smd, detail
local psm_mean_smd=r(mean)
local psm_median_smd=r(p50)
local psm_max_smd=r(max)
quietly count if abs_smd>10
local psm_over10=r(N)
gsort -abs_smd
local psm_max_var=variable[1]
export delimited using "$TABLES/PSM_postmatch_balance.csv", replace

* Table 7. PSM and IV-Probit.
postfile t7 str16 analysis str48 statistic double estimate se lower upper p str120 diagnostic using "$OUTPUT/data/Table7_psm_iv.dta", replace
use "$OUTPUT/data/supplementary_results.dta", clear
quietly summarize estimate if model=="S1_PSM" & scale=="ATET", meanonly
local psm_att=r(mean)
quietly summarize se if model=="S1_PSM" & scale=="ATET", meanonly
local psm_se=r(mean)
quietly summarize lower if model=="S1_PSM" & scale=="ATET", meanonly
local psm_lo=r(mean)
quietly summarize upper if model=="S1_PSM" & scale=="ATET", meanonly
local psm_hi=r(mean)
quietly summarize p if model=="S1_PSM" & scale=="ATET", meanonly
local psm_p=r(mean)
post t7 ("PSM") ("ATET") (`psm_att') (`psm_se') (`psm_lo') (`psm_hi') (`psm_p') ("Mean abs SMD=`psm_mean_smd'; median=`psm_median_smd'; max=`psm_max_smd' (`psm_max_var'); >10%=`psm_over10'")

quietly summarize estimate if model=="S2_IV_firststage" & term=="loo_edu", meanonly
local iv_b=r(mean)
quietly summarize p if model=="S2_IV_firststage" & term=="loo_edu", meanonly
local iv_bp=r(mean)
quietly summarize estimate if model=="S2_IV_probit" & scale=="AME" & term=="edu", meanonly
local iv_ame=r(mean)
quietly summarize se if model=="S2_IV_probit" & scale=="AME" & term=="edu", meanonly
local iv_se=r(mean)
quietly summarize lower if model=="S2_IV_probit" & scale=="AME" & term=="edu", meanonly
local iv_lo=r(mean)
quietly summarize upper if model=="S2_IV_probit" & scale=="AME" & term=="edu", meanonly
local iv_hi=r(mean)
quietly summarize p if model=="S2_IV_probit" & scale=="AME" & term=="edu", meanonly
local iv_p=r(mean)
use "$OUTPUT/data/supplementary_diagnostics.dta", clear
quietly summarize value if model=="S2_IV" & statistic=="firststage_cluster_F", meanonly
local iv_f=r(mean)
quietly summarize value if model=="S2_IV" & statistic=="firststage_partial_R2", meanonly
local iv_r2=r(mean)
post t7 ("IV-Probit") ("First-stage IV coefficient") (`iv_b') (.) (.) (.) (`iv_bp') ("F=`iv_f'; partial R2=`iv_r2'")
post t7 ("IV-Probit") ("Education AME") (`iv_ame') (`iv_se') (`iv_lo') (`iv_hi') (`iv_p') ("")
postclose t7
use "$OUTPUT/data/Table7_psm_iv.dta", clear
export delimited using "$TABLES/Table7_psm_iv.csv", replace

* Table 8. KHB and two-wave lagged analysis.
use "$OUTPUT/data/supplementary_results.dta", clear
keep if inlist(model,"S3_KHB","S3_KHB_disentangle","S4_lag") & (model!="S4_lag" | scale=="AME")
keep model scale term estimate se lower upper p N clusters status note
export delimited using "$TABLES/Table8_khb_lagged.csv", replace

* Table 9. Gender and age-group heterogeneity.
use "$OUTPUT/data/gender_heterogeneity.dta", clear
gen str16 dimension="Gender"
rename statistic result
append using "$OUTPUT/data/age_group_heterogeneity.dta"
replace dimension="Age" if missing(dimension)
capture confirm variable statistic
if !_rc replace result=statistic if result==""
keep dimension model result estimate se lower upper p N clusters
export delimited using "$TABLES/Table9_heterogeneity.csv", replace

* FINAL RESULT VERIFICATION.
capture program drop addcheck
program define addcheck
    args label expected actual tolerance
    local difference=`actual'-`expected'
    local status=cond(abs(`difference')<=`tolerance',"PASS","FAIL")
    post cw ("`label'") (`expected') (`actual') (`difference') (`tolerance') ("`status'")
end

postfile cw str64 result double manuscript_value replicated_value difference tolerance str8 status using "$OUTPUT/data/result_crosswalk.dta", replace
addcheck "Final N" 15165 `n_primary' 0

use "$OUTPUT/data/main_model_results.dta", clear
quietly summarize estimate if model=="B1_baseline" & scale=="AME_fixed" & term=="edu", meanonly
local baseline_edu=r(mean)
quietly summarize estimate if model=="B1_baseline" & scale=="AME_fixed" & term=="1.plants", meanonly
local baseline_plants=r(mean)
quietly summarize estimate if model=="H2_context" & scale=="AME" & term=="rice10", meanonly
local h2_rice=r(mean)
quietly summarize p if model=="H0_context" & scale=="AME" & term=="rice10", meanonly
local h0_rice_p=r(mean)
quietly summarize p if model=="H3_manuscript_coding" & scale=="Wald" & term=="education_x_rice10", meanonly
local manuscript_interaction_p=r(mean)
quietly summarize p if model=="H3_manuscript_coding" & scale=="AME_difference" & term=="P75_minus_P25", meanonly
local manuscript_p75p25_p=r(mean)

* Export the manuscript-era H3 tests alongside the harmonized-health rerun.
keep if (model=="H0_context" & scale=="AME" & term=="rice10") | ///
    (model=="H3_interaction" & inlist(term,"exercise:c.edu_c#c.rice10","P75_minus_P25")) | ///
    model=="H3_manuscript_coding"
keep model scale term estimate se p N clusters
export delimited using "$TABLES/historical_context_model_checks.csv", replace

addcheck "Education AME" .045273 `baseline_edu' .0000005
addcheck "Cultivation AME" -.015222 `baseline_plants' .0000005
addcheck "Historical rice AME H2" -.007304 `h2_rice' .0000005

use "$OUTPUT/data/fairlie_point.dta", clear
quietly summarize share_raw_gap if model=="F2" & term=="expl", meanonly
local fairlie_share=r(mean)
addcheck "Fairlie explained share" 92.072 `fairlie_share' .0005

addcheck "PSM ATET" .085199 `psm_att' .0000005
addcheck "PSM mean absolute SMD" 2.594 `psm_mean_smd' .0005
addcheck "PSM maximum absolute SMD" 12.156 `psm_max_smd' .0005
addcheck "IV first-stage F" 284.743 `iv_f' .0005
addcheck "IV AME" .077790 `iv_ame' .0000005

use "$OUTPUT/data/supplementary_results.dta", clear
quietly summarize estimate if model=="S3_KHB" & term=="edu:Reduced", meanonly
local khb_reduced=r(mean)
quietly summarize estimate if model=="S3_KHB" & term=="edu:Full", meanonly
local khb_full=r(mean)
quietly summarize estimate if model=="S3_KHB" & term=="edu:Diff", meanonly
local khb_diff=r(mean)
local khb_share=100*`khb_diff'/`khb_reduced'
quietly summarize estimate if model=="S4_lag" & scale=="AME" & term=="edu2010", meanonly
local lag_edu=r(mean)
addcheck "KHB Full" .092987 `khb_full' .0000005
addcheck "KHB share" 53.706 `khb_share' .0005
addcheck "Lagged education AME" .035893 `lag_edu' .0000005

use "$OUTPUT/data/gender_heterogeneity.dta", clear
quietly summarize estimate if statistic=="female_education_AME", meanonly
local female_ame=r(mean)
quietly summarize estimate if statistic=="male_education_AME", meanonly
local male_ame=r(mean)
addcheck "Female AME" .035337 `female_ame' .0000005
addcheck "Male AME" .055097 `male_ame' .0000005

use "$OUTPUT/data/age_group_heterogeneity.dta", clear
quietly summarize estimate if statistic=="age_16_39_education_AME", meanonly
local age1=r(mean)
quietly summarize estimate if statistic=="age_40_59_education_AME", meanonly
local age2=r(mean)
quietly summarize estimate if statistic=="age_60_plus_education_AME", meanonly
local age3=r(mean)
addcheck "Age 16-39 AME" .051144 `age1' .0000005
addcheck "Age 40-59 AME" .035575 `age2' .0000005
addcheck "Age 60+ AME" .066945 `age3' .0000005
addcheck "Historical rice H0 p in Table 4" .339 `h0_rice_p' .0005
addcheck "Current cultivation Fairlie CI lower in Table 5" -.061 `fairlie_plants_lower' .0005
addcheck "Education x historical rice p (manuscript-era coding)" .585 `manuscript_interaction_p' .0005
addcheck "P75-P25 education AME difference p (manuscript-era coding)" .903 `manuscript_p75p25_p' .0005
postclose cw

use "$OUTPUT/data/result_crosswalk.dta", clear
export delimited using "$TABLES/manuscript_verification.csv", replace
count if status=="FAIL"
local failures=r(N)
display "FINAL_RESULT_VERIFICATION_FAILURES=`failures'"
display "FINALIZE_OUTPUTS_COMPLETE"
log close

capture log close _all
log using "$LOGS/run_replication.log", text append name(master)
display "FINAL_REPLICATION_COMPLETE"
log close master
exit
