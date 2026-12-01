# Statistical analysis specification

## 1. Outcome

The outcome is the bilateral mean cortical thickness (mm) for each ROI and session, from `roi_mean_thickness_per_session.csv`. Four ROIs are analysed separately: IFG pars opercularis, IFG pars triangularis, IFG pars orbitalis, and angular gyrus. Each ROI is modelled on its own, so there are four models per specification.

## 2. Time blocks

| Block | Sessions | Definition |
|---|---|---|
| Pre | ses-01 to ses-04 | `trimester == "pre"` in `participants.tsv` |
| T1 | ses-05 to ses-08 | `trimester == "first"` |
| T2 | ses-09 to ses-14 | `trimester == "second"` |
| T3 | ses-15 to ses-19 | `trimester == "third"` |
| Post5 | ses-20 to ses-25 | post-partum, session number 20 to 25 |
| Post6 | ses-26 to ses-27 | post-partum, session number 26 to 27 |

Post5 and Post6 were defined by session number, as the author specified.

## 3. Covariates

- **Age:** 38 years at ses-01 (supplied by the author). Age at each session is `38 + (scan date − 2019-07-12) / 365.25`.
- **POMS total mood:** the `poms_total_mood` column of `participants.tsv`, used as one covariate.
- **Not used:** sex (constant for one participant), and estradiol, progesterone and luteinizing hormone (missing for many sessions and collinear with pregnancy stage).
- POMS total mood is missing for ses-21, ses-26 and ses-27.

## 4. Models

All models are fitted with `nlme::gls` using `corCAR1(form = ~ days)`, where `days` is the number of days since the first scan, and REML estimation. The correlation parameter was estimated near zero for all four ROIs, so errors are effectively independent. The period scripts fall back to ordinary least squares if a GLS fit fails; the postpartum script has no fallback. The fallback was not triggered in the reported results.

| Model | Formula | Sessions | Notes |
|---|---|---|---|
| Period, no covariates | `y ~ period` (Pre, T1, T2, T3) | 19 | `mixed_model_period_nocov.R` |
| Period, with covariates | `y ~ period + age + POMS` | 19 | `mixed_model_period_effects.R` |
| Postpartum A (with covariates) | `y ~ block + age + POMS` (Pre, T1, T2, T3, Post5) | 24 | Post6 cannot be estimated (POMS missing). `mixed_model_postpartum.R` |
| Postpartum B (no covariates) | `y ~ block` (Pre, T1, T2, T3, Post5, Post6) | 27 | Sensitivity model. `mixed_model_postpartum.R` |

Pre is the reference block in every model. Each T1, T2, T3, Post5 and Post6 coefficient is therefore a difference from Pre.

A set of contrasts is also reported:

- **Post5 vs T3** and **Post6 vs T3:** the change since the last trimester, from the same model.
- **Recovery** (postpartum models only): see section 8.

## 5. Multiple comparisons

Holm correction is applied within families defined as follows:

| Family | Members | Used in |
|---|---|---|
| Trimester contrasts | 12 (4 ROIs × T1, T2, T3 vs Pre) | Period models; beta table with covariates and without; max-decrease asterisks |
| Postpartum contrasts | 4 (one per ROI, for each contrast) | Postpartum models; recovery |

Intercept and covariate rows are not corrected.

Uncorrected p-values are reported alongside corrected ones. A result described as significant is significant after the stated correction. Where no correction is stated, the result is uncorrected.

## 6. Effect sizes

Cohen's d is calculated as

d = β / SD

where β is the contrast in mm and SD is the standard deviation of the bilateral thickness across the sessions in that model's sample (roughly 0.04 to 0.06 mm for this participant). The 95% CI is `d ± t(0.975, df) × SE(β) / SD`, with `df = n − p`. Benchmarks used: 0.2 small, 0.5 medium, 0.8 large (Cohen, 1988).

Because SD is one person's session-to-session variability, these d values describe change relative to her own variability. They are not comparable with between-person effect sizes.

## 7. Percent change from pre-conception

Two definitions are used. They are not interchangeable.

- **Observed reference:** the pre-conception mean is the mean of ses-01 to ses-04 (bilateral), per ROI.
- **Percent of pre-conception (postpartum):** `100 × β(Post vs Pre) / reference`, with the CI scaled the same way.
- **Maximum observed decrease (single session):** `min over pregnancy sessions of 100 × (y_s − reference) / reference`. This picks the lowest single scan, so it is sensitive to noise.
- **Maximum model-based decrease:** `100 × β(trimester vs Pre) / intercept`, taking the most negative trimester. The intercept is the Pre mean from the no-covariate period model. The CI is the β CI divided by the intercept, which treats the intercept as fixed (approximate).

The model-based value is the one to report. The observed value is given for reference.

## 8. Recovery of the pregnancy drop

Recovery is the share of the third-trimester drop that is regained postpartum:

recovery = (T3 − Post) / (T3 − Pre)

In the model's coefficients, with Pre as reference, this is `1 − β(Post) / β(T3)`. The delta-method SE is used for the CI.

Recovery is only interpreted where the T3 drop is significant in the same model (uncorrected p < 0.05). Otherwise it is reported as "not interpretable". In the no-covariate postpartum model, this applies only to the IFG pars opercularis. In the covariate model, it also applies only to the IFG pars opercularis.

When the pregnancy drop is small, recovery values are unstable and can fall outside 0% to 100%.

## 9. Group summaries

- **Per-session bilateral values:** `roi_mean_thickness_per_session.csv`.
- **Time-group means:** unweighted means of the session values within each group. Groups are ses-01 to 04, ses-05 to 08, ses-09 to 14, ses-15 to 19, ses-20 to 25, and ses-26 to 27. The group sizes are 4, 4, 6, 5, 6 and 2. These means are descriptive; they were not used for inference, which uses the session-level models.

## 10. Maximum decrease and recovery interpretation

- Results come from one participant. They describe her own change over time and do not estimate a population effect.
- Sessions 01 to 05 had visual QC (on static renders for several checks). Sessions 06 to 27 had automated checks only.
- Age and scan day are almost perfectly collinear, so the age coefficient and the postpartum block effects cannot be fully separated. This is why the covariate and no-covariate models give different postpartum results.
- Hormones were not modelled. They are collinear with pregnancy stage, and they were missing for many sessions.
- No model includes a random subject effect. The term "mixed-effects" in the author's notes is used loosely: the models are GLS regressions with correlated errors.
