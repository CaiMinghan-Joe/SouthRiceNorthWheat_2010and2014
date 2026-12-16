# Verification against the finalized Revision 1 manuscript

The updated package uses the same analytical data and harmonized-health main models
as the previous package. The three entries below reproduce the finalized manuscript
at its displayed precision.

| Reported result | Manuscript | Recomputed | Source |
| --- | ---: | ---: | --- |
| Table 5 current cultivation component, lower 95% bootstrap limit | −0.061 | −0.060936734 | Linear percentile of the original 999 successful draws |
| Section 3.5.1 education by historical rice interaction p-value | 0.585 | 0.58477598 | Archived health coding |
| Section 3.5.1 P75–P25 education AME difference p-value | 0.903 | 0.90320039 | Archived health coding |

The earlier run recoded 2010 self-rated health as 1, 2, or 3–5. The harmonized
analysis uses 1–3, 4, or 5 consistently for both survey waves. The archived coding
is rerun for the two H3 tests reported in the manuscript. The harmonized H3 values
remain 0.58021742 and 0.90443194. Both sets are identified by model in
`output/tables/historical_context_model_checks.csv`.

### Remaining discrepancy

The Table 4 and Section 3.5.1 H0 historical rice p-value is reported as 0.339.
The archived harmonized-health run and the package return 0.33847275, which
rounds directly to 0.338 at three decimals. The older wave-specific coding
returns 0.35138273 for H0. The available archived outputs do not establish
the source of the displayed 0.339. H0 retains its computed value and the
same significance interpretation.

### Verification performed

A targeted Stata/MP 18.0 run recreated the two archived tests from the supplied
analysis data and reran the table export using the preserved full bootstrap draws
and other verified model outputs. The Stata implementation matched both bounds
of the archived linear-percentile Fairlie intervals for every component. The
other eight table exports matched the previous package. The 22-item manuscript
crosswalk has 21 matches and the one H0 discrepancy above.

SHA-256 of `clean data.dta`  `84934e495dfe9a5b98dba43dd70fd2e0f2ac65eb29c0cb0983bc4c57bb5a0639`
