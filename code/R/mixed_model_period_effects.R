suppressPackageStartupMessages(library(nlme))

O <- "/path/to/project/output"
f <- "/path/to/ds005299/participants.tsv"

# ---- metadata (file has CRLF line endings; strip the carriage returns first)
lines <- sub("\r$", "", readLines(f, warn = FALSE))
p <- read.delim(text = paste(lines, collapse = "\n"), stringsAsFactors = FALSE,
                check.names = FALSE, na.strings = "n/a")
p$date <- as.Date(p[["scan_date(mm/dd/year)"]], format = "%m/%d/%Y")
map <- c(pre = "Pre", first = "T1", second = "T2", third = "T3")
p$period <- unname(map[p$trimester])          # post-partum sessions -> NA (not modelled)

# ---- cortical thickness (bilateral mean per session)
th <- read.csv(file.path(O, "roi_mean_thickness_per_session.csv"), stringsAsFactors = FALSE)
d <- merge(p[, c("session_id", "date", "period", "poms_total_mood")], th,
           by.x = "session_id", by.y = "session")
d <- d[!is.na(d$period) & !is.na(d$poms_total_mood), ]
d <- d[order(d$date), ]
d$days <- as.numeric(d$date - min(d$date))
d$age  <- 38 + as.numeric(d$date - as.Date("2019-07-12")) / 365.25   # 38 at ses-01
d$period <- factor(d$period, levels = c("Pre", "T1", "T2", "T3"))

rois <- c(IFG_pars_opercularis = "IFG_pars_opercularis_bilateral_mm",
          IFG_pars_triangularis = "IFG_pars_triangularis_bilateral_mm",
          IFG_pars_orbitalis    = "IFG_pars_orbitalis_bilateral_mm",
          angular_gyrus         = "angular_gyrus_bilateral_mm")

res <- list(); ols_res <- list(); phi <- c(); model_used <- c()
for (nm in names(rois)) {
  d$y <- d[[rois[[nm]]]]
  fit <- tryCatch(gls(y ~ period + age + poms_total_mood, data = d,
                      correlation = corCAR1(form = ~ days), method = "REML"),
                  error = function(e) NULL)
  ols <- lm(y ~ period + age + poms_total_mood, data = d)

  if (!is.null(fit)) {
    tt <- summary(fit)$tTable
    beta <- tt[, "Value"]; se <- tt[, "Std.Error"]; dfv <- nrow(d) - length(beta)
    tv <- tt[, "t-value"];  pv <- tt[, "p-value"]
    phi[nm] <- as.numeric(coef(fit$modelStruct$corStruct, unconstrained = FALSE))
    model_used[nm] <- "GLS, continuous AR(1) over scan days"
  } else {
    tt <- summary(ols)$coefficients
    beta <- tt[, 1]; se <- tt[, 2]; dfv <- ols$df.residual
    tv <- tt[, 3];  pv <- tt[, 4]
    phi[nm] <- NA
    model_used[nm] <- "OLS (AR(1) model did not converge)"
  }
  dfv <- rep(dfv, length.out = length(beta))
  res[[nm]] <- data.frame(roi = nm, term = rownames(tt), beta = beta, se = se, df = dfv,
                          t = tv, p = pv, ci_low = beta - qt(0.975, dfv) * se,
                          ci_high = beta + qt(0.975, dfv) * se,
                          model = model_used[nm], stringsAsFactors = FALSE)

  ot <- summary(ols)$coefficients
  ols_res[[nm]] <- data.frame(roi = nm, term = rownames(ot), beta_ols = ot[, 1],
                              p_ols = ot[, 4], stringsAsFactors = FALSE)
}

res <- do.call(rbind, res)
rownames(res) <- NULL
res$term <- sub("^period", "", res$term)
res$term[res$term == "(Intercept)"] <- "intercept (Pre)"
res$term[res$term == "age"] <- "age (per year)"
res$term[res$term == "poms_total_mood"] <- "POMS total mood (per point)"
res$term[res$term %in% c("T1", "T2", "T3")] <- paste0(res$term[res$term %in% c("T1", "T2", "T3")], " vs Pre")

is_period <- grepl(" vs Pre$", res$term)
res$p_holm <- NA
res$p_holm[is_period] <- p.adjust(res$p[is_period], method = "holm")

