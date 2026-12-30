begin;
create schema pcb;
revoke all on schema pcb from public, anon, authenticated;
create table pcb.members (
 id uuid primary key references auth.users on delete cascade,
 display_name text not null unique check(length(display_name) between 1 and 64),
 role text not null check(role in ('lider','auditor','admin'))
);
create table pcb.files (
 id text primary key, name text not null, created timestamptz default clock_timestamp(),
 owner_id uuid not null, leader text not null, body bytea not null
);
create table pcb.labels (
 id uuid primary key default gen_random_uuid(), file_id text references pcb.files on delete cascade,
 created timestamptz default clock_timestamp(), actor text not null, data jsonb not null,
 unique(file_id,data)
);
create table pcb.events (
 id bigint generated always as identity primary key, created timestamptz default clock_timestamp(),
 actor text not null, owner_id uuid not null, kind text not null, data jsonb not null,
 request_id uuid not null default gen_random_uuid(),unique(owner_id,request_id)
);
alter table pcb.members enable row level security;
alter table pcb.files enable row level security;
alter table pcb.labels enable row level security;
alter table pcb.events enable row level security;

-- Single plant per project. The only application access is this authenticated function.
create function public.pcb_control(op text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 who pcb.members%rowtype; f pcb.files%rowtype; raw bytea; k text; d jsonb;
 result jsonb; label_id uuid; n int:=0;
begin
 select * into who from pcb.members where id=auth.uid();
 if not found then raise exception 'Cuenta sin acceso a la planta'; end if;
 if op='registro' then
   return jsonb_build_object('user',who.display_name,'role',who.role,'files',
     coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name,'created',created,
       'leader',leader,'mine',owner_id=who.id) order by created desc) from pcb.files),'[]'));
 elsif op='excel' then
   select * into f from pcb.files where id=payload->>'id';
   if not found then raise exception 'Falta el Excel original o fue retirado. No se evaluó el PCB.'; end if;
   return jsonb_build_object('name',f.name,'body',encode(f.body,'base64'));
 elsif op='resolver' then
   select data into d from pcb.labels where id=(payload->>'id')::uuid;
   if not found then raise exception 'Ficha retirada o inexistente. Revisa el QR.'; end if;
   return d;
 elsif op='lectura' then
   d:=payload->'datos';
   if jsonb_array_length(d) is distinct from 18 or length(d::text)>64000 then raise exception 'Lectura inválida'; end if;
   perform 1 from pcb.files where id=d->>11 for share;
   if not found then raise exception 'El registro fue retirado'; end if;
   insert into pcb.events(actor,owner_id,kind,data,request_id) values(who.display_name,who.id,'scan',d,(payload->>'uid')::uuid) on conflict do nothing;
   return '{}';
 elsif op='historial' and who.role='admin' then
   select jsonb_build_object('lecturas',coalesce(jsonb_agg(rowdata order by id desc) filter(where kind='scan'),'[]'),
      'retiros',coalesce(jsonb_agg(rowdata order by id desc) filter(where kind='remove'),'[]'),
      'fichas',coalesce(jsonb_agg(rowdata order by id desc) filter(where kind='label'),'[]'))
   into result from (select id,kind,jsonb_build_array(created,actor,data) rowdata,
       row_number() over(partition by kind order by id desc) rn from pcb.events) h where rn<=500;
   return result;
 end if;
 if who.role not in ('lider','admin') then raise exception 'Sin permiso para modificar inventarios'; end if;
 if op='subir' then
   raw:=decode(payload->>'body','base64');
   if octet_length(raw)>8388608 or substring(raw from 1 for 4)<>decode('504b0304','hex')
      or length(payload->>'name')>230 or (payload->>'name')!~* '[.]xls[xm]$' then raise exception 'Revisa formato y límite de 8 MiB'; end if;
   k:=upper(encode(sha256(raw),'hex'));
   insert into pcb.files(id,name,owner_id,leader,body) values(k,payload->>'name',who.id,who.display_name,raw) on conflict do nothing;
   get diagnostics n=row_count;
   return jsonb_build_object('id',k,'added',n,'owner',(select leader from pcb.files where id=k));
 elsif op='ficha' then
   d:=payload->'datos';
   if jsonb_array_length(d) is distinct from 8 or jsonb_typeof(d->2)<>'array' or length(d::text)>1900 then raise exception 'Ficha inválida o demasiado larga'; end if;
   insert into pcb.labels(file_id,actor,data) values(d->>0,who.display_name,d)
     on conflict(file_id,data) do update set data=excluded.data returning id into label_id;
   insert into pcb.events(actor,owner_id,kind,data) values(who.display_name,who.id,'label',d);
   return jsonb_build_object('id',label_id);
 elsif op='retirar' then
   for d in select value from jsonb_array_elements(payload) order by value->>'id' loop
     delete from pcb.files where id=d->>'id' and created=(d->>'created')::timestamptz
       and (owner_id=who.id or who.role='admin');
     if not found then raise exception 'Sin permiso o versión modificada. Actualiza el registro.'; end if;
     insert into pcb.events(actor,owner_id,kind,data) values(who.display_name,who.id,'remove',d->'id');
     n:=n+1;
   end loop;
   return jsonb_build_object('removed',n);
 end if;
 raise exception 'Operación no autorizada';
end $$;
revoke all on function public.pcb_control(text,jsonb) from public,anon;
grant execute on function public.pcb_control(text,jsonb) to authenticated;
commit;
