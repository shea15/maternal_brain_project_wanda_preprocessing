suppressPackageStartupMessages(library(nlme))

O <- "/path/to/project/output"
f <- "/path/to/ds005299/participants.tsv"

# ---- metadata (CRLF line endings)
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

# ---- thickness (bilateral mean per session)
th <- read.csv(file.path(O, "roi_mean_thickness_per_session.csv"), stringsAsFactors = FALSE)
d <- merge(p[, c("session_id", "date", "block", "poms_total_mood")], th,
           by.x = "session_id", by.y = "session")
d <- d[order(d$date), ]
d$days <- as.numeric(d$date - min(d$date))
d$age <- 38 + as.numeric(d$date - as.Date("2019-07-12")) / 365.25   # 38 at ses-01
d$block <- factor(d$block, levels = c("Pre", "T1", "T2", "T3", "Post5", "Post6"))

rois <- c(IFG_pars_opercularis = "IFG_pars_opercularis_bilateral_mm",
          IFG_pars_triangularis = "IFG_pars_triangularis_bilateral_mm",
          IFG_pars_orbitalis    = "IFG_pars_orbitalis_bilateral_mm",
          angular_gyrus         = "angular_gyrus_bilateral_mm")

# estimate, se, lo, hi, p for a linear contrast L of the coefficients
con <- function(b, V, L, dfv) {
  Lf <- setNames(rep(0, length(b)), names(b)); Lf[names(L)] <- L
  est <- sum(Lf * b)
  se <- sqrt(as.numeric(t(Lf) %*% V %*% Lf))
  c(est, se, est - qt(0.975, dfv) * se, est + qt(0.975, dfv) * se, 2 * pt(-abs(est / se), dfv))
}

# recovery fraction = (Post - T3) / (Pre - T3) = 1 - Post/T3, with delta-method SE
recov <- function(b, V, bl, dfv) {
  bP <- b[[bl]]; bT <- b[["blockT3"]]
  est <- 1 - bP / bT
  G <- setNames(rep(0, length(b)), names(b)); G[bl] <- -1 / bT; G["blockT3"] <- bP / bT^2
  se <- sqrt(as.numeric(t(G) %*% V %*% G))
  c(est, se, est - qt(0.975, dfv) * se, est + qt(0.975, dfv) * se, 2 * pt(-abs(est / se), dfv))
}

run <- function(dat, covs, tag) {
  dat$block <- droplevels(dat$block)
  out <- list(); n <- nrow(dat); rec_rows <- list()
  for (nm in names(rois)) {
    dat$y <- dat[[rois[[nm]]]]
    fml <- if (covs) y ~ block + age + poms_total_mood else y ~ block
    fit <- gls(fml, data = dat, correlation = corCAR1(form = ~ days), method = "REML")
    b <- coef(fit); V <- vcov(fit); dfv <- n - length(b)

    cons <- list(
      "T1 vs Pre" = c(blockT1 = 1),
      "T2 vs Pre" = c(blockT2 = 1),
      "T3 vs Pre" = c(blockT3 = 1),
      "Post5 vs Pre" = c(blockPost5 = 1),
      "Post5 vs T3 (change since last trimester)" = c(blockPost5 = 1, blockT3 = -1))
    if ("blockPost6" %in% names(b)) {
      cons[["Post6 vs Pre"]] <- c(blockPost6 = 1)
      cons[["Post6 vs T3 (change since last trimester)"]] <- c(blockPost6 = 1, blockT3 = -1)
    }
    for (t in names(cons))
      out[[length(out) + 1]] <- data.frame(model = tag, roi = nm, term = t, t(con(b, V, cons[[t]], dfv)), n = n, stringsAsFactors = FALSE)

    # recovery of Post5 (and Post6 when estimable) toward pre-conception, as a fraction of the pregnancy drop
    recs <- "blockPost5"
    if ("blockPost6" %in% names(b)) recs <- c(recs, "blockPost6")
    for (bl in recs) {
      lab <- paste0(sub("block", "", bl), " recovery (fraction of T3 drop regained)")
      out[[length(out) + 1]] <- data.frame(model = tag, roi = nm, term = lab, t(recov(b, V, bl, dfv)), n = n, stringsAsFactors = FALSE)
    }

    if (covs) {
      out[[length(out) + 1]] <- data.frame(model = tag, roi = nm, term = "age (per year)",
                                           t(con(b, V, c(age = 1), dfv)), n = n, stringsAsFactors = FALSE)
      out[[length(out) + 1]] <- data.frame(model = tag, roi = nm, term = "POMS total mood (per point)",
                                           t(con(b, V, c(poms_total_mood = 1), dfv)), n = n, stringsAsFactors = FALSE)
    }
  }
  res <- do.call(rbind, out)
  names(res)[4:8] <- c("estimate", "se", "ci_low", "ci_high", "p")
  res$p_holm_rois <- NA
  for (t in unique(res$term)) {
    idx <- res$term == t
    res$p_holm_rois[idx] <- p.adjust(res$p[idx], method = "holm")
  }
  res
}

