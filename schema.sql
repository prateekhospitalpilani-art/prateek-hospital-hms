-- Prateek Hospital HMS: initial Supabase schema
-- Run in Supabase Dashboard > SQL Editor > New query.
-- IMPORTANT: This creates the database structure and restrictive RLS policies.
-- It does NOT create staff accounts or make the system production-ready.

create extension if not exists pgcrypto;

create table if not exists public.staff_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  role text not null check (role in ('admin','reception','doctor','lab','radiology','pharmacy','billing')),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.patients (
  id uuid primary key default gen_random_uuid(),
  patient_code text not null unique,
  full_name text not null,
  mobile text,
  date_of_birth date,
  age_years integer check (age_years is null or age_years >= 0),
  gender text check (gender is null or gender in ('Male','Female','Other')),
  address text,
  allergies text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.opd_visits (
  id uuid primary key default gen_random_uuid(),
  visit_code text not null unique,
  patient_id uuid not null references public.patients(id),
  visit_date date not null default current_date,
  doctor_name text,
  complaints text,
  diagnosis text,
  blood_pressure text,
  temperature text,
  prescription text,
  consultation_fee numeric(12,2) not null default 0 check (consultation_fee >= 0),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.bills (
  id uuid primary key default gen_random_uuid(),
  bill_code text not null unique,
  patient_id uuid not null references public.patients(id),
  bill_date date not null default current_date,
  department text not null check (department in ('OPD','Laboratory','X-Ray','Sonography','Pharmacy','Other')),
  description text not null,
  quantity numeric(12,2) not null default 1 check (quantity > 0),
  rate numeric(12,2) not null default 0 check (rate >= 0),
  discount numeric(12,2) not null default 0 check (discount >= 0),
  total numeric(12,2) generated always as (greatest(0, quantity * rate - discount)) stored,
  paid numeric(12,2) not null default 0 check (paid >= 0),
  payment_mode text check (payment_mode is null or payment_mode in ('Cash','UPI','Card','Credit')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.lab_reports (
  id uuid primary key default gen_random_uuid(),
  report_code text not null unique,
  patient_id uuid not null references public.patients(id),
  report_date date not null default current_date,
  test_name text not null,
  sample_type text,
  result text,
  reference_range text,
  remarks text,
  verified_by text,
  status text not null default 'draft' check (status in ('draft','verified','released')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.imaging_reports (
  id uuid primary key default gen_random_uuid(),
  report_code text not null unique,
  patient_id uuid not null references public.patients(id),
  report_date date not null default current_date,
  modality text not null check (modality in ('X-Ray','Sonography')),
  study_name text not null,
  findings text,
  impression text,
  reported_by text,
  status text not null default 'draft' check (status in ('draft','verified','released')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.medicines (
  id uuid primary key default gen_random_uuid(),
  medicine_name text not null,
  batch_number text,
  expiry_date date,
  stock_quantity integer not null default 0 check (stock_quantity >= 0),
  purchase_price numeric(12,2) not null default 0 check (purchase_price >= 0),
  sale_price numeric(12,2) not null default 0 check (sale_price >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.pharmacy_sales (
  id uuid primary key default gen_random_uuid(),
  sale_code text not null unique,
  patient_id uuid not null references public.patients(id),
  medicine_id uuid not null references public.medicines(id),
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  sale_date timestamptz not null default now(),
  created_by uuid references auth.users(id)
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  actor uuid references auth.users(id),
  action text not null,
  table_name text not null,
  record_id text,
  created_at timestamptz not null default now()
);

create index if not exists patients_name_idx on public.patients (lower(full_name));
create index if not exists patients_mobile_idx on public.patients (mobile);
create index if not exists opd_patient_date_idx on public.opd_visits (patient_id, visit_date desc);
create index if not exists bills_patient_date_idx on public.bills (patient_id, bill_date desc);
create index if not exists lab_patient_date_idx on public.lab_reports (patient_id, report_date desc);
create index if not exists imaging_patient_date_idx on public.imaging_reports (patient_id, report_date desc);

-- Helper function: returns true only for an active staff account with an allowed role.
create or replace function public.has_staff_role(allowed_roles text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.staff_profiles sp
    where sp.user_id = auth.uid()
      and sp.active = true
      and sp.role = any(allowed_roles)
  );
$$;

-- Enable Row Level Security on every patient/staff data table.
alter table public.staff_profiles enable row level security;
alter table public.patients enable row level security;
alter table public.opd_visits enable row level security;
alter table public.bills enable row level security;
alter table public.lab_reports enable row level security;
alter table public.imaging_reports enable row level security;
alter table public.medicines enable row level security;
alter table public.pharmacy_sales enable row level security;
alter table public.audit_logs enable row level security;

-- Staff can read their own profile. Admins can manage staff profiles.
drop policy if exists "staff read own profile" on public.staff_profiles;
create policy "staff read own profile" on public.staff_profiles
for select to authenticated
using (user_id = auth.uid() or public.has_staff_role(array['admin']));

drop policy if exists "admin manage staff" on public.staff_profiles;
create policy "admin manage staff" on public.staff_profiles
for all to authenticated
using (public.has_staff_role(array['admin']))
with check (public.has_staff_role(array['admin']));

-- Patient identity and clinical history: only authorized hospital staff.
drop policy if exists "authorized staff read patients" on public.patients;
create policy "authorized staff read patients" on public.patients
for select to authenticated
using (public.has_staff_role(array['admin','reception','doctor','lab','radiology','pharmacy','billing']));

drop policy if exists "authorized staff create patients" on public.patients;
create policy "authorized staff create patients" on public.patients
for insert to authenticated
with check (public.has_staff_role(array['admin','reception']));

drop policy if exists "authorized staff update patients" on public.patients;
create policy "authorized staff update patients" on public.patients
for update to authenticated
using (public.has_staff_role(array['admin','reception','doctor']))
with check (public.has_staff_role(array['admin','reception','doctor']));

-- OPD clinical notes: doctors/admins; reception can read visit list but not write notes.
drop policy if exists "read opd" on public.opd_visits;
create policy "read opd" on public.opd_visits
for select to authenticated
using (public.has_staff_role(array['admin','reception','doctor','billing']));

drop policy if exists "write opd" on public.opd_visits;
create policy "write opd" on public.opd_visits
for insert to authenticated
with check (public.has_staff_role(array['admin','doctor']));

drop policy if exists "update opd" on public.opd_visits;
create policy "update opd" on public.opd_visits
for update to authenticated
using (public.has_staff_role(array['admin','doctor']))
with check (public.has_staff_role(array['admin','doctor']));

-- Billing records.
drop policy if exists "read bills" on public.bills;
create policy "read bills" on public.bills
for select to authenticated
using (public.has_staff_role(array['admin','reception','billing','pharmacy']));

drop policy if exists "create bills" on public.bills;
create policy "create bills" on public.bills
for insert to authenticated
with check (public.has_staff_role(array['admin','billing','reception','pharmacy']));

drop policy if exists "update bills" on public.bills;
create policy "update bills" on public.bills
for update to authenticated
using (public.has_staff_role(array['admin','billing']))
with check (public.has_staff_role(array['admin','billing']));

-- Lab results.
drop policy if exists "read lab reports" on public.lab_reports;
create policy "read lab reports" on public.lab_reports
for select to authenticated
using (public.has_staff_role(array['admin','doctor','lab']));

drop policy if exists "write lab reports" on public.lab_reports;
create policy "write lab reports" on public.lab_reports
for insert to authenticated
with check (public.has_staff_role(array['admin','lab']));

drop policy if exists "update lab reports" on public.lab_reports;
create policy "update lab reports" on public.lab_reports
for update to authenticated
using (public.has_staff_role(array['admin','lab']))
with check (public.has_staff_role(array['admin','lab']));

-- Imaging reports.
drop policy if exists "read imaging reports" on public.imaging_reports;
create policy "read imaging reports" on public.imaging_reports
for select to authenticated
using (public.has_staff_role(array['admin','doctor','radiology']));

drop policy if exists "write imaging reports" on public.imaging_reports;
create policy "write imaging reports" on public.imaging_reports
for insert to authenticated
with check (public.has_staff_role(array['admin','radiology']));

drop policy if exists "update imaging reports" on public.imaging_reports;
create policy "update imaging reports" on public.imaging_reports
for update to authenticated
using (public.has_staff_role(array['admin','radiology']))
with check (public.has_staff_role(array['admin','radiology']));

-- Pharmacy inventory and sales.
drop policy if exists "read medicines" on public.medicines;
create policy "read medicines" on public.medicines
for select to authenticated
using (public.has_staff_role(array['admin','pharmacy']));

drop policy if exists "manage medicines" on public.medicines;
create policy "manage medicines" on public.medicines
for all to authenticated
using (public.has_staff_role(array['admin','pharmacy']))
with check (public.has_staff_role(array['admin','pharmacy']));

drop policy if exists "read pharmacy sales" on public.pharmacy_sales;
create policy "read pharmacy sales" on public.pharmacy_sales
for select to authenticated
using (public.has_staff_role(array['admin','pharmacy','billing']));

drop policy if exists "create pharmacy sales" on public.pharmacy_sales;
create policy "create pharmacy sales" on public.pharmacy_sales
for insert to authenticated
with check (public.has_staff_role(array['admin','pharmacy']));

-- Audit log is admin-only; app must explicitly write audit events via a trusted server function.
drop policy if exists "admin read audit logs" on public.audit_logs;
create policy "admin read audit logs" on public.audit_logs
for select to authenticated
using (public.has_staff_role(array['admin']));

-- No public/anon policies are created. Anonymous users cannot access patient data.
