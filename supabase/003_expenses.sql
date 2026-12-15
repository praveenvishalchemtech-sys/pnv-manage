begin;
create table public.shop_expenses (
 id uuid primary key default gen_random_uuid(),
 shop_id text not null references public.shops(id),
 expense_date date not null,
 category text not null check(category in ('Rent','Electricity','Transport','Maintenance','Packing','Cleaning','Marketing','Miscellaneous')),
 amount numeric(12,2) not null check(amount>0),
 method text not null check(method in ('Cash','UPI','Card','Bank transfer')),
 notes text not null default '',
 created_at timestamptz not null default now()
);
create index shop_expenses_date_idx on public.shop_expenses(shop_id,expense_date);
alter table public.shop_expenses enable row level security;
create policy manager_read on public.shop_expenses for select to authenticated using(public.is_pnv_manager());
create policy manager_insert on public.shop_expenses for insert to authenticated with check(public.is_pnv_manager());
commit;