# Model A: with covariates (age, POMS total mood). POMS is missing for ses-21, 26, 27,
# so Post6 (ses-26, 27) cannot be estimated in this model.
dA <- d[!is.na(d$poms_total_mood), ]
resA <- run(dA, covs = TRUE, tag = "A: covariates (age, POMS)")
# Model B: sensitivity without covariates, all 27 sessions.
resB <- run(d, covs = FALSE, tag = "B: no covariates, all sessions")

res <- rbind(resA, resB)
rownames(res) <- NULL
write.csv(res, file.path(O, "mixed_model_postpartum_effects.csv"), row.names = FALSE)

# correlation of age with the Post5 indicator in model A (collinearity check)
post5A <- as.numeric(dA$block == "Post5")
cor_age_post5 <- cor(dA$age, post5A)

fmtp <- function(x) ifelse(is.na(x), "NA", ifelse(x < 0.001, "<0.001", sprintf("%.3f", x)))
fmtn <- function(x) sprintf("%.3f", x)
fmtpct <- function(x) sprintf("%.0f%%", 100 * x)
is_rec <- grepl("recovery", res$term)

table_md <- function(r) {
  rr <- r
  val <- ifelse(grepl("recovery", rr$term), paste0(fmtpct(rr$estimate), " [", fmtpct(rr$ci_low), ", ", fmtpct(rr$ci_high), "]"),
                paste0(fmtn(rr$estimate), " [", fmtn(rr$ci_low), ", ", fmtn(rr$ci_high), "]"))
  c("| ROI | Term | Estimate [95% CI] | p | p (Holm across 4 ROIs) |", "|---|---|---|---|---|",
    paste0("| ", rr$roi, " | ", rr$term, " | ", val, " | ", fmtp(rr$p), " | ", fmtp(rr$p_holm_rois), " |"))
}

sessA <- paste(dA$session_id, collapse = ", ")
sessB <- paste(d$session_id, collapse = ", ")

md <- c(
  "# Postpartum recovery: cortical thickness relative to pregnancy and pre-conception baseline",
  "",
  "Participant: sub-01 (Maternal Brain Project pilot). Outcome: bilateral mean cortical thickness (mm) per session, Destrieux labels, FreeSurfer 7.4.1.",
  "",
  "Blocks: Pre = pre-conception (ses-01 to 04); T1, T2, T3 = first, second, third trimester (ses-05 to 19); Post5 = postpartum block 5 (ses-20 to 25); Post6 = postpartum block 6 (ses-26 to 27).",
  "",
  "Pregnancy drop reference: T3 (last trimester). Recovery = (Post - T3) / (Pre - T3), i.e. the fraction of the pregnancy drop that is regained. Recovery is 0% at T3 and 100% at the pre-conception level. Recovery is only meaningful where the T3 drop is clearly below Pre; it is unstable when T3 is close to Pre.",
  "",
  "## Model",
  "",
  "Model A (main, with covariates): thickness ~ block + age + POMS total mood. Errors: continuous-time AR(1) over scan days, REML. Sex and hormones are not included. There is no random subject effect, because only one participant is available.",
  "Model B (sensitivity, no covariates): thickness ~ block, using all 27 sessions.",
  "",
  "## Samples",
  "",
  paste0("- **Model A:** ", nrow(dA), " sessions with POMS (", sessA, "). Post6 is not estimable here, because POMS is missing for ses-26 and ses-27. Block 5 has 5 of 6 sessions, because ses-21 is missing POMS."),
  paste0("- **Model B:** ", nrow(d), " sessions (", sessB, ")."),
  "",
  paste0("Collinearity check, Model A: correlation between age and the Post5 indicator = ", fmtn(cor_age_post5), ". Age and postpartum block are strongly related, so the postpartum block effect and the age effect cannot be fully separated."),
  "",
  "## Model A: with covariates",
  "",
  table_md(resA[resA$model == resA$model[1], ]),
  "",
  "## Model B: no covariates (sensitivity)",
  "",
  table_md(resB[resB$model == resB$model[1], ]),
  "",
  "## Caveats",
  "",
  "- One participant: this describes her own change over time, not a population.",
  "- Post6 is estimated only in Model B, because POMS is missing for ses-26 and ses-27. Post6 is 2 sessions only.",
  "- Sessions 01-05 had visual QC; sessions 06-27 had only automated Euler and ventricle checks, and the superior sagittal sinus was never checked. Session 01 kept the sinus in its brainmask.",
  "- Holm correction is across the 4 ROIs within each contrast.",
  "- Recovery percentages are ratios of model estimates. Their CIs are approximate (delta method), and they are unstable where the T3 drop is small."
)
writeLines(md, file.path(O, "mixed_model_postpartum_report.md"))

cat("Model A n =", nrow(dA), " Model B n =", nrow(d), "\n")
cat("cor(age, Post5) in A =", cor_age_post5, "\n")
print(res[, c("model", "roi", "term", "estimate", "ci_low", "ci_high", "p", "p_holm_rois")], digits = 3)
