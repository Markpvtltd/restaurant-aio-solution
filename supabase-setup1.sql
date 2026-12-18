-- Run this ONCE in Supabase > SQL Editor > New query > Run
create extension if not exists pgcrypto;

create table developers(email text primary key);
create table restaurants(
  id uuid primary key default gen_random_uuid(),
  slug text unique not null check (slug ~ '^[a-z0-9-]{2,40}$'),
  name text not null, tagline text default '', theme int default 0,
  owner_email text not null, active boolean default true, created_at timestamptz default now());
create table dishes(
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references restaurants on delete cascade,
  name text not null, category text default 'Menu', description text default '',
  price numeric not null check (price >= 0), img text, off boolean default false, created_at timestamptz default now());
create table customers(
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references restaurants on delete cascade,
  name text not null, phone text not null, created_at timestamptz default now(),
  unique (restaurant_id, phone));
create table orders(
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references restaurants on delete cascade,
  no int not null, items jsonb not null, total numeric not null, tbl text, note text,
  name text not null, phone text not null,
  status text not null default 'new' check (status in ('new','prep','ready','done')),
  created_at timestamptz default now());
create index on dishes(restaurant_id); create index on orders(restaurant_id, created_at);

-- helpers
create function jwt_email() returns text language sql stable as $$ select lower(coalesce(auth.jwt()->>'email','')) $$;
create function is_dev() returns boolean language sql stable security definer set search_path=public as
$$ select exists(select 1 from developers where lower(email)=jwt_email()) $$;
create function am_dev() returns boolean language sql stable as $$ select is_dev() $$;
create function can_manage(rid uuid) returns boolean language sql stable security definer set search_path=public as
$$ select is_dev() or exists(select 1 from restaurants where id=rid and lower(owner_email)=jwt_email()) $$;
create function is_active(rid uuid) returns boolean language sql stable security definer set search_path=public as
$$ select exists(select 1 from restaurants where id=rid and active) $$;

-- max 100 dishes per restaurant
create function dish_limit() returns trigger language plpgsql as
$$ begin if (select count(*) from dishes where restaurant_id=new.restaurant_id)>=100 then raise exception 'Maximum 100 dishes'; end if; return new; end $$;
create trigger t_dish_limit before insert on dishes for each row execute function dish_limit();

-- security: row level security
alter table developers enable row level security;
alter table restaurants enable row level security;
alter table dishes enable row level security;
alter table customers enable row level security;
alter table orders enable row level security;

create policy r_sel on restaurants for select using (can_manage(id));
create policy r_ins on restaurants for insert with check (is_dev());
create policy r_upd on restaurants for update using (is_dev());
create policy r_del on restaurants for delete using (is_dev());
create policy d_sel on dishes for select using (is_active(restaurant_id) or can_manage(restaurant_id));
create policy d_ins on dishes for insert with check (can_manage(restaurant_id));
create policy d_upd on dishes for update using (can_manage(restaurant_id));
create policy d_del on dishes for delete using (can_manage(restaurant_id));
create policy c_sel on customers for select using (can_manage(restaurant_id));
create policy o_sel on orders for select using (can_manage(restaurant_id));
create policy o_upd on orders for update using (can_manage(restaurant_id));

-- public (safe) view for customers: no owner email
create view restaurants_public as select id, slug, name, tagline, theme from restaurants where active;
grant select on restaurants_public to anon, authenticated;

-- customers place orders ONLY through this function (prices come from the database, not the browser)
create function place_order(p_slug text, p_name text, p_phone text, p_table text, p_note text, p_items jsonb)
returns json language plpgsql security definer set search_path=public as $$
declare rid uuid; its jsonb; tot numeric; n int; oid uuid;
begin
  select id into rid from restaurants where slug=p_slug and active;
  if rid is null then raise exception 'Restaurant not found'; end if;
  if length(trim(coalesce(p_name,''))) not between 1 and 60 or coalesce(p_phone,'') !~ '^[0-9]{10,13}$' then raise exception 'Invalid name or phone'; end if;
  if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items) not between 1 and 50 then raise exception 'Invalid order'; end if;
  select jsonb_agg(jsonb_build_object('n',d.name,'q',x.q,'p',d.price)), sum(d.price*x.q) into its, tot
  from (select (e->>'id')::uuid did, least(greatest((e->>'q')::int,1),50) q from jsonb_array_elements(p_items) e) x
  join dishes d on d.id=x.did and d.restaurant_id=rid and not d.off;
  if its is null or jsonb_array_length(its)<>jsonb_array_length(p_items) then raise exception 'Some items are no longer available'; end if;
  perform pg_advisory_xact_lock(hashtext(rid::text));
  select coalesce(max(no),0)+1 into n from orders where restaurant_id=rid
    and created_at >= (date_trunc('day', now() at time zone 'Asia/Karachi') at time zone 'Asia/Karachi');
  insert into customers(restaurant_id,name,phone) values (rid,trim(p_name),p_phone)
    on conflict (restaurant_id,phone) do update set name=excluded.name;
  insert into orders(restaurant_id,no,items,total,tbl,note,name,phone)
    values (rid,n,its,tot,left(p_table,20),left(p_note,300),trim(p_name),p_phone) returning id into oid;
  return json_build_object('id',oid,'no',n);
end $$;

create function get_order_status(p_ids uuid[]) returns table(id uuid, no int, status text, total numeric)
language sql security definer set search_path=public as
$$ select id,no,status,total from orders where id = any(p_ids) limit 20 $$;

-- live updates for the kitchen screen
alter publication supabase_realtime add table orders;

-- dish photos
insert into storage.buckets(id,name,public) values('dishes','dishes',true) on conflict do nothing;
create policy s_ins on storage.objects for insert to authenticated with check (bucket_id='dishes' and can_manage(((storage.foldername(name))[1])::uuid));
create policy s_upd on storage.objects for update to authenticated using (bucket_id='dishes' and can_manage(((storage.foldername(name))[1])::uuid));
create policy s_del on storage.objects for delete to authenticated using (bucket_id='dishes' and can_manage(((storage.foldername(name))[1])::uuid));

-- !!! CHANGE THIS to YOUR email (the one you will log in with at /admin) !!!
insert into developers(email) values ('admin@marksolution.com');
