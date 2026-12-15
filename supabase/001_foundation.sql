begin;
create table public.shops (id text primary key, name text not null, daily_target numeric(12,2) not null default 12000 check(daily_target>=0));
insert into public.shops(id,name) values ('dharga','Dharga'),('muneeshwar','Muneeshwar Nagar');
create table public.managers (user_id uuid primary key references auth.users(id));
create table public.employees (id uuid primary key default gen_random_uuid(), name text not null check(length(trim(name))>0), shop_id text not null references public.shops(id), monthly_salary numeric(12,2) not null default 0 check(monthly_salary>=0), active boolean not null default true);
create table public.attendance (employee_id uuid references public.employees(id), work_date date not null, shop_id text not null references public.shops(id), status text not null check(status in ('Present','Absent','Half day','Paid leave','Unpaid leave','Weekly off')), notes text not null default '', updated_at timestamptz not null default now(), primary key(employee_id,work_date));
create table public.daily_closing (shop_id text references public.shops(id), work_date date not null, cash numeric(12,2) not null default 0 check(cash>=0), upi numeric(12,2) not null default 0 check(upi>=0), card numeric(12,2) not null default 0 check(card>=0), credit numeric(12,2) not null default 0 check(credit>=0), primary key(shop_id,work_date));
alter table public.managers enable row level security;
create function public.is_pnv_manager() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.managers where user_id=auth.uid()) $$;
revoke all on function public.is_pnv_manager() from public;
grant execute on function public.is_pnv_manager() to authenticated;
do $$ declare t text; begin foreach t in array array['shops','employees','attendance','daily_closing'] loop
execute format('alter table public.%I enable row level security',t);
execute format('create policy manager_access on public.%I for all to authenticated using (public.is_pnv_manager()) with check (public.is_pnv_manager())',t);
end loop; end $$;
commit;
