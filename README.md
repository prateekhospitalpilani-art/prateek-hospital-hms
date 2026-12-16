# Prateek Hospital HMS Online (Multi-user starter)

Hospital: **Prateek Hospital and Research Centre**  
Near Bhagat Singh Circle, Pilani (Rajasthan) – 333031

This is a cloud-ready starter project for a multi-user hospital system. It is **not deployed or production-certified yet**. The browser app uses Supabase Auth + PostgreSQL with Row Level Security (RLS). Patient information is sensitive: complete the security, privacy, backup and clinical validation steps before entering real patient data.

## Included modules
- Staff email/password login
- Role-based access: admin, reception, doctor, laboratory, radiology, pharmacy, billing
- Shared patient register and patient IDs
- OPD visits and prescriptions
- Department invoices and payment tracking
- Laboratory reports
- X-Ray and sonography reports
- Medicine stock register

## 1. Create the cloud database
1. Create a Supabase project at https://supabase.com/.
2. Choose a strong database password and keep it private.
3. Open **SQL Editor** in the project dashboard.
4. Run all of `schema.sql`.
5. In **Project Settings → API**, copy the Project URL and publishable/anon key.
6. Put those two values into `config.js`.
   - Never put a `service_role` / secret key in `config.js` or any browser code.
7. In Supabase Authentication settings, turn off public sign-ups. Staff accounts should be created only by the hospital administrator.

## 2. Create the first administrator
1. In Supabase **Authentication → Users**, add the hospital administrator's email and set a temporary password.
2. Copy that user's UUID.
3. In SQL Editor, run this query after replacing the two sample values:

```sql
insert into public.staff_profiles (user_id, full_name, role, active)
values ('AUTH_USER_UUID_HERE', 'Hospital Administrator', 'admin', true);
```

4. Sign in to the HMS website using that account.
5. Add each staff user in Authentication → Users, then add a matching `staff_profiles` row with one of the allowed roles. Give each staff member an individual account; do not share logins.

## 3. Publish the website
The frontend is static and can be hosted on HTTPS using Netlify, Cloudflare Pages, or Vercel.

- Upload `index.html`, `app.js`, and `config.js` (and any other project files) as the site contents.
- Configure the site to serve `index.html` at the root.
- Add the final HTTPS domain to Supabase Authentication → URL Configuration (Site URL and Redirect URLs).
- Test each staff role using test records before any real patient data is entered.

For a simple local test, run a local static server in this folder (for example `python -m http.server 8000`) and open `http://localhost:8000`. Do not use `file://` because ES module imports may be blocked.

## Important limitations / production work still required
This starter is a foundation, not a complete hospital information system. Before production use, add and validate:
- Invoice printing/PDF layout, tax/discount rules, refunds, receipts and payment reconciliation.
- Pharmacy sale workflow with stock decrement, purchase/GRN, batch-wise stock, expiry alerts and audit trail. Current starter only maintains stock items.
- Test catalogue, configurable reference intervals, units, abnormal flags, report approval/signature and report PDF printing.
- Doctor schedule, appointment queue, token numbers, admission/IPD, discharge, emergency and insurance workflows if required.
- Audit logs, soft-delete policy, retention policy, encryption/key management, tested disaster recovery, monitoring and secure staff offboarding.
- Clinical review of templates and workflows by hospital-authorized clinicians.
- Applicable Indian legal/privacy review (including DPDP obligations and any health-record rules applicable to the hospital).

Do not upload identifiable patient data to a test environment. Do not use a shared computer without secure sign-out and device controls. Configure regular encrypted database backups and test restoration.

## Role permissions in database
- Admin: all modules and staff profile administration
- Reception: patient registration, OPD entry, billing
- Doctor: patient view, OPD entry/update
- Laboratory: lab report entry
- Radiology: X-Ray and sonography report entry
- Pharmacy: medicine stock maintenance
- Billing: invoices

The database policies are the enforcement layer; hiding a form in the browser is not a security boundary.
