begin;
create table public.stock_receipts (
 id uuid primary key,
 batch_id uuid not null unique references public.inventory_batches(id),
 supplier text not null default '',
 invoice_no text not null default '',
 received_on date not null,
 quantity numeric(14,3) not null check(quantity>0),
 unit_cost numeric(12,2) not null check(unit_cost>=0),
 kind text not null check(kind in ('Opening','Purchase')),
 created_at timestamptz not null default now()
);
alter table public.stock_receipts enable row level security;
create policy manager_read on public.stock_receipts for select to authenticated using(public.is_pnv_manager());
create function public.record_stock_inward(p_id uuid,p_product uuid,p_shop text,p_batch text,p_expiry date,p_date date,p_cost numeric,p_quantity numeric,p_supplier text,p_invoice text,p_kind text)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare b uuid;
begin
 if not coalesce(public.is_pnv_manager(),false) then raise exception 'Access denied'; end if;
 if p_id is null or p_quantity is null or p_quantity<=0 or p_cost is null or p_cost<0 or p_kind is null or p_kind not in ('Opening','Purchase') or p_date is null or nullif(trim(p_batch),'') is null then raise exception 'Invalid stock entry'; end if;
 if not exists(select 1 from public.inventory_products where id=p_product and active) then raise exception 'Product unavailable'; end if;
 if p_kind='Purchase' and nullif(trim(p_supplier),'') is null then raise exception 'Supplier required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,0));
 if exists(select 1 from public.stock_receipts where id=p_id) then raise exception 'Receipt already recorded'; end if;
 insert into public.inventory_batches(product_id,shop_id,batch_code,expiry_date,received_on,unit_cost) values(p_product,p_shop,trim(p_batch),p_expiry,p_date,p_cost) returning id into b;
 insert into public.stock_receipts(id,batch_id,supplier,invoice_no,received_on,quantity,unit_cost,kind) values(p_id,b,coalesce(trim(p_supplier),''),coalesce(trim(p_invoice),''),p_date,p_quantity,p_cost,p_kind);
 insert into public.inventory_movements(batch_id,quantity,movement_type,reference) values(b,p_quantity,p_kind,p_id::text);
 return b;
end; $$;
revoke all on function public.record_stock_inward(uuid,uuid,text,text,date,date,numeric,numeric,text,text,text) from public;
grant execute on function public.record_stock_inward(uuid,uuid,text,text,date,date,numeric,numeric,text,text,text) to authenticated;
commit;
