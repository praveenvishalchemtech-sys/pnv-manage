begin;
create table public.inventory_products (
 id uuid primary key default gen_random_uuid(),
 sku text not null unique check(length(trim(sku))>0),
 name text not null check(length(trim(name))>0),
 category text not null default '',
 unit text not null default 'pcs',
 selling_price numeric(12,2) not null default 0 check(selling_price>=0),
 active boolean not null default true
);
create table public.inventory_batches (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.inventory_products(id),
 shop_id text not null references public.shops(id),
 batch_code text not null,
 expiry_date date,
 received_on date not null default current_date,
 unit_cost numeric(12,2) not null check(unit_cost>=0)
);
create table public.inventory_movements (
 id uuid primary key default gen_random_uuid(),
 batch_id uuid not null references public.inventory_batches(id),
 quantity numeric(14,3) not null check(quantity<>0),
 movement_type text not null check(movement_type in ('Opening','Purchase','Sale','Transfer in','Transfer out','Damage','Adjustment')),
 reference text not null,
 created_at timestamptz not null default now(),
 unique(batch_id,movement_type,reference),
 check((movement_type in ('Opening','Purchase','Transfer in') and quantity>0) or (movement_type in ('Sale','Transfer out','Damage') and quantity<0) or movement_type='Adjustment')
);
do $$ declare t text; begin foreach t in array array['inventory_products','inventory_batches','inventory_movements'] loop
execute format('alter table public.%I enable row level security',t);
execute format('create policy manager_read on public.%I for select to authenticated using(public.is_pnv_manager())',t);
end loop; end $$;
create policy manager_product_insert on public.inventory_products for insert to authenticated with check(public.is_pnv_manager());
create policy manager_product_update on public.inventory_products for update to authenticated using(public.is_pnv_manager()) with check(public.is_pnv_manager());
create view public.inventory_batch_balances with (security_invoker=true) as
select b.id,b.product_id,b.shop_id,b.batch_code,b.expiry_date,b.unit_cost,coalesce(sum(m.quantity),0) as quantity
from public.inventory_batches b left join public.inventory_movements m on m.batch_id=b.id group by b.id;
grant select on public.inventory_batch_balances to authenticated;
commit;
