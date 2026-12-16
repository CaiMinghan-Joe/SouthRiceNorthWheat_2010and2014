****************************************************
* HSSC REVISION 1 MANUSCRIPT REPLICATION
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
    di as error "clean data.dta was not found. Run from the extracted package folder."
    di as error "See README.md for CFPS data-access and redistribution restrictions."
    exit 601
}

capture mkdir "$OUTPUT"
capture mkdir "$TABLES"
capture mkdir "$LOGS"
capture mkdir "$OUTPUT/data"
capture mkdir "$ESTIMATES"
log using "$LOGS/run_replication.log", text replace name(master)

* 1. Load the exact third-party commands used for the frozen results.
* The supplied Mata library is indexed from the same directory.
* No package installation, system configuration change or network access is required.
adopath ++ "$ROOT/vendor/ado"
mata: mata mlib index
foreach cmd in fairlie khb psmatch2 {
    capture which `cmd'
    if _rc {
        di as error "Required command `cmd' is missing from the package. Extract the entire ZIP."
        log close master
        exit 199
    }
}

* 2. Prepare all frozen analysis views from the single submitted DTA.
do "$ROOT/code/00_prepare_analysis_files.do"

* 3. Table 2, baseline, historical-context models and interaction checks.
do "$ROOT/code/02_main_models.do"

* 4. Fairlie South-minus-North decomposition and frozen bootstrap.
do "$ROOT/code/03_fairlie.do"

* 5. Prespecified robustness checks and province bootstrap.
do "$ROOT/code/04_robustness.do"

* 6. PSM, IV-Probit, KHB and two-wave lagged analysis.
do "$ROOT/code/05_supplementary.do"

* 7. Gender and age-group heterogeneity.
do "$ROOT/code/06_gender_heterogeneity.do"
do "$ROOT/code/07_age_group_heterogeneity.do"

* 8. Export Tables 1-9 and compare selected estimates with the frozen manuscript.
do "$ROOT/code/99_finalize_outputs.do"

capture log close _all
log using "$LOGS/run_replication.log", text append name(master)
display "FINAL_REPLICATION_COMPLETE"
log close master
exit