ols_all <- do.call(rbind, ols_res); rownames(ols_all) <- NULL
ols_all$term <- sub("^period", "", ols_all$term)
ols_all$term[ols_all$term %in% c("T1", "T2", "T3")] <- paste0(ols_all$term[ols_all$term %in% c("T1", "T2", "T3")], " vs Pre")
ols_all$term[ols_all$term == "(Intercept)"] <- "intercept (Pre)"
ols_all$term[ols_all$term == "age"] <- "age (per year)"
ols_all$term[ols_all$term == "poms_total_mood"] <- "POMS total mood (per point)"
res <- merge(res, ols_all, by = c("roi", "term"), all.x = TRUE, sort = FALSE)

write.csv(res, file.path(O, "mixed_model_period_effects.csv"), row.names = FALSE)

fmtp <- function(x) ifelse(is.na(x), "NA", ifelse(x < 0.001, "<0.001", sprintf("%.3f", x)))
fmtn <- function(x) sprintf("%.3f", x)

n_per <- as.data.frame(table(period = d$period))
md <- c(
  "# Mixed-effects model: cortical thickness by pregnancy period",
  "",
  "Participant: sub-01 (Maternal Brain Project pilot). Outcome: bilateral mean cortical thickness (mm) per session, Destrieux labels, FreeSurfer 7.4.1.",
  "",
  "## Sample",
  "",
  paste0("Sessions included: ", nrow(d), " (", paste(d$session_id, collapse = ", "), ")."),
  "Post-partum sessions (ses-20 to ses-27) are not one of the four periods and are excluded from this model.",
  "",
  "| Period | Sessions |",
  "|---|---|",
  paste0("| ", n_per$period, " | ", n_per$Freq, " |"),
  "",
  "## Model",
  "",
  "thickness ~ period + age + POMS total mood, with period as a factor (Pre = reference; T1, T2, T3 each give one beta vs Pre).",
  "Errors follow a continuous-time AR(1) process over scan days (corCAR1), fitted by REML. Sex is constant across sessions and is not modelled. Hormones are not included, as requested.",
  "A single participant cannot support a random subject intercept, so subject is not modelled as a random effect.",
  "",
  paste0("Age and scan day correlation: r = ", fmtn(cor(d$age, d$days)), " (age is almost a linear function of time, so age and period effects are partly confounded)."),
  "",
  "## Period effects vs Pre (beta = change in mm)",
  "",
  "| ROI | Contrast | Beta (mm) | 95% CI | p | p (Holm, 12 tests) |",
  "|---|---|---|---|---|---|"
)
pr <- res[is_period, ]
md <- c(md, paste0("| ", pr$roi, " | ", sub(" vs Pre", "", pr$term), " vs Pre | ",
                   fmtn(pr$beta), " | [", fmtn(pr$ci_low), ", ", fmtn(pr$ci_high), "] | ",
                   fmtp(pr$p), " | ", fmtp(pr$p_holm), " |"))

md <- c(md, "", "## Covariates", "",
        "| ROI | Term | Beta | 95% CI | p |", "|---|---|---|---|---|")
cv <- res[!is_period & !grepl("intercept", res$term), ]
md <- c(md, paste0("| ", cv$roi, " | ", cv$term, " | ", fmtn(cv$beta), " | [",
                   fmtn(cv$ci_low), ", ", fmtn(cv$ci_high), "] | ", fmtp(cv$p), " |"))

md <- c(md, "", "## Sensitivity: ordinary least squares (no autocorrelation term)", "",
        "| ROI | Contrast | OLS beta (mm) | OLS p |", "|---|---|---|---|")
md <- c(md, paste0("| ", pr$roi, " | ", sub(" vs Pre", "", pr$term), " vs Pre | ",
                   fmtn(pr$beta_ols), " | ", fmtp(pr$p_ols), " |"))

md <- c(md, "", "## AR(1) coefficient (phi, per ROI)", "",
        paste0("- ", names(phi), ": ", ifelse(is.na(phi), "not estimated", sprintf("%.3f", phi))), "",
        "## Caveats", "",
        "- One participant: results describe this person's change over time. They do not generalise to a population.",
        "- Sessions 01-05 had visual QC; sessions 06-19 had automated Euler and ventricle checks only. Session 01 kept the sinus in its brainmask.",
        "- Hormones are collinear with pregnancy stage; they were not used, as requested.",
        "- Holm correction is across the 12 period contrasts (4 ROIs x 3 trimesters).")

writeLines(md, file.path(O, "mixed_model_period_report.md"))
cat("n sessions:", nrow(d), "\n")
print(n_per)
print(res[, c("roi", "term", "beta", "ci_low", "ci_high", "p", "p_holm", "beta_ols", "p_ols")], digits = 3)
print(phi)
