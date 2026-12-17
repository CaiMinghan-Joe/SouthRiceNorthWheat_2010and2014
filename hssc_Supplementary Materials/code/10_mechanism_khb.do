* Examine the cognitive mechanism using KHB.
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
