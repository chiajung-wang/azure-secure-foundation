# Scores after the group D fixes

Date: 2026-12-03. The fixes are in DEC-020. Compare with `docs/results/baseline/scores.md`.

## Summary

| Scanner | Baseline | After group D |
|---|---|---|
| Checkov | 0 failed | 0 failed |
| Prowler | 82 passed, 108 failed (59 high, 44 medium, 5 low) | 112 passed, 78 failed (50 high, 23 medium, 5 low) |

## Fixed (17 Prowler checks, 30 findings)

- `storage_default_to_entra_authorization_enabled` (3 accounts)
- `storage_blob_versioning_is_enabled` for `stnotes*` only (1 of 2 findings)
- 10 `monitor_alert_*` operation checks in both subscriptions
- 6 Entra authorization policy checks

## Still failing from group D

| Check | Count | Reason |
|---|---|---|
| `storage_blob_versioning_is_enabled` | 1 | The archive account keeps its immutability policy instead (DEC-003). |
| `network_watcher_enabled` | 2 | Prowler checks all regions. The `allowed-locations` policy allows only `eastasia`, and Network Watcher exists there (DEC-020). |
| `monitor_alert_service_health_exists` | 2 | Prowler false finding. The alert exists, but Azure stores the incident type in a nested `anyOf` condition. Prowler reads only the top level (DEC-020). |

## Files

- `prowler/`: Prowler CSV and HTML output, with private values removed by `scripts/sanitize_results.py`
