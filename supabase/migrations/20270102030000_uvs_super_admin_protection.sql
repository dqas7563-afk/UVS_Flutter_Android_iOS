-- Ensure moderators cannot target a super-admin even though admin_roles is RLS-filtered.
create or replace function private.is_uvs_super_admin(p_user_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.admin_roles a
   where a.user_id=p_user_id and a.role='super_admin' and a.is_active);
$$;
revoke all on function private.is_uvs_super_admin(uuid) from public,anon;
grant execute on function private.is_uvs_super_admin(uuid) to authenticated;

create or replace function public.admin_apply_ban(p_user_id uuid,p_reason text,p_expires_at timestamptz default null)
returns uuid language plpgsql security invoker set search_path=''
as $$
declare actor uuid:=auth.uid(); result_id uuid;
begin
 if actor is null or not private.has_uvs_admin_role(array['super_admin','moderator']) then
   raise exception 'not_authorized' using errcode='42501';
 end if;
 if p_user_id is null or p_user_id=actor or length(trim(coalesce(p_reason,'')))<3 then
   raise exception 'invalid_ban_request' using errcode='22023';
 end if;
 if private.is_uvs_super_admin(p_user_id) then
   raise exception 'cannot_ban_super_admin' using errcode='42501';
 end if;
 insert into public.user_bans(user_id,banned_by,reason,expires_at)
 values(p_user_id,actor,trim(p_reason),p_expires_at) returning id into result_id;
 insert into public.admin_audit_logs(actor_id,action,target_user_id,target_record_id,reason)
 values(actor,'user.ban',p_user_id,result_id,trim(p_reason));
 return result_id;
end $$;
revoke all on function public.admin_apply_ban(uuid,text,timestamptz) from public,anon;
grant execute on function public.admin_apply_ban(uuid,text,timestamptz) to authenticated;
