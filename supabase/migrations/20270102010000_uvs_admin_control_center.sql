-- UVS Admin Control Center v1 (additive; no existing app tables are dropped)
create schema if not exists private;

create table if not exists public.admin_roles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 role text not null check (role in ('super_admin','moderator','verifier','support')),
 is_active boolean not null default true,
 granted_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now()
);
create table if not exists public.admin_audit_logs (
 id uuid primary key default gen_random_uuid(), actor_id uuid not null references auth.users(id),
 action text not null, target_user_id uuid references auth.users(id) on delete set null,
 target_record_id uuid, reason text, details jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now()
);
create table if not exists public.user_bans (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 banned_by uuid not null references auth.users(id), reason text not null check(length(trim(reason)) between 3 and 1000),
 expires_at timestamptz, is_active boolean not null default true,
 lifted_by uuid references auth.users(id), lifted_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists user_bans_active_user_idx on public.user_bans(user_id,expires_at) where is_active;
create table if not exists public.user_restrictions (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 restriction_type text not null check(restriction_type in ('messaging','groups','profile_edit','media_upload','posting')),
 reason text not null check(length(trim(reason)) between 3 and 1000), expires_at timestamptz,
 is_active boolean not null default true, created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now()
);
create table if not exists public.verification_requests (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 applicant_type text not null check(applicant_type in ('individual','business')),
 legal_name text not null check(length(trim(legal_name)) between 2 and 200),
 public_name text, website_url text, notes text,
 status text not null default 'pending' check(status in ('pending','reviewing','needs_info','approved','rejected')),
 reviewer_id uuid references auth.users(id), reviewer_reason text, reviewed_at timestamptz,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists verification_status_created_idx on public.verification_requests(status,created_at desc);
create table if not exists public.verification_documents (
 id uuid primary key default gen_random_uuid(), request_id uuid not null references public.verification_requests(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 document_type text not null check(document_type in ('identity','business_registration','authorization','supporting')),
 storage_path text not null, created_at timestamptz not null default now()
);
create table if not exists public.user_reports (
 id uuid primary key default gen_random_uuid(), reporter_id uuid not null references auth.users(id) on delete cascade,
 target_user_id uuid references auth.users(id) on delete cascade,
 target_type text not null check(target_type in ('user','message','profile','group','other')),
 target_record_id uuid, reason text not null check(length(trim(reason)) between 3 and 1000), details text,
 status text not null default 'open' check(status in ('open','reviewing','resolved','dismissed')),
 assigned_to uuid references auth.users(id), resolution text, resolved_by uuid references auth.users(id),
 resolved_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists user_reports_status_created_idx on public.user_reports(status,created_at desc);
create table if not exists public.user_appeals (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 ban_id uuid references public.user_bans(id) on delete set null,
 message text not null check(length(trim(message)) between 10 and 3000),
 status text not null default 'pending' check(status in ('pending','reviewing','accepted','rejected')),
 reviewer_id uuid references auth.users(id), reviewer_reason text, reviewed_at timestamptz,
 created_at timestamptz not null default now()
);

alter table public.profiles add column if not exists verification_status text not null default 'unverified'
 check(verification_status in ('unverified','verified_individual','verified_business'));
alter table public.profiles add column if not exists verified_at timestamptz;

create or replace function private.has_uvs_admin_role(allowed_roles text[] default array['super_admin'])
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.admin_roles a where a.user_id=(select auth.uid()) and a.is_active and a.role=any(allowed_roles)); $$;
revoke all on function private.has_uvs_admin_role(text[]) from public,anon;
grant usage on schema private to authenticated;
grant execute on function private.has_uvs_admin_role(text[]) to authenticated;

create or replace function private.is_uvs_user_banned()
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.user_bans b where b.user_id=(select auth.uid()) and b.is_active and (b.expires_at is null or b.expires_at>now())); $$;
revoke all on function private.is_uvs_user_banned() from public,anon;
grant execute on function private.is_uvs_user_banned() to authenticated;

alter table public.admin_roles enable row level security;
alter table public.admin_audit_logs enable row level security;
alter table public.user_bans enable row level security;
alter table public.user_restrictions enable row level security;
alter table public.verification_requests enable row level security;
alter table public.verification_documents enable row level security;
alter table public.user_reports enable row level security;
alter table public.user_appeals enable row level security;

revoke all on public.admin_roles,public.admin_audit_logs,public.user_bans,public.user_restrictions,
 public.verification_requests,public.verification_documents,public.user_reports,public.user_appeals from anon,authenticated;
grant select on public.admin_roles,public.admin_audit_logs,public.user_bans,public.user_restrictions,
 public.verification_requests,public.verification_documents,public.user_reports,public.user_appeals to authenticated;
grant insert on public.verification_requests,public.verification_documents,public.user_reports,public.user_appeals to authenticated;

drop policy if exists admin_roles_read on public.admin_roles;
create policy admin_roles_read on public.admin_roles for select to authenticated
using(user_id=(select auth.uid()) or (select private.has_uvs_admin_role(array['super_admin'])));
drop policy if exists admin_roles_manage on public.admin_roles;
create policy admin_roles_manage on public.admin_roles for all to authenticated
using((select private.has_uvs_admin_role(array['super_admin'])))
with check((select private.has_uvs_admin_role(array['super_admin'])));
drop policy if exists admin_audit_read on public.admin_audit_logs;
create policy admin_audit_read on public.admin_audit_logs for select to authenticated
using((select private.has_uvs_admin_role(array['super_admin','moderator'])));
drop policy if exists user_bans_read on public.user_bans;
create policy user_bans_read on public.user_bans for select to authenticated
using((select private.has_uvs_admin_role(array['super_admin','moderator','support'])));
drop policy if exists user_restrictions_read on public.user_restrictions;
create policy user_restrictions_read on public.user_restrictions for select to authenticated
using((select private.has_uvs_admin_role(array['super_admin','moderator'])));
drop policy if exists verification_requests_read on public.verification_requests;
create policy verification_requests_read on public.verification_requests for select to authenticated
using(user_id=(select auth.uid()) or (select private.has_uvs_admin_role(array['super_admin','verifier'])));
drop policy if exists verification_requests_insert on public.verification_requests;
create policy verification_requests_insert on public.verification_requests for insert to authenticated
with check(user_id=(select auth.uid()));
drop policy if exists verification_documents_read on public.verification_documents;
create policy verification_documents_read on public.verification_documents for select to authenticated
using(user_id=(select auth.uid()) or (select private.has_uvs_admin_role(array['super_admin','verifier'])));
drop policy if exists verification_documents_insert on public.verification_documents;
create policy verification_documents_insert on public.verification_documents for insert to authenticated
with check(user_id=(select auth.uid()) and exists(select 1 from public.verification_requests r where r.id=request_id and r.user_id=(select auth.uid())));
drop policy if exists user_reports_read on public.user_reports;
create policy user_reports_read on public.user_reports for select to authenticated
using(reporter_id=(select auth.uid()) or (select private.has_uvs_admin_role(array['super_admin','moderator','support'])));
drop policy if exists user_reports_insert on public.user_reports;
create policy user_reports_insert on public.user_reports for insert to authenticated with check(reporter_id=(select auth.uid()));
drop policy if exists user_appeals_read on public.user_appeals;
create policy user_appeals_read on public.user_appeals for select to authenticated
using(user_id=(select auth.uid()) or (select private.has_uvs_admin_role(array['super_admin','moderator','support'])));
drop policy if exists user_appeals_insert on public.user_appeals;
create policy user_appeals_insert on public.user_appeals for insert to authenticated with check(user_id=(select auth.uid()));

-- Ban gate is restrictive: it combines with existing policies and blocks direct API bypass.
do $$ declare t text; begin
 foreach t in array array['profiles','contact_requests','user_blocks','conversations','conversation_members','messages','message_reactions','notifications','device_tokens'] loop
  execute format('drop policy if exists uvs_ban_gate on public.%I',t);
  execute format('create policy uvs_ban_gate on public.%I as restrictive for all to authenticated using (not (select private.is_uvs_user_banned())) with check (not (select private.is_uvs_user_banned()))',t);
 end loop;
end $$;

insert into storage.buckets(id,name,public) values('uvs-verification-documents','uvs-verification-documents',false)
on conflict(id) do update set public=false;
drop policy if exists uvs_verification_upload_own on storage.objects;
create policy uvs_verification_upload_own on storage.objects for insert to authenticated
with check(bucket_id='uvs-verification-documents' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists uvs_verification_read_own_admin on storage.objects;
create policy uvs_verification_read_own_admin on storage.objects for select to authenticated
using(bucket_id='uvs-verification-documents' and ((storage.foldername(name))[1]=(select auth.uid())::text or (select private.has_uvs_admin_role(array['super_admin','verifier']))));

create or replace function public.admin_apply_ban(p_user_id uuid,p_reason text,p_expires_at timestamptz default null)
returns uuid language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); result_id uuid;
begin
 if actor is null or not private.has_uvs_admin_role(array['super_admin','moderator']) then raise exception 'not_authorized' using errcode='42501'; end if;
 if p_user_id is null or p_user_id=actor or length(trim(coalesce(p_reason,'')))<3 then raise exception 'invalid_ban_request' using errcode='22023'; end if;
 if exists(select 1 from public.admin_roles a where a.user_id=p_user_id and a.role='super_admin' and a.is_active) then raise exception 'cannot_ban_super_admin' using errcode='42501'; end if;
 insert into public.user_bans(user_id,banned_by,reason,expires_at) values(p_user_id,actor,trim(p_reason),p_expires_at) returning id into result_id;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,target_record_id,reason) values(actor,'user.ban',p_user_id,result_id,trim(p_reason));
 return result_id;
end $$;

create or replace function public.admin_lift_ban(p_ban_id uuid,p_reason text)
returns boolean language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); target uuid;
begin
 if actor is null or not private.has_uvs_admin_role(array['super_admin','moderator']) then raise exception 'not_authorized' using errcode='42501'; end if;
 update public.user_bans set is_active=false,lifted_by=actor,lifted_at=now() where id=p_ban_id and is_active returning user_id into target;
 if target is null then return false; end if;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,target_record_id,reason) values(actor,'user.unban',target,p_ban_id,coalesce(p_reason,''));
 return true;
