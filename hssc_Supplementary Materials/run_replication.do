* Run all Stata replication steps.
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

* Execute the numbered replication steps in order. Includes share the setup.
include "$ROOT/code/00_prepare_analysis_samples.do"
include "$ROOT/code/01_descriptive_statistics.do"
include "$ROOT/code/02_baseline_regression.do"
include "$ROOT/code/03_historical_context_models.do"
include "$ROOT/code/04_region_income_heterogeneity.do"
include "$ROOT/code/05_historical_rice_interaction.do"
include "$ROOT/code/06_fairlie_decomposition.do"
include "$ROOT/code/07_robustness_checks.do"
include "$ROOT/code/08_propensity_score_matching.do"
include "$ROOT/code/09_iv_probit.do"
include "$ROOT/code/10_mechanism_khb.do"
include "$ROOT/code/11_lagged_analysis.do"
include "$ROOT/code/12_gender_heterogeneity.do"
include "$ROOT/code/13_age_heterogeneity.do"
include "$ROOT/code/99_export_results.do"

capture log close _all
log using "$LOGS/run_replication.log", text append name(master)
display "FINAL_REPLICATION_COMPLETE"
log close master
exit
