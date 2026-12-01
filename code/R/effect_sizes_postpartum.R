suppressPackageStartupMessages(library(nlme))

O <- "/path/to/project/output"
f <- "/path/to/ds005299/participants.tsv"

lines <- sub("\r$", "", readLines(f, warn = FALSE))
p <- read.delim(text = paste(lines, collapse = "\n"), stringsAsFactors = FALSE,
                check.names = FALSE, na.strings = "n/a")
p$date <- as.Date(p[["scan_date(mm/dd/year)"]], format = "%m/%d/%Y")
p$snum <- as.integer(sub("ses-", "", p$session_id))
p$block <- ifelse(p$trimester == "pre", "Pre",
           ifelse(p$trimester == "first", "T1",
           ifelse(p$trimester == "second", "T2",
           ifelse(p$trimester == "third", "T3",
           ifelse(p$snum <= 25, "Post5", "Post6")))))
th <- read.csv(file.path(O, "roi_mean_thickness_per_session.csv"), stringsAsFactors = FALSE)
d <- merge(p[, c("session_id", "date", "block", "poms_total_mood")], th,
           by.x = "session_id", by.y = "session")
d <- d[order(d$date), ]
d$days <- as.numeric(d$date - min(d$date))
d$age <- 38 + as.numeric(d$date - as.Date("2019-07-12")) / 365.25
d$block <- factor(d$block, levels = c("Pre", "T1", "T2", "T3", "Post5", "Post6"))

rois <- c(IFG_pars_opercularis = "IFG_pars_opercularis_bilateral_mm",
          IFG_pars_triangularis = "IFG_pars_triangularis_bilateral_mm",
          IFG_pars_orbitalis    = "IFG_pars_orbitalis_bilateral_mm",
          angular_gyrus         = "angular_gyrus_bilateral_mm")

con <- function(b, V, L) {
  Lf <- setNames(rep(0, length(b)), names(b)); Lf[names(L)] <- L
  est <- sum(Lf * b); se <- sqrt(as.numeric(t(Lf) %*% V %*% Lf))
  c(est, se)
}

# d = contrast / SD of the bilateral thickness across the sessions in the model sample
run <- function(dat, covs, tag) {
  dat$block <- droplevels(dat$block)
  n <- nrow(dat); out <- list()
  for (nm in names(rois)) {
    dat$y <- dat[[rois[[nm]]]]
    sdy <- sd(dat$y)
    fml <- if (covs) y ~ block + age + poms_total_mood else y ~ block
    fit <- gls(fml, data = dat, correlation = corCAR1(form = ~ days), method = "REML")
    b <- coef(fit); V <- vcov(fit); dfv <- n - length(b)
    cons <- list("T1 vs Pre" = c(blockT1 = 1), "T2 vs Pre" = c(blockT2 = 1),
                 "T3 vs Pre" = c(blockT3 = 1), "Post5 vs Pre" = c(blockPost5 = 1),
                 "Post5 vs T3" = c(blockPost5 = 1, blockT3 = -1))
    if ("blockPost6" %in% names(b)) {
      cons[["Post6 vs Pre"]] <- c(blockPost6 = 1)
      cons[["Post6 vs T3"]] <- c(blockPost6 = 1, blockT3 = -1)
    }
    for (t in names(cons)) {
      r <- con(b, V, cons[[t]])
      dd <- r[1] / sdy; sd_ <- r[2] / sdy
      out[[length(out) + 1]] <- data.frame(model = tag, roi = nm, contrast = t,
        beta_mm = r[1], sd_across_sessions_mm = sdy, d = dd,
        d_ci_low = dd - qt(0.975, dfv) * sd_, d_ci_high = dd + qt(0.975, dfv) * sd_,
        n = n, stringsAsFactors = FALSE)
    }
  }
  do.call(rbind, out)
}

dA <- d[!is.na(d$poms_total_mood) & d$block != "Post6", ]
res <- rbind(run(dA, TRUE, "A: covariates (age, POMS)"),
             run(d, FALSE, "B: no covariates, all sessions"))
rownames(res) <- NULL
write.csv(res, file.path(O, "effect_sizes_postpartum.csv"), row.names = FALSE)

mag <- function(x) ifelse(abs(x) < 0.2, "negligible", ifelse(abs(x) < 0.5, "small", ifelse(abs(x) < 0.8, "medium", "large")))
md <- c("# Effect sizes: postpartum vs pregnancy and pre-conception",
        "",
        "d = model contrast (mm) / SD of the bilateral thickness across the sessions in that model's sample (mm). Negative = thinner. Benchmarks (Cohen 1988): 0.2 small, 0.5 medium, 0.8 large. CIs use the model's standard error of the contrast.",
        "")
for (m in unique(res$model)) {
  rr <- res[res$model == m & res$contrast %in% c("T3 vs Pre", "Post5 vs Pre", "Post5 vs T3", "Post6 vs Pre", "Post6 vs T3"), ]
  md <- c(md, paste0("## ", m), "",
          "| ROI | Contrast | Beta (mm) | SD across sessions (mm) | d [95% CI] | Magnitude |",
          "|---|---|---|---|---|---|",
          paste0("| ", rr$roi, " | ", rr$contrast, " | ", sprintf("%+.3f", rr$beta_mm), " | ", sprintf("%.3f", rr$sd_across_sessions_mm), " | ",
                 sprintf("%+.2f", rr$d), " [", sprintf("%+.2f", rr$d_ci_low), ", ", sprintf("%+.2f", rr$d_ci_high), "] | ", mag(rr$d), " |"),
          "")
}
writeLines(md, file.path(O, "effect_sizes_postpartum_report.md"))
print(res[res$contrast %in% c("T3 vs Pre", "Post5 vs Pre", "Post5 vs T3", "Post6 vs T3"), c("model", "roi", "contrast", "beta_mm", "sd_across_sessions_mm", "d", "d_ci_low", "d_ci_high")], digits = 3)
