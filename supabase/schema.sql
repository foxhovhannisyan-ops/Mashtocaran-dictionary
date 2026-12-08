-- Mashtocaran schema (applied to Supabase project cjqbdqgtjlalcjwfzqfc)
create schema if not exists app_private;
revoke all on schema app_private from public,anon,authenticated;
create table public.profiles(id uuid primary key references auth.users(id) on delete cascade,email text unique,display_name text,role text not null default 'contributor' check(role in('admin','contributor')),can_add boolean not null default false,can_edit boolean not null default false,can_delete boolean not null default false,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table public.entries(id uuid primary key default gen_random_uuid(),term text not null,definition text not null,grade smallint not null check(grade in(10,11,12)),kind text not null check(kind in('word','phrase')),created_by uuid references public.profiles(id) on delete set null,updated_by uuid references public.profiles(id) on delete set null,elapsed_seconds integer check(elapsed_seconds is null or elapsed_seconds>=0),created_at timestamptz not null default now(),updated_at timestamptz not null default now(),deleted_at timestamptz,deleted_by uuid references public.profiles(id) on delete set null);
create table public.search_logs(id bigint generated always as identity primary key,query text not null,grade smallint check(grade is null or grade in(10,11,12)),kind text check(kind is null or kind in('word','phrase')),searched_at timestamptz not null default now());
create table public.audit_logs(id bigint generated always as identity primary key,actor_id uuid references public.profiles(id) on delete set null,action text not null,entry_id uuid,details jsonb not null default '{}'::jsonb,created_at timestamptz not null default now());
create index entries_grade_kind_idx on public.entries(grade,kind) where deleted_at is null;
create index search_logs_date_idx on public.search_logs(searched_at desc);
create or replace function app_private.is_admin() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'); $$;
create or replace function app_private.can_add_entries() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and (p.role='admin' or p.can_add)); $$;
create or replace function app_private.can_edit_entries() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and (p.role='admin' or p.can_edit)); $$;
create or replace function app_private.can_delete_entries() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.profiles p where p.id=(select auth.uid()) and (p.role='admin' or p.can_delete)); $$;
grant usage on schema app_private to authenticated;
grant execute on function app_private.is_admin(),app_private.can_add_entries(),app_private.can_edit_entries(),app_private.can_delete_entries() to authenticated;
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.profiles(id,email,display_name) values(new.id,new.email,coalesce(new.raw_user_meta_data->>'display_name',''),false) on conflict(id) do update set email=excluded.email; return new; end; $$;
revoke all on function public.handle_new_user() from public,anon,authenticated;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
create or replace function public.set_updated_at() returns trigger language plpgsql set search_path='' as $$ begin new.updated_at=now(); return new; end; $$;
create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
create trigger entries_updated_at before update on public.entries for each row execute function public.set_updated_at();
alter table public.profiles enable row level security;alter table public.entries enable row level security;alter table public.search_logs enable row level security;alter table public.audit_logs enable row level security;
create policy profiles_select_self_or_admin on public.profiles for select to authenticated using(id=(select auth.uid()) or (select app_private.is_admin()));
create policy profiles_admin_update on public.profiles for update to authenticated using((select app_private.is_admin())) with check((select app_private.is_admin()));
create policy entries_public_read_active on public.entries for select to anon,authenticated using(deleted_at is null or (select app_private.is_admin()));
create policy entries_add_by_permission on public.entries for insert to authenticated with check((select app_private.can_add_entries()) and created_by=(select auth.uid()) and deleted_at is null);
create policy entries_edit_by_permission on public.entries for update to authenticated using((select app_private.is_admin()) or ((select app_private.can_edit_entries()) and created_by=(select auth.uid()) and deleted_at is null) ) with check((select app_private.is_admin()) or (created_by=(select auth.uid()) and (((select app_private.can_edit_entries()) and deleted_at is null) or ((select app_private.can_delete_entries()) and deleted_at is not null))));
create policy entries_admin_permanent_delete on public.entries for delete to authenticated using((select app_private.is_admin()));
create policy search_logs_public_insert on public.search_logs for insert to anon,authenticated with check(length(trim(query)) between 1 and 300);
create policy search_logs_admin_read on public.search_logs for select to authenticated using((select app_private.is_admin()));
create policy audit_logs_admin_read on public.audit_logs for select to authenticated using((select app_private.is_admin()));
create policy audit_logs_authenticated_insert on public.audit_logs for insert to authenticated with check(actor_id=(select auth.uid()));
grant select on public.entries to anon,authenticated;grant insert,update,delete on public.entries to authenticated;grant select,update on public.profiles to authenticated;grant insert,select on public.search_logs to anon,authenticated;grant select,insert on public.audit_logs to authenticated;
create or replace function public.admin_dashboard_stats() returns jsonb language plpgsql stable security invoker set search_path='' as $$ declare result jsonb;begin if not(select app_private.is_admin()) then raise exception 'admin_only';end if;select jsonb_build_object('active_entries',(select count(*) from public.entries where deleted_at is null),'deleted_entries',(select count(*) from public.entries where deleted_at is not null),'words',(select count(*) from public.entries where deleted_at is null and kind='word'),'phrases',(select count(*) from public.entries where deleted_at is null and kind='phrase'),'contributors',(select count(*) from public.profiles where role='contributor'),'top_searches',coalesce((select jsonb_agg(x) from(select query,count(*) as searches from public.search_logs group by lower(query),query order by searches desc limit 10)x),'[]'::jsonb),'by_grade',coalesce((select jsonb_agg(x) from(select grade,count(*) as total from public.entries where deleted_at is null group by grade order by grade)x),'[]'::jsonb)) into result;return result;end;$$;
grant execute on function public.admin_dashboard_stats() to authenticated;
create or replace function app_private.soft_delete_entry(entry_id uuid)
returns void language plpgsql security definer set search_path='' as $$
declare target public.entries%rowtype;
begin
 if auth.uid() is null then raise exception 'authentication_required'; end if;
 select * into target from public.entries where id=entry_id and deleted_at is null for update;
 if not found then raise exception 'entry_not_found'; end if;
 if not (select app_private.is_admin()) and not (target.created_by=(select auth.uid()) and (select app_private.can_delete_entries())) then raise exception 'permission_denied'; end if;
 update public.entries set deleted_at=now(),deleted_by=(select auth.uid()),updated_by=(select auth.uid()) where id=entry_id;
end; $$;
grant execute on function app_private.soft_delete_entry(uuid) to authenticated;
create or replace function public.soft_delete_entry(entry_id uuid)
returns void language sql security invoker set search_path='' as $$ select app_private.soft_delete_entry(entry_id); $$;
revoke all on function public.soft_delete_entry(uuid) from public,anon;
grant execute on function public.soft_delete_entry(uuid) to authenticated;
