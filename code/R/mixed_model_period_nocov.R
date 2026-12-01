suppressPackageStartupMessages(library(nlme))

O <- "/path/to/project/output"
f <- "/path/to/ds005299/participants.tsv"

# ---- metadata (CRLF line endings)
lines <- sub("\r$", "", readLines(f, warn = FALSE))
p <- read.delim(text = paste(lines, collapse = "\n"), stringsAsFactors = FALSE,
                check.names = FALSE, na.strings = "n/a")
p$date <- as.Date(p[["scan_date(mm/dd/year)"]], format = "%m/%d/%Y")
map <- c(pre = "Pre", first = "T1", second = "T2", third = "T3")
p$period <- unname(map[p$trimester])          # post-partum -> NA (not one of the four periods)

# ---- bilateral thickness per session
th <- read.csv(file.path(O, "roi_mean_thickness_per_session.csv"), stringsAsFactors = FALSE)
d <- merge(p[, c("session_id", "date", "period")], th, by.x = "session_id", by.y = "session")
d <- d[!is.na(d$period), ]
d <- d[order(d$date), ]
d$days <- as.numeric(d$date - min(d$date))
d$period <- factor(d$period, levels = c("Pre", "T1", "T2", "T3"))

rois <- c(IFG_pars_opercularis = "IFG_pars_opercularis_bilateral_mm",
          IFG_pars_triangularis = "IFG_pars_triangularis_bilateral_mm",
          IFG_pars_orbitalis    = "IFG_pars_orbitalis_bilateral_mm",
          angular_gyrus         = "angular_gyrus_bilateral_mm")

clean <- function(x) {
  x <- sub("^period", "", x)
  x[x %in% c("T1", "T2", "T3")] <- paste0(x[x %in% c("T1", "T2", "T3")], " vs Pre")
  x[x == "(Intercept)"] <- "intercept (Pre)"
  x
}

res <- list(); phi <- c()
for (nm in names(rois)) {
  d$y <- d[[rois[[nm]]]]
  fit <- tryCatch(gls(y ~ period, data = d,
                      correlation = corCAR1(form = ~ days), method = "REML"),
                  error = function(e) NULL)
  ols <- lm(y ~ period, data = d)
  ot <- summary(ols)$coefficients

  if (!is.null(fit)) {
    tt <- summary(fit)$tTable
    beta <- tt[, "Value"]; se <- tt[, "Std.Error"]; tv <- tt[, "t-value"]; pv <- tt[, "p-value"]
    dfv <- nrow(d) - length(beta)
    phi[nm] <- as.numeric(coef(fit$modelStruct$corStruct, unconstrained = FALSE))
    model <- "GLS, continuous AR(1) over scan days"
  } else {
    beta <- ot[, 1]; se <- ot[, 2]; tv <- ot[, 3]; pv <- ot[, 4]
    dfv <- ols$df.residual; phi[nm] <- NA
    model <- "OLS (AR(1) model did not converge)"
  }
  res[[nm]] <- data.frame(roi = nm, term = clean(rownames(tt <- if (!is.null(fit)) summary(fit)$tTable else ot)),
                          beta = beta, se = se, df = dfv, t = tv, p = pv,
                          ci_low = beta - qt(0.975, dfv) * se,
                          ci_high = beta + qt(0.975, dfv) * se,
                          beta_ols = ot[, 1], p_ols = ot[, 4],
                          model = model, stringsAsFactors = FALSE)
}

res <- do.call(rbind, res); rownames(res) <- NULL
is_period <- grepl(" vs Pre$", res$term)
res$p_holm <- NA
res$p_holm[is_period] <- p.adjust(res$p[is_period], method = "holm")
write.csv(res, file.path(O, "mixed_model_period_nocov_effects.csv"), row.names = FALSE)

fmtp <- function(x) ifelse(is.na(x), "NA", ifelse(x < 0.001, "<0.001", sprintf("%.3f", x)))
fmtn <- function(x) sprintf("%.3f", x)
n_per <- as.data.frame(table(period = d$period))
pr <- res[is_period, ]

md <- c(
  "# Period model without covariates: cortical thickness by pregnancy period",
  "",
  "Participant: sub-01 (Maternal Brain Project pilot). Outcome: bilateral mean cortical thickness (mm) per session, Destrieux labels, FreeSurfer 7.4.1.",
  "",
  "## Sample",
  "",
  paste0("Sessions included: ", nrow(d), " (", paste(d$session_id, collapse = ", "), ")."),
  "Post-partum sessions (ses-20 to ses-27) are not one of the four periods and are excluded.",
  "",
  "| Period | Sessions |", "|---|---|",
  paste0("| ", n_per$period, " | ", n_per$Freq, " |"),
  "",
  "## Model",
  "",
  "thickness ~ period, with period as a factor (Pre = reference; T1, T2, T3 each give one beta vs Pre).",
  "No covariates: age, POMS total mood, sex and hormones are not in the model.",
  "Errors follow a continuous-time AR(1) process over scan days (corCAR1), fitted by REML. A single participant cannot support a random subject intercept, so there is no random subject effect.",
  "",
  "## Period effects vs Pre (beta = change in mm)",
  "",
  "| ROI | Contrast | Beta (mm) | 95% CI | p | p (Holm, 12 tests) |",
  "|---|---|---|---|---|---|"
)
md <- c(md, paste0("| ", pr$roi, " | ", sub(" vs Pre", "", pr$term), " vs Pre | ",
                   fmtn(pr$beta), " | [", fmtn(pr$ci_low), ", ", fmtn(pr$ci_high), "] | ",
                   fmtp(pr$p), " | ", fmtp(pr$p_holm), " |"))
md <- c(md, "", "## Intercepts (Pre-pregnancy mean thickness, mm)", "",
        "| ROI | Intercept | 95% CI | p |", "|---|---|---|---|")
ic <- res[grepl("intercept", res$term), ]
md <- c(md, paste0("| ", ic$roi, " | ", fmtn(ic$beta), " | [", fmtn(ic$ci_low), ", ", fmtn(ic$ci_high), "] | ", fmtp(ic$p), " |"))
md <- c(md, "", "## AR(1) coefficient (phi, per ROI)", "",
        paste0("- ", names(phi), ": ", ifelse(is.na(phi), "not estimated", sprintf("%.4f", phi))), "",
        "## Caveats", "",
        "- One participant: results describe this person's change over time and do not generalise to a population.",
        "- Sessions 01-05 had visual QC; sessions 06-19 had automated Euler and ventricle checks only. Session 01 kept the sinus in its brainmask.",
        "- Holm correction is across the 12 period contrasts (4 ROIs x 3 trimesters).")
writeLines(md, file.path(O, "mixed_model_period_nocov_report.md"))

cat("n sessions:", nrow(d), "\n"); print(n_per)
print(res[, c("roi", "term", "beta", "ci_low", "ci_high", "p", "p_holm")], digits = 3)
print(phi)
