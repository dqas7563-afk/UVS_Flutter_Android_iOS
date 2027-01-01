# UVS Admin Control Center

Developed on `feature/uvs-admin-control-center`.

## v1 modules
- Role-based admin access: super_admin, moderator, verifier, support.
- Ban and unban with reasons and audit entries.
- Individual and business verification workflow.
- Report review and resolution.
- Private storage bucket for identity/business documents.
- Restrictive RLS ban gate on existing application tables.

## Deployment
1. Back up the Supabase project before applying the migration.
2. Apply the SQL migration after review.
3. Assign the first super_admin manually in Supabase SQL Editor using the verified Auth user UUID. This is intentionally not self-service.
4. Add an authenticated route to `AdminDashboardPage`.
5. Run Flutter analysis and database RLS tests before release.

Never put a Supabase secret key in Flutter or GitHub.