end $$;

create or replace function public.admin_review_verification(p_request_id uuid,p_decision text,p_reason text)
returns boolean language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); target uuid; applicant text;
begin
 if actor is null or not private.has_uvs_admin_role(array['super_admin','verifier']) then raise exception 'not_authorized' using errcode='42501'; end if;
 if p_decision not in ('reviewing','needs_info','approved','rejected') then raise exception 'invalid_decision' using errcode='22023'; end if;
 update public.verification_requests set status=p_decision,reviewer_id=actor,reviewer_reason=p_reason,
 reviewed_at=case when p_decision in ('approved','rejected') then now() else null end,updated_at=now()
 where id=p_request_id returning user_id,applicant_type into target,applicant;
 if target is null then return false; end if;
 if p_decision='approved' then update public.profiles set verification_status=case when applicant='individual' then 'verified_individual' else 'verified_business' end,verified_at=now() where id=target;
 elsif p_decision='rejected' then update public.profiles set verification_status='unverified',verified_at=null where id=target; end if;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,target_record_id,reason) values(actor,'verification.'||p_decision,target,p_request_id,coalesce(p_reason,''));
 return true;
end $$;

create or replace function public.admin_resolve_report(p_report_id uuid,p_status text,p_resolution text)
returns boolean language plpgsql security definer set search_path=''
as $$
declare actor uuid:=auth.uid(); target uuid;
begin
 if actor is null or not private.has_uvs_admin_role(array['super_admin','moderator','support']) then raise exception 'not_authorized' using errcode='42501'; end if;
 if p_status not in ('reviewing','resolved','dismissed') then raise exception 'invalid_report_status' using errcode='22023'; end if;
 update public.user_reports set status=p_status,assigned_to=coalesce(assigned_to,actor),resolution=p_resolution,
 resolved_by=case when p_status in ('resolved','dismissed') then actor else null end,
 resolved_at=case when p_status in ('resolved','dismissed') then now() else null end
 where id=p_report_id returning target_user_id into target;
 if not found then return false; end if;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,target_record_id,reason) values(actor,'report.'||p_status,target,p_report_id,coalesce(p_resolution,''));
 return true;
end $$;

revoke all on function public.admin_apply_ban(uuid,text,timestamptz) from public,anon;
revoke all on function public.admin_lift_ban(uuid,text) from public,anon;
revoke all on function public.admin_review_verification(uuid,text,text) from public,anon;
revoke all on function public.admin_resolve_report(uuid,text,text) from public,anon;
grant execute on function public.admin_apply_ban(uuid,text,timestamptz) to authenticated;
grant execute on function public.admin_lift_ban(uuid,text) to authenticated;
grant execute on function public.admin_review_verification(uuid,text,text) to authenticated;
grant execute on function public.admin_resolve_report(uuid,text,text) to authenticated;
