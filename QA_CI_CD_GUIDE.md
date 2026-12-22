# ShilpHub QA CI/CD Guide

## Workflow File
`.github/workflows/unified-e2e-pipeline.yml`

## 16 Logical Stages
1. Checkout & source verification (`actions/checkout` pinned by SHA)
2. JDK 17 & Flutter stable setup (pinned by SHA)
3. Python 3.11 setup (pinned by SHA)
4. Dependency installation & caching
5. Flutter analyze & unit/widget tests
6. KVM & Android emulator setup (nightly / manual only)
7. Appium server readiness (nightly / manual only)
8. SAST, secret & dependency scanning (`framework` static checks + scanner hooks)
9. Supabase staging API & RLS testing
10. Isolated Cloudflare preview deployment hook
11. Cross-browser web & release smoke testing
12. Approved staging k6 performance gate
13. Master runner & result aggregation
14. Multi-format report generation
15. Artifact upload (30-day retention) & step summary
16. Protected release quality gate (`environment: production`, never auto-overwrites live website or v1.0.0 APK)

## Security & Cost Controls
- Least-privilege `permissions: contents: read`.
- Third-party actions pinned to immutable commit SHAs.
- Concurrency group prevents overlapping staging runs from corrupting shared test data.
- Expensive Appium/emulator jobs run only on `schedule` or `workflow_dispatch`, keeping PR checks fast and within GitHub Actions free-tier minutes.
