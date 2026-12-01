suppressPackageStartupMessages(library(nlme))

O <- "/path/to/project/output"
f <- "/path/to/ds005299/participants.tsv"

lines <- sub("\r$", "", readLines(f, warn = FALSE))
p <- read.delim(text = paste(lines, collapse = "\n"), stringsAsFactors = FALSE,
                check.names = FALSE, na.strings = "n/a")
p$date <- as.Date(p[["scan_date(mm/dd/year)"]], format = "%m/%d/%Y")
map <- c(pre = "Pre", first = "T1", second = "T2", third = "T3")
p$period <- unname(map[p$trimester])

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
titles <- c(IFG_pars_opercularis = "IFG pars opercularis",
            IFG_pars_triangularis = "IFG pars triangularis",
            IFG_pars_orbitalis    = "IFG pars orbitalis",
            angular_gyrus         = "Angular gyrus")

# significance from the saved no-covariate model (Holm across 12 contrasts; raw p)
eff <- read.csv(file.path(O, "mixed_model_period_nocov_effects.csv"), stringsAsFactors = FALSE)

labs <- c("Pre", "T1", "T2", "T3")
fitted <- list(); ptxt <- list()
png(file.path(O, "mixed_model_period_nocov_plot.png"), width = 10, height = 8, units = "in", res = 150)
par(mfrow = c(2, 2), mar = c(4.2, 4.5, 3, 1), las = 1)

for (nm in names(rois)) {
  d$y <- d[[rois[[nm]]]]
  fit <- gls(y ~ period, data = d, correlation = corCAR1(form = ~ days), method = "REML")
  b <- coef(fit); V <- vcov(fit); dfv <- nrow(d) - length(b)
  est <- numeric(4); lo <- numeric(4); hi <- numeric(4)
  for (k in 1:4) {
    L <- setNames(rep(0, length(b)), names(b))
    L["(Intercept)"] <- 1
    if (k > 1) L[paste0("period", labs[k])] <- 1
    e <- sum(L * b); s <- sqrt(as.numeric(t(L) %*% V %*% L))
    est[k] <- e; lo[k] <- e - qt(0.975, dfv) * s; hi[k] <- e + qt(0.975, dfv) * s
  }
  fitted[[nm]] <- data.frame(roi = nm, period = labs, mean_mm = est, ci_low = lo, ci_high = hi,
                             n_sessions = as.vector(table(d$period)))

  ylo <- min(c(lo, d$y)) - 0.03; yhi <- max(c(hi, d$y)) + 0.05
  plot(NA, xlim = c(0.5, 4.5), ylim = c(ylo, yhi), xaxt = "n", xlab = "Time period",
       ylab = "Bilateral thickness (mm)", main = titles[[nm]], bty = "n")
  axis(1, at = 1:4, labels = c("Pre", "T1", "T2", "T3"))
  # individual sessions (jittered)
  set.seed(1)
  xj <- as.numeric(d$period) + runif(nrow(d), -0.12, 0.12)
  points(xj, d$y, pch = 16, col = adjustcolor("grey40", 0.45), cex = 0.9)
  # model means with 95% CI
  segments(1:4, lo, 1:4, hi, lwd = 2)
  points(1:4, est, pch = 19, cex = 1.6)
  # significance vs Pre
  for (k in 2:4) {
    row <- eff[eff$roi == nm & eff$term == paste0(labs[k], " vs Pre"), ]
    star <- if (nrow(row) == 0) "" else if (row$p_holm < 0.05) "*" else if (row$p < 0.05) "+" else ""
    if (star != "") text(k, hi[k] + 0.012, star, cex = 1.6)
  }
  ptxt[[nm]] <- sapply(2:4, function(k) {
    row <- eff[eff$roi == nm & eff$term == paste0(labs[k], " vs Pre"), ]
    sprintf("%s vs Pre: p=%s", labs[k], ifelse(row$p < 0.001, "<0.001", sprintf("%.3f", row$p)))
  })
}
dev.off()

write.csv(do.call(rbind, fitted), file.path(O, "mixed_model_period_nocov_fitted_means.csv"), row.names = FALSE)
cat("saved plot\n")
print(do.call(rbind, fitted), digits = 3)
