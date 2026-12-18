-- مِداد — جداول الحسابات والتسجيلات على Supabase
-- شغّل الملف ده مرة واحدة من SQL Editor في مشروع مِداد.

create extension if not exists pgcrypto;

-- مين من الإدارة: أي إيميل هنا بيشوف كل التسجيلات
create table if not exists public.app_admins (
    email    text primary key,
    added_at timestamptz not null default now()
);

-- التسجيلات
create table if not exists public.enrollments (
    id           uuid primary key default gen_random_uuid(),
    user_id      uuid not null references auth.users(id) on delete cascade,
    email        text,
    course_slug  text not null,
    course_title text not null,
    student_name text not null,
    phone        text not null,
    payment      text not null default 'كاش أو فودافون كاش',
    price        numeric(10, 2),
    note         text,
    status       text not null default 'new',
    created_at   timestamptz not null default now()
);

create index if not exists enrollments_user_idx on public.enrollments (user_id, created_at desc);
create index if not exists enrollments_created_idx on public.enrollments (created_at desc);

alter table public.enrollments enable row level security;
alter table public.app_admins  enable row level security;

-- هل الحساب الحالي من الإدارة؟
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1 from public.app_admins a
        where lower(a.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
    );
$$;

-- المستخدم يكتب تسجيله بنفسه بس
drop policy if exists "enrollments insert own" on public.enrollments;
create policy "enrollments insert own" on public.enrollments
    for insert to authenticated
    with check (user_id = auth.uid());

-- ويقرا تسجيلاته، والإدارة تقرا الكل
drop policy if exists "enrollments read own or admin" on public.enrollments;
create policy "enrollments read own or admin" on public.enrollments
    for select to authenticated
    using (user_id = auth.uid() or public.is_admin());

-- الإدارة بس تعدّل حالة التسجيل
drop policy if exists "enrollments update admin" on public.enrollments;
create policy "enrollments update admin" on public.enrollments
    for update to authenticated
    using (public.is_admin())
    with check (public.is_admin());

-- حساب الإدارة (غيّر الإيميل لو عايز حساب تاني)
insert into public.app_admins (email) values ('22joework@gmail.com')
on conflict (email) do nothing;
