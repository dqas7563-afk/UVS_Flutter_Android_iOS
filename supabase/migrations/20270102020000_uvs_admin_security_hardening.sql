-- Security hardening: make public RPCs invoker-rights and enforce writes with RLS.
-- Keep only the small authorization/profile helper functions SECURITY DEFINER in private schema.

grant insert, update, delete on public.admin_roles to authenticated;
grant insert, update on public.user_bans to authenticated;
grant update on public.verification_requests, public.user_reports to authenticated;
grant insert on public.admin_audit_logs to authenticated;

drop policy if exists user_bans_insert_admin on public.user_bans;
create policy user_bans_insert_admin on public.user_bans for insert to authenticated
with check ((select private.has_uvs_admin_role(array['super_admin','moderator'])));
drop policy if exists user_bans_update_admin on public.user_bans;
create policy user_bans_update_admin on public.user_bans for update to authenticated
using ((select private.has_uvs_admin_role(array['super_admin','moderator'])))
with check ((select private.has_uvs_admin_role(array['super_admin','moderator'])));

drop policy if exists verification_requests_update_admin on public.verification_requests;
create policy verification_requests_update_admin on public.verification_requests for update to authenticated
using ((select private.has_uvs_admin_role(array['super_admin','verifier'])))
with check ((select private.has_uvs_admin_role(array['super_admin','verifier'])));

drop policy if exists user_reports_update_admin on public.user_reports;
create policy user_reports_update_admin on public.user_reports for update to authenticated
using ((select private.has_uvs_admin_role(array['super_admin','moderator','support'])))
with check ((select private.has_uvs_admin_role(array['super_admin','moderator','support'])));

drop policy if exists admin_audit_insert_admin on public.admin_audit_logs;
create policy admin_audit_insert_admin on public.admin_audit_logs for insert to authenticated
with check (actor_id=(select auth.uid()) and (select private.has_uvs_admin_role(array['super_admin','moderator','verifier','support'])));

-- Users may edit ordinary profile fields, but never their own verification state.
revoke update on public.profiles from authenticated;
grant update (username,display_name,avatar_path,bio,last_seen_at,updated_at) on public.profiles to authenticated;

create or replace function private.set_uvs_profile_verification(p_user_id uuid,p_status text)
returns void language plpgsql security definer set search_path=''
as $$
begin
  if not private.has_uvs_admin_role(array['super_admin','verifier']) then
    raise exception 'not_authorized' using errcode='42501';
  end if;
  if p_status not in ('unverified','verified_individual','verified_business') then
    raise exception 'invalid_verification_status' using errcode='22023';
  end if;
  update public.profiles set verification_status=p_status,
    verified_at=case when p_status='unverified' then null else now() end
  where id=p_user_id;
end $$;
revoke all on function private.set_uvs_profile_verification(uuid,text) from public,anon;
grant execute on function private.set_uvs_profile_verification(uuid,text) to authenticated;

create or replace function public.admin_apply_ban(p_user_id uuid,p_reason text,p_expires_at timestamptz default null)
returns uuid language plpgsql security invoker set search_path=''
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
returns boolean language plpgsql security invoker set search_path=''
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
returns boolean language plpgsql security invoker set search_path=''
as $$
declare actor uuid:=auth.uid(); target uuid; applicant text;
begin
 if actor is null or not private.has_uvs_admin_role(array['super_admin','verifier']) then raise exception 'not_authorized' using errcode='42501'; end if;
 if p_decision not in ('reviewing','needs_info','approved','rejected') then raise exception 'invalid_decision' using errcode='22023'; end if;
 update public.verification_requests set status=p_decision,reviewer_id=actor,reviewer_reason=p_reason,
 reviewed_at=case when p_decision in ('approved','rejected') then now() else null end,updated_at=now()
 where id=p_request_id returning user_id,applicant_type into target,applicant;
 if target is null then return false; end if;
 if p_decision='approved' then
   perform private.set_uvs_profile_verification(target,case when applicant='individual' then 'verified_individual' else 'verified_business' end);
 elsif p_decision='rejected' then
   perform private.set_uvs_profile_verification(target,'unverified');
 end if;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,target_record_id,reason) values(actor,'verification.'||p_decision,target,p_request_id,coalesce(p_reason,''));
 return true;
end $$;

create or replace function public.admin_resolve_report(p_report_id uuid,p_status text,p_resolution text)
returns boolean language plpgsql security invoker set search_path=''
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
