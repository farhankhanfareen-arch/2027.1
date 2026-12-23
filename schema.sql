create table admins(uid uuid primary key references auth.users on delete cascade);
alter table admins enable row level security;
create policy own on admins for select using (uid = auth.uid());

create table employees(
  id bigint generated always as identity primary key,
  name text not null check (trim(name) <> ''),
  mobile text, address text, photo_url text,
  rate numeric(10,2) not null check (rate >= 0),
  joined date not null default current_date,
  active boolean not null default true);
create unique index on employees (lower(trim(name)));
create unique index on employees (mobile) where mobile <> '';

create table customers(
  id bigint generated always as identity primary key,
  name text not null check (trim(name) <> ''),
  mobile text, address text);
create unique index on customers (lower(trim(name)));

create table works(
  id bigint generated always as identity primary key,
  work_date date not null,
  customer_id bigint not null references customers,
  site text not null, address text, description text,
  bill numeric(12,2) not null default 0 check (bill >= 0));

create table work_lines(
  id bigint generated always as identity primary key,
  work_id bigint not null references works on delete cascade,
  employee_id bigint not null references employees,
  shifts int not null check (shifts between 1 and 10),
  rate numeric(10,2) not null,
  unique(work_id, employee_id));

create table payments(              -- money paid to employees
  id bigint generated always as identity primary key,
  employee_id bigint not null references employees,
  date date not null, amount numeric(12,2) not null check (amount > 0),
  type text not null check (type in ('Advance','Salary')), note text);

create table receipts(              -- money received from customers
  id bigint generated always as identity primary key,
  customer_id bigint not null references customers,
  work_id bigint references works on delete set null,
  from_form boolean not null default false,
  date date not null, amount numeric(12,2) not null check (amount > 0), note text);

create function is_admin() returns boolean language sql stable as
$$ select exists(select 1 from admins where uid = auth.uid()) $$;

do $$ declare t text; begin
  foreach t in array array['employees','customers','works','work_lines','payments','receipts'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy admin on %I for all using (is_admin()) with check (is_admin())', t);
  end loop;
end $$;

-- saves a work entry and its workers in one transaction
create function save_work(p jsonb) returns bigint language plpgsql as $$
declare wid bigint := (p->>'id')::bigint; cid bigint; old jsonb; l jsonb;
begin
  select id into cid from customers where lower(trim(name)) = lower(trim(p->>'customer'));
  if cid is null then
    insert into customers(name) values (trim(p->>'customer')) returning id into cid;
  end if;
  if wid is null then
    insert into works(work_date,customer_id,site,address,description,bill)
    values ((p->>'work_date')::date,cid,p->>'site',p->>'address',p->>'description',(p->>'bill')::numeric)
    returning id into wid;
  else
    update works set work_date=(p->>'work_date')::date, customer_id=cid, site=p->>'site',
      address=p->>'address', description=p->>'description', bill=(p->>'bill')::numeric where id=wid;
  end if;
  -- keep each worker's original rate when an old record is edited
  select coalesce(jsonb_object_agg(employee_id, rate),'{}') into old from work_lines where work_id=wid;
  delete from work_lines where work_id=wid;
  for l in select * from jsonb_array_elements(p->'lines') loop
    insert into work_lines(work_id,employee_id,shifts,rate)
    select wid, id, (l->>'shifts')::int, coalesce((old->>(id::text))::numeric, rate)
    from employees where id=(l->>'employee_id')::bigint;
  end loop;
  update receipts set customer_id=cid where work_id=wid;
  delete from receipts where work_id=wid and from_form;
  if coalesce((p->>'received')::numeric,0) > 0 then
    insert into receipts(customer_id,work_id,from_form,date,amount,note)
    values (cid,wid,true,(p->>'work_date')::date,(p->>'received')::numeric,'With work entry');
  end if;
  return wid;
end $$;

insert into storage.buckets(id,name,public) values ('photos','photos',true);
create policy photo_upload on storage.objects for insert
  with check (bucket_id='photos' and public.is_admin());
