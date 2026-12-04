# Scan Results

This folder holds the scan results for Step 11 (baseline), the group D fixes (DEC-020), Step 12 (each misconfiguration), and Step 13 (final).

## Comparison

| Measure | Baseline (2026-12-02) | Worst (all planted) | Final (2026-12-03) |
|---|---|---|---|
| Checkov failed checks | 0 (105 passed, 15 skipped) | Not measured at once (see below) | 0 (117 passed, 15 skipped) |
| Prowler failed checks | 108 (59 high, 44 medium, 5 low) | Not measured at once (see below) | 78 (50 high, 23 medium, 5 low) |
| Defender secure score | `sub-management` 8.2 of 23 (36%). `sub-logging` no score. | Not measured | `sub-management` 8.2 of 23 (36%). `sub-logging` no score. |
| Policy compliance (7 baseline assignments) | 1 non-compliant: `kv-notes` in `kv-no-public-net` (DEC-017) | Not measured at once (see below) | 1 non-compliant: `kv-notes` in `kv-no-public-net` (DEC-017) |
| gitleaks findings | 0 (13 commits) | 1 (the MC-03 key, with the new rule) | 0 (29 commits) |

The final column is equal to or better than the baseline in every row.

## Notes

- **Worst column:** Step 12 planted each misconfiguration alone and fixed it before the next one. The six misconfigurations never existed at the same time. The table below gives the result of each plant. The full records are in `docs/misconfig-record.md`.
- **Checkov:** the final run has 12 more passed checks than the baseline. They come from the custom check `CKV2_ASF_1` and the new resources from DEC-020.
- **Prowler:** the 30 fixed findings come from the group D fixes (DEC-020). Step 12 added no new failures.
- **Defender:** the score did not change. A check at 2026-12-04 06:54 UTC, 25 hours after the last change, still showed 8.2 of 23. The free tier scores a small set of controls, and the group D fixes are outside that set.
- **Policy:** the final scan also lists `kv-weak-0vbg51` from MC-05. The vault was purged, and these are old records. Azure removes them later.
- **Policy effects:** six assignments are in `Deny`. `kv-no-public-net` stays in `Audit`, because the main Key Vault needs public network access with a firewall (DEC-017).

## Result of each plant

| Plant | Checkov failed | Prowler new failures | Policy non-compliant | Sentinel |
|---|---|---|---|---|
| MC-01 Public blob container | 4 | 3 | `st-no-public` | Incident, 11 min |
| MC-02 Owner role for the app identity | 0 (1 with `CKV2_ASF_1`) | 1 (owner count) | No policy | Incident, 11 min |
| MC-03 Storage key in code | 1 (gitleaks 0, 1 with the new rule) | 1 | `st-no-shared-key` | Alerts, 13 min |
| MC-04 Public IP and open SSH | 2 | 1 | `nic-no-public-ip` | Incidents, 13 min |
| MC-05 Public Key Vault and storage | 8 | 7 | `kv-purge-protect`, `kv-no-public-net` | Purge incident, 9 min. MC-05b missed. |
| MC-06 Activity log export deleted | Not applicable | 1 | No policy | Incident, 16 min |

## Folders

| Folder | Content |
|---|---|
| `baseline/` | Step 11 scans and `scores.md` |
| `after-group-d/` | Prowler after the group D fixes |
| `mc-01/` to `mc-06/` | Evidence for each misconfiguration |
| `final/` | Step 13 scans: Checkov, Prowler, and gitleaks |

`scripts/sanitize_results.py` removed private values from the scanner output before each commit.
