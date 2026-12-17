# HSSC Revision 2 replication materials

This folder supports the revised manuscript *Historical Agricultural Context and Human
Capital: North–South Differences in Physical Exercise Participation among Rural Chinese
Residents*.

The public materials include the Stata analysis code, software dependencies, variable
documentation, province-level historical inputs and aggregate results for Tables 1–9.
The analysis uses the China Family Panel Studies (CFPS) 2010 and 2014 waves. The
primary sample contains 15,165 person-wave observations.

## Data access and execution

Apply for CFPS access through the official [CFPS data portal](https://www.isss.pku.edu.cn/cfps/sjzx/gksj/).
The [CFPS Data User Agreement](https://www.isss.pku.edu.cn/cfps/en/data/DataUserAgreement/1201867cfps1382470.htm)
governs access to and redistribution of survey data. The CFPS-derived analytical file
and respondent-level intermediates are excluded from this repository.

The Stata workflow starts at the processed analysis input. If you have an authorized
local copy of the analytical file referred to in the manuscript as
`HSSC_analysis_data_final.dta`, copy it beside `run_replication.do` and name that copy
`clean data.dta`. Start Stata 17 or later, change to this folder and run:

```stata
do "run_replication.do"
```

The required Stata extensions are bundled in `vendor/`. Generated tables go to
`output/tables/`. Local logs, estimates and intermediate datasets go to their
respective `output/` subdirectories.

## Verification

See the [table crosswalk](documentation/manuscript_table_crosswalk.csv), the
[variable dictionary](documentation/variable_dictionary.csv), the
[historical input notes](documentation/historical_source_metadata.md) and
[verification notes](documentation/verification.md). The archived-coding H3 tests
and the harmonized-health results are both reported in
`output/tables/historical_context_model_checks.csv`. The H0 historical rice p-value
is the one remaining displayed-precision discrepancy documented in the verification
notes and `output/tables/manuscript_verification.csv`.
