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
d <- merge(p[, c("session_id", "date", "block")], th, by.x = "session_id", by.y = "session")
d <- d[order(d$date), ]
d$days <- as.numeric(d$date - min(d$date))
d$block <- factor(d$block, levels = c("Pre", "T1", "T2", "T3", "Post5", "Post6"))

rois <- c(IFG_pars_opercularis = "IFG_pars_opercularis_bilateral_mm",
          IFG_pars_triangularis = "IFG_pars_triangularis_bilateral_mm",
          IFG_pars_orbitalis    = "IFG_pars_orbitalis_bilateral_mm",
          angular_gyrus         = "angular_gyrus_bilateral_mm")
titles <- c(IFG_pars_opercularis = "IFG pars opercularis",
            IFG_pars_triangularis = "IFG pars triangularis",
            IFG_pars_orbitalis    = "IFG pars orbitalis",
            angular_gyrus         = "Angular gyrus")

# results of the no-covariate postpartum model (model B: all 27 sessions, Holm across 4 ROIs)
eff <- read.csv(file.path(O, "mixed_model_postpartum_effects.csv"), stringsAsFactors = FALSE)
eff <- eff[grepl("^B", eff$model), ]

labs <- c("Pre", "T1", "T2", "T3", "Post5", "Post6")
pos  <- 1:6
fitted <- list()
png(file.path(O, "mixed_model_postpartum_nocov_plot.png"), width = 11, height = 8.5, units = "in", res = 150)
par(mfrow = c(2, 2), mar = c(4.5, 4.5, 4, 1), las = 1)

for (nm in names(rois)) {
  d$y <- d[[rois[[nm]]]]
  fit <- gls(y ~ block, data = d, correlation = corCAR1(form = ~ days), method = "REML")
  b <- coef(fit); V <- vcov(fit); dfv <- nrow(d) - length(b)
  est <- lo <- hi <- numeric(6)
  for (k in 1:6) {
    L <- setNames(rep(0, length(b)), names(b)); L["(Intercept)"] <- 1
    if (k > 1) L[paste0("block", labs[k])] <- 1
    e <- sum(L * b); s <- sqrt(as.numeric(t(L) %*% V %*% L))
    est[k] <- e; lo[k] <- e - qt(0.975, dfv) * s; hi[k] <- e + qt(0.975, dfv) * s
  }
  fitted[[nm]] <- data.frame(roi = nm, block = labs, mean_mm = est, ci_low = lo, ci_high = hi,
                             n_sessions = as.vector(table(d$block)))

  # recovery text (model B): fraction of the T3 drop regained by Post5
  rec <- eff[eff$roi == nm & grepl("Post5 recovery", eff$term), ]
  t3  <- eff[eff$roi == nm & eff$term == "T3 vs Pre", ]
  rec_txt <- if (t3$p < 0.05) {
    sprintf("Post5 recovery: %.0f%% (95%% CI %.0f to %.0f%%)", 100 * rec$estimate, 100 * rec$ci_low, 100 * rec$ci_high)
  } else {
    "Post5 recovery: not interpretable (no significant pregnancy drop)"
  }

  ylo <- min(c(lo, d$y)) - 0.04; yhi <- max(c(hi, d$y)) + 0.07
  plot(NA, xlim = c(0.5, 6.5), ylim = c(ylo, yhi), xaxt = "n", xlab = "Time period",
       ylab = "Bilateral thickness (mm)", main = titles[[nm]], bty = "n")
  axis(1, at = pos, labels = c("Pre", "T1", "T2", "T3", "Post5", "Post6"))
  abline(v = 4.5, lty = 2, col = "grey60")
  abline(h = est[1], lty = 3, col = "grey40")
  mtext(rec_txt, side = 3, line = 0.2, cex = 0.7, col = "dimgrey")

  set.seed(1)
  xj <- as.numeric(d$block) + runif(nrow(d), -0.12, 0.12)
  points(xj, d$y, pch = 16, col = adjustcolor("grey40", 0.45), cex = 0.9)
  segments(pos, lo, pos, hi, lwd = 2)
  points(pos, est, pch = 19, cex = 1.5)

  for (k in 2:6) {
    row <- eff[eff$roi == nm & eff$term == paste0(labs[k], " vs Pre"), ]
    star <- if (nrow(row) == 0) "" else if (row$p_holm_rois < 0.05) "*" else if (row$p < 0.05) "+" else ""
    if (star != "") text(k, hi[k] + 0.012, star, cex = 1.6)
  }
}
dev.off()

write.csv(do.call(rbind, fitted), file.path(O, "mixed_model_postpartum_nocov_fitted_means.csv"), row.names = FALSE)
cat("saved plot\n")
