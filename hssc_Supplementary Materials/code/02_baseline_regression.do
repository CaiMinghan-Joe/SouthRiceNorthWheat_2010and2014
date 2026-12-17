* Fit baseline regression models.
* Canonical baseline ID baseline-9e91decddf7a.
melogit exercise i.provcd i.year || cid_wave:, vce(cluster provcd) nolog
savecoef B0_null
estat icc
return list
melogit exercise c.edu i.plants $C2 $FE2 || cid_wave:, vce(cluster provcd) nolog
savecoef B1_baseline
estat icc
return list
margins, dydx(edu plants) predict(mu fixedonly)
savemarg B1_baseline AME_fixed

* Population-level logit alternative and historical-context progression.
logit exercise c.edu i.plants $C2 $FE2, vce(cluster provcd) nolog
savecoef B2_logit_FE
margins, dydx(edu plants)
savemarg B2_logit_FE AME
