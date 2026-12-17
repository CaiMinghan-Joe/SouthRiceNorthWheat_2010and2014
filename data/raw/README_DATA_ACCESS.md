# CFPS data access and HSSC supplementary materials

The cleaned analytical dataset used in the study contains individual-level
records derived from the China Family Panel Studies (CFPS). The
[CFPS Data User Agreement](https://www.isss.pku.edu.cn/cfps/en/data/DataUserAgreement/1201867cfps1382470.htm)
restricts the redistribution of original or modified CFPS microdata through
GitHub and other unauthorized third-party platforms. The former
`data/raw/SouthRiceNorthWheat_2010and2014.dta` file was removed from this
repository because it contained such records.

## Supplementary materials for the revised manuscript

The [HSSC supplementary materials](../../hssc_Supplementary%20Materials/README.md)
contain the Stata replication code, variable documentation, aggregate result
tables, and public province-level historical indicators. The public folder
does not contain individual-level CFPS data.

The cleaned analytical dataset was submitted separately through the HSSC
submission system as supplementary material for the manuscript. Access to
that dataset remains subject to the CFPS Data User Agreement.

## Authorized local replication

Obtain access to the underlying survey data through the
[official CFPS data platform](https://cfpsdata.pku.edu.cn/#/home). With
authorized access to the processed analysis file, place a local copy named
`clean data.dta` next to `run_replication.do` in the HSSC supplementary materials
folder. Keep CFPS microdata and their derivatives local and use them in
accordance with the CFPS Data User Agreement.

For the older Revision 1 workflow, follow the
[Revision 1 data instructions](../../Revision_1/data/README_DATA_RESTRICTIONS.md)
and place the authorized analysis file locally at
`Revision_1/data/HSSC_analysis_data_final.dta`.
