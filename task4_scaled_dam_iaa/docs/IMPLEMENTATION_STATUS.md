# Implementation status

Implemented:

- confirmed scale-block metadata;
- structural validation of all 450-by-70 histories;
- first-sentinel truncation audit;
- response/time-length consistency checks;
- per-history and grouped CSV QC exports;
- public-data-free synthetic self-test.
- Task 2-derived interpolation, cumulative response envelopes, and v4.2
  response-specific onset masking, with explicit finite-sentinel exclusion;
- separate raw-prefix and screened-domain usability reporting.
- native-history preparation that preserves ordinary finite early endings and
  carries only explicit failure sentinels to the 20 s analysis boundary;
- a combined 750-record, four-scale data set with 18 predictors (14 material
  variables, water level, running PGA, scale, and elapsed time), 70 positive
  nondecreasing response envelopes, and response-specific admissibility masks;
- ten multi-output FMRVR models, one per monitoring point, each jointly
  predicting the seven local response quantities;
- matched fixed-split development checks with random forest, approximate
  Gaussian SVR, and plain ELM;
- a single prediction wrapper that executes all ten FMRVR point models and
  returns the 70 outputs in point-major order;
- a final-results figure generator for repeated validation, response and point
  summaries with outer-split standard-deviation bars, the 70-output map,
  scale audit, and all-70 observed-versus-
  predicted panel.

Validated production finding:

- Across ten record-level, scale-stratified outer splits, the revised
  multi-output FMRVR system gives mean R2 = 0.8997 +/- 0.0028 across the 67
  nonconstant outputs. Mean median R2 is 0.8988; on average, about 61 outputs
  exceed R2 = 0.8 and 32 exceed 0.9. Mean nRMSE and nMAE are 0.0518 and 0.0344.
- Training the ten point models takes 76.9 s on average. Direct evaluation of
  one 100-row record takes a median 28.1 ms; a 150-record batch takes 2.17 s,
  or 14.5 ms per record.
- The matched split-1 stage--scale quadratic baseline, single-output FMRVR,
  original 17-predictor point-wise FMRVR, and revised time-aware FMRVR obtain
  mean R2 values of 0.815, 0.882, 0.882, and 0.901, respectively.

Scope retained for future extensions:

- matched RF, SVR, plain ELM, or Task 2 ELM-IGWO comparisons if a future study
  is intended to rank algorithms under the final 18-predictor contract.

Leave-one-scale-out checks are complete. Their normalized median R2 values are
0.574, 0.813, 0.727, and 0.616 at scale factors 0.25, 0.50, 1.00, and 1.50.
Boundary transfer remains unreliable, so the manuscript limits its main claim
to unseen realizations at represented scales and does not use unmatched
comparator pilots to establish superiority.

Rejected global-peak, response-family, and other development pilots remain
separate from production evidence.

A development-only difficult-point study also tested `asinh` and untransformed
targets, scale normalization, and 120 instead of 80 centers at P3, P7, and
P10. P3 improved modestly with `asinh`, but the implied aggregate gain was only
about 0.002--0.003; the P7 and P10 alternatives were negligible or traded a
small nRMSE reduction against lower R2. The uniform 80-center log-transform
specification was therefore retained for methodological consistency.
