* Summarize the analytical sample.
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

