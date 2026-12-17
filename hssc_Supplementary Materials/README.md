# HSSC supplementary materials

The cleaned analytical dataset contains individual-level records derived from
the China Family Panel Studies (CFPS). The
[CFPS Data User Agreement](https://www.isss.pku.edu.cn/cfps/en/data/DataUserAgreement/1201867cfps1382470.htm)
restricts redistribution of original or modified CFPS microdata through GitHub
and other unauthorized third-party platforms. The dataset was submitted
separately through the HSSC submission system as supplementary material for
the manuscript.

For authorized local replication, name your processed analysis file
`clean data.dta` and place it next to [`run_replication.do`](run_replication.do).
Set that folder as the working directory in Stata 17 or later and run:

```stata
do "run_replication.do"
```

The entry point runs the numbered do-files in [`code/`](code/) in order. These
files separate sample preparation and descriptive statistics, baseline models,
historical-context and heterogeneity analyses, Fairlie decomposition, robustness
checks, propensity-score matching, IV-Probit, KHB mechanism tests, lagged
analysis, and results export.

On the first run, the do-file downloads the tested Stata extensions from a
fixed GitHub revision. It reads the data locally and writes the results to
`output/tables/`.
