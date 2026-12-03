NOTE - Project provenance (added 2026-12-03)

The paygw payments lakehouse project was created end-to-end via Claude
(Databricks AI tools - CLI + DAB bundle), completed 2026-11-23 across 5 stages:
1. CSV seed data generation
2. CSV data profiling
3. Medallion job pipeline creation (database objects + CSV uploads)
4. Actual pipeline run
5. Metric views

The user reviewed each stage outcome but never opened or used this project in
the Databricks UI. The pipeline was executed entirely from Claude.

All assets (paygw catalog, volumes, pipeline, jobs, dashboard, metric views)
are DAB-managed and read-only in the Databricks UI. Any edits must go through
the bundle source files in this folder - not the UI.
