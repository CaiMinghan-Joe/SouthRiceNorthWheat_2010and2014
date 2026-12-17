* Run propensity-score matching.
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
