* Estimate IV-Probit models.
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
