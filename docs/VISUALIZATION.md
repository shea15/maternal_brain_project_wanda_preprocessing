# Figure and table specifications

Every figure is written as a PNG to the project's `output/` folder. Figures use no gridlines. Legends sit below the plot area. Y-axis limits are set from the data extent, including confidence-interval ends, so that no error bar is clipped.

## 1. Figures

### Figure 1: per-session thickness, one line per ROI

- File: `roi_thickness_by_session_lineplot.png`
- Data: `roi_mean_thickness_per_session.csv` (bilateral values, sessions 01 to 27).
- Type: line plot with markers, x = session number, y = mean thickness (mm), one line per ROI.
- A dashed vertical line after session 05 separates sessions with visual QC from sessions with automated checks only. A note above the line states this.
- Produced by: Python 3.12, matplotlib 3.10.0, `Agg` backend, 150 dpi, 11 × 5.5 inch.

### Figure 2: time-group means, one line per ROI

- File: `roi_thickness_by_time_group_lineplot.png`
- Data: `roi_mean_thickness_by_group.csv`.
- Type: line plot with markers, x = time group, y = bilateral mean (mm).
- x tick labels show the group and its session count (n).
- The legend sits below the axes in four columns. A footnote gives the QC difference between groups.
- Produced by: Python, matplotlib, 150 dpi, 10 × 6 inch.

### Figure 3: period model (no covariates)

- File: `mixed_model_period_nocov_plot.png`
- Data: `roi_mean_thickness_per_session.csv` (refit inside the script) and `mixed_model_period_nocov_effects.csv` (for significance).
- Type: 2 × 2 base-R panels, one ROI per panel. Each panel shows:
  - grey session points, jittered horizontally (`set.seed(1)`)
  - model means with 95% CIs (filled circles and vertical segments)
  - `*` above a trimester mean if Holm p < 0.05 across the 12 trimester contrasts
  - `+` above a trimester mean if the uncorrected p < 0.05 but Holm p ≥ 0.05
- Fitted means: `mixed_model_period_nocov_fitted_means.csv`.
- Produced by: `code/R/plot_period_nocov.R`, R 4.5.0, `nlme`.

### Figure 4: postpartum model (no covariates, six blocks)

- File: `mixed_model_postpartum_nocov_plot.png`
- Data: same per-session table, and `mixed_model_postpartum_effects.csv` (model B).
- Type: 2 × 2 base-R panels with six blocks (Pre, T1, T2, T3, Post5, Post6).
- A dashed vertical line separates pregnancy from postpartum. A dotted horizontal line marks the pre-conception model mean.
- Each panel's subtitle gives the recovery estimate for Post5 where the T3 drop is significant, otherwise "not interpretable".
- Asterisks use Holm correction across the four ROIs within each contrast. This differs from Figure 3, which corrects across 12 trimester contrasts. The two figures' asterisks are therefore not directly comparable.
- Fitted means: `mixed_model_postpartum_nocov_fitted_means.csv`.
- Produced by: `code/R/plot_postpartum_nocov.R`.

### Figure 5: maximum percent decrease during pregnancy

- File: `max_pct_decrease_pregnancy_bar.png`
- Data: `max_pct_decrease_pregnancy_vs_preconception.csv`.
- Type: grouped bars per ROI. The dark bar is the model-based maximum decrease with 95% CI. The light bar is the largest single-session decrease, with the session labelled under the bar.
- The model bar's label shows the trimester of the maximum. An asterisk marks Holm p < 0.05 (12 trimester contrasts).
- Y-axis: from the lowest CI end minus 1.4 to the highest CI end plus 1.0. This was changed after the first version clipped the error bars.
- Produced by: Python, matplotlib.

### Figure 6: postpartum recovery

- File: `postpartum_recovery_percent_bar.png`
- Data: `mixed_model_postpartum_effects.csv` (model B for panel A; models A and B for panel B), and the pre-conception mean from `roi_mean_thickness_per_session.csv`.
- Type: two panels.
  - Panel A: postpartum (Post5 and Post6) vs pre-conception, as % of the pre-conception mean, with 95% CI and value labels.
  - Panel B: recovery of the pregnancy drop (%). Bars appear only where the T3 drop is significant (uncorrected p < 0.05). Other ROIs are marked "n.i.". A dashed line marks 100% (pre-conception level).
- Y-axis panel B: −110 to 160. The range was chosen so the wide CIs (for example −87% to 129%) are visible.
- Produced by: Python, matplotlib.

### Figure 7: effect sizes

- Report: `effect_sizes_postpartum_report.md` (table), with `effect_sizes_postpartum.csv`.
- Produced by: `code/R/effect_sizes_postpartum.R`.

## 2. Tables

| Table | File | Produced by |
|---|---|---|
| Period model with covariates, beta table | `beta_table_period_model_with_covariates.md/.csv` | Python (inline; see gaps) |
| Period model, no covariates, beta table | `beta_table_period_model_no_covariates.md/.csv` | Python (inline) |
| Postpartum model with covariates, beta table | `beta_table_postpartum_model_with_covariates.md/.csv` | Python (inline) |
| Postpartum model, no covariates, beta table | `beta_table_postpartum_model_no_covariates.md/.csv` | Python (inline) |
| Maximum percent decrease | `max_pct_decrease_pregnancy_vs_preconception.md/.csv` | Python (inline) |
| Postpartum recovery | `postpartum_recovery_percent.md/.csv` | Python (inline) |
| Time-group means | `roi_mean_thickness_by_group.csv` | awk (inline) |

Beta tables list the intercept (Pre mean) only where the model output includes it. The postpartum models do not save the intercept, so it is not shown.

## 3. Known gaps

The Python and awk steps above were run inline. They are documented here by their logic and are not saved as files in `code/`. Saving them as scripts is the first thing to do before the repository is used for reproduction.
