begin;
create table public.salary_advances (
 id uuid primary key default gen_random_uuid(),
 employee_id uuid not null references public.employees(id),
 issued_on date not null,
 amount numeric(12,2) not null check(amount>0),
 first_month date not null check(extract(day from first_month)=1),
 installments integer not null check(installments between 1 and 60),
 notes text not null default '',
 created_at timestamptz not null default now(),
 check(first_month>=date_trunc('month',issued_on)::date)
);
create table public.payroll_payments (
 id uuid primary key default gen_random_uuid(),
 employee_id uuid not null references public.employees(id),
 payroll_month date not null check(extract(day from payroll_month)=1),
 paid_on date not null,
 amount numeric(12,2) not null check(amount>0),
 method text not null check(method in ('Cash','UPI','Bank transfer')),
 notes text not null default '',
 created_at timestamptz not null default now()
);
create table public.advance_recoveries (
 advance_id uuid not null references public.salary_advances(id),
 payroll_month date not null check(extract(day from payroll_month)=1),
 amount numeric(12,2) not null check(amount>0),
 primary key(advance_id,payroll_month)
);
do $$ declare t text; begin foreach t in array array['salary_advances','payroll_payments','advance_recoveries'] loop
execute format('alter table public.%I enable row level security',t);
execute format('create policy manager_read on public.%I for select to authenticated using (public.is_pnv_manager())',t);
end loop; end $$;
create policy manager_insert on public.salary_advances for insert to authenticated with check(public.is_pnv_manager());
create policy manager_insert on public.payroll_payments for insert to authenticated with check(public.is_pnv_manager());
create function public.record_advance_recovery(p_advance uuid,p_month date,p_amount numeric) returns void language plpgsql security definer set search_path='' as $$
declare a public.salary_advances%rowtype; recovered numeric;
begin
if not public.is_pnv_manager() then raise exception 'Manager permission required'; end if;
select * into strict a from public.salary_advances where id=p_advance for update;
if p_month<a.first_month or extract(day from p_month)<>1 or p_amount<=0 or p_amount<>round(p_amount,2) then raise exception 'Invalid recovery'; end if;
select coalesce(sum(amount),0) into recovered from public.advance_recoveries where advance_id=p_advance;
if recovered+p_amount>a.amount then raise exception 'Recovery exceeds outstanding advance'; end if;
insert into public.advance_recoveries values(p_advance,p_month,p_amount);
end $$;
revoke all on function public.record_advance_recovery(uuid,date,numeric) from public;
grant execute on function public.record_advance_recovery(uuid,date,numeric) to authenticated;
commit;
