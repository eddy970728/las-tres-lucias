-- 11: Menú del día / combos (desactivable), Reservas de mesa (desactivable), copia de seguridad semanal
-- LunaDoggyBru Studios

-- ===== Ajustes =====
alter table public.settings
  add column if not exists menu_dia_activo boolean not null default false,
  add column if not exists menu_dia_titulo text not null default 'Menú del día',
  add column if not exists reservas_activo boolean not null default false,
  add column if not exists reservas_max_personas int not null default 12,
  add column if not exists reservas_aviso text,
  add column if not exists ultima_copia timestamptz;

-- ===== Menú del día / combos =====
alter table public.menu_items
  add column if not exists del_dia boolean not null default false,
  add column if not exists incluye text;

-- ===== Reservas =====
create table if not exists public.reservas (
  id uuid primary key default gen_random_uuid(),
  numero bigint generated always as identity,
  nombre text not null,
  contacto text not null,
  fecha date not null,
  hora time not null,
  personas int not null check (personas between 1 and 60),
  nota text,
  estado text not null default 'pendiente' check (estado in ('pendiente','confirmada','rechazada','cancelada')),
  respuesta text,
  device text,
  atendida_por text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists reservas_fecha_idx on public.reservas (fecha);
create index if not exists reservas_device_idx on public.reservas (device);
alter table public.reservas enable row level security;
drop policy if exists reservas_staff_sel on public.reservas;
create policy reservas_staff_sel on public.reservas for select to authenticated using ((select public.is_staff()));
drop policy if exists reservas_staff_upd on public.reservas;
create policy reservas_staff_upd on public.reservas for update to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
drop policy if exists reservas_admin_del on public.reservas;
create policy reservas_admin_del on public.reservas for delete to authenticated using ((select public.is_admin()));

-- El cliente pide una reserva
create or replace function public.pedir_reserva(p_nombre text, p_contacto text, p_fecha date, p_hora time, p_personas int, p_nota text, p_device text)
returns table(id uuid, numero bigint)
language plpgsql security definer set search_path = public as $$
declare v_set public.settings%rowtype; v_r public.reservas%rowtype; v_hoy date := public.hoy_cuba();
begin
  select * into v_set from public.settings s where s.id = 1;
  if not v_set.reservas_activo then raise exception 'Las reservas no están disponibles en este momento'; end if;
  p_nombre   := nullif(left(btrim(coalesce(p_nombre, '')), 60), '');
  p_contacto := nullif(left(btrim(coalesce(p_contacto, '')), 40), '');
  p_nota     := nullif(left(btrim(coalesce(p_nota, '')), 200), '');
  p_device   := nullif(left(btrim(coalesce(p_device, '')), 64), '');
  if p_nombre is null then raise exception 'Escribe tu nombre'; end if;
  if p_contacto is null or length(regexp_replace(p_contacto, '\D', '', 'g')) < 7 then raise exception 'Escribe un teléfono o WhatsApp válido'; end if;
  if p_device is null then raise exception 'No se pudo identificar el dispositivo. Recarga la página.'; end if;
  if p_fecha is null or p_hora is null then raise exception 'Elige el día y la hora'; end if;
  if p_fecha < v_hoy or p_fecha > v_hoy + 60 then raise exception 'Elige un día entre hoy y los próximos 60 días'; end if;
  if p_fecha = v_hoy and p_hora < (now() at time zone 'America/Havana')::time then raise exception 'Esa hora ya pasó'; end if;
  if p_personas is null or p_personas < 1 or p_personas > v_set.reservas_max_personas then
    raise exception 'Para grupos de más de % personas, escríbenos por WhatsApp', v_set.reservas_max_personas; end if;
  if exists (select 1 from public.bloqueados b where b.device = p_device) then
    raise exception 'No es posible reservar desde este dispositivo. Consulta con el personal.'; end if;
  if (select count(*) from public.reservas r where r.device = p_device and r.estado = 'pendiente') >= 2 then
    raise exception 'Ya tienes reservas esperando respuesta. Espera a que te contesten.'; end if;
  if (select count(*) from public.reservas r where r.device = p_device and r.created_at > now() - interval '1 day') >= 4 then
    raise exception 'Demasiadas reservas por hoy desde este dispositivo.'; end if;
  if (select count(*) from public.reservas r where r.created_at > now() - interval '10 minutes') >= 15 then
    raise exception 'Hay muchas solicitudes ahora mismo. Inténtalo en unos minutos.'; end if;
  insert into public.reservas (nombre, contacto, fecha, hora, personas, nota, device)
  values (p_nombre, p_contacto, p_fecha, p_hora, p_personas, p_nota, p_device) returning * into v_r;
  return query select v_r.id, v_r.numero;
end $$;

-- El cliente consulta / cancela su reserva (solo con su id + dispositivo)
create or replace function public.estado_reserva(p_id uuid, p_device text)
returns table(numero bigint, fecha date, hora time, personas int, estado text, respuesta text)
language sql stable security definer set search_path = public as $$
  select r.numero, r.fecha, r.hora, r.personas, r.estado, r.respuesta from public.reservas r
   where r.id = p_id and r.device = p_device;
$$;
create or replace function public.cancelar_reserva(p_id uuid, p_device text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update public.reservas r set estado = 'cancelada', updated_at = now()
   where r.id = p_id and r.device = p_device and r.estado in ('pendiente','confirmada') and r.fecha >= public.hoy_cuba();
  return found;
end $$;

revoke all on function public.pedir_reserva(text,text,date,time,int,text,text) from public;
revoke all on function public.estado_reserva(uuid,text) from public;
revoke all on function public.cancelar_reserva(uuid,text) from public;
grant execute on function public.pedir_reserva(text,text,date,time,int,text,text) to anon, authenticated;
grant execute on function public.estado_reserva(uuid,text) to anon, authenticated;
grant execute on function public.cancelar_reserva(uuid,text) to anon, authenticated;

do $$ begin
  alter publication supabase_realtime add table public.reservas;
exception when duplicate_object then null; end $$;

-- Privacidad: las reservas se borran 90 días después de su fecha
create or replace function public.anonimizar_viejos()
returns void language sql security definer set search_path = public as $$
  update public.orders set cliente = null, nota = null, device = null
   where created_at < now() - interval '90 days'
     and (cliente is not null or nota is not null or device is not null);
  delete from public.bloqueados where created_at < now() - interval '90 days';
  delete from public.reservas where fecha < (now() - interval '90 days')::date;
$$;

-- Pedidos web: un producto del menú del día solo se puede pedir si el menú del día está activo
create or replace function public.place_order(p_mesa text, p_cliente text, p_nota text, p_items jsonb, p_device text)
 returns table(id uuid, numero bigint)
 language plpgsql security definer set search_path to 'public'
as $function$
declare
  v_set     public.settings%rowtype;
  v_order   public.orders%rowtype;
  v_line    jsonb;
  v_item    public.menu_items%rowtype;
  v_qty     int;
  v_precio  numeric;
  v_total   numeric := 0;
  v_estado  text := 'nuevo';
begin
  select * into v_set from public.settings s where s.id = 1;
  if not v_set.abierto then
    raise exception 'La cafetería no está recibiendo pedidos en este momento';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 30 then
    raise exception 'Pedido vacío o inválido';
  end if;
  p_mesa    := nullif(left(btrim(coalesce(p_mesa, '')), 10), '');
  p_cliente := nullif(left(btrim(coalesce(p_cliente, '')), 60), '');
  p_nota    := nullif(left(btrim(coalesce(p_nota, '')), 300), '');
  p_device  := nullif(left(btrim(coalesce(p_device, '')), 64), '');
  if p_mesa is null and p_cliente is null then raise exception 'Indica la mesa o tu nombre'; end if;
  if p_device is null then raise exception 'No se pudo identificar el dispositivo. Recarga la página.'; end if;
  if exists (select 1 from public.bloqueados b where b.device = p_device) then
    raise exception 'No es posible recibir pedidos desde este dispositivo. Consulta con el personal.';
  end if;
  if exists (select 1 from public.orders o where o.device = p_device
             and o.estado in ('nuevo','por_confirmar') and o.created_at > now() - interval '6 hours') then
    raise exception 'Ya tienes un pedido esperando. Si quieres agregar algo, avisa al personal o espera a que lo empiecen a preparar.';
  end if;
  if (select count(*) from public.orders o
      where o.created_at > now() - interval '10 minutes' and o.estado in ('nuevo','por_confirmar')
        and (o.mesa = p_mesa or (p_mesa is null and o.cliente = p_cliente))) >= 5 then
    raise exception 'Demasiados pedidos seguidos. Avisa al personal, por favor.';
  end if;
  if p_mesa is not null then
    if exists (select 1 from public.mesas m where m.numero = p_mesa and m.abierta_hasta > now()) then
      update public.mesas m set abierta_hasta = now() + make_interval(mins => v_set.auto_cierre_min), updated_at = now()
       where m.numero = p_mesa;
    else
      v_estado := 'por_confirmar';
    end if;
  end if;
  insert into public.orders (mesa, cliente, nota, tasa, estado, device)
  values (p_mesa, p_cliente, p_nota, v_set.tasa, v_estado, p_device)
  returning * into v_order;
  for v_line in select * from jsonb_array_elements(p_items) loop
    v_qty := (v_line->>'cantidad')::int;
    if v_qty is null or v_qty < 1 or v_qty > 50 then raise exception 'Cantidad inválida'; end if;
    select * into v_item from public.menu_items m
     where m.id = (v_line->>'id')::bigint and m.disponible and (not m.del_dia or v_set.menu_dia_activo);
    if not found then raise exception 'Un producto ya no está disponible. Actualiza el menú.'; end if;
    v_precio := case when v_item.destacado and v_item.precio_oferta_cup is not null
                     then v_item.precio_oferta_cup else v_item.precio_cup end;
    insert into public.order_items (order_id, item_id, nombre, precio_cup, cantidad)
    values (v_order.id, v_item.id, v_item.nombre, v_precio, v_qty);
    v_total := v_total + v_precio * v_qty;
  end loop;
  update public.orders o set total_cup = v_total where o.id = v_order.id;
  return query select v_order.id, v_order.numero;
end $function$;

-- Marcar la copia de seguridad no cuenta como "carta actualizada"
create or replace function public.settings_touch()
returns trigger language plpgsql set search_path = public as $$
begin
  if (to_jsonb(new) - 'ultima_copia' - 'updated_at') = (to_jsonb(old) - 'ultima_copia' - 'updated_at') then
    new.updated_at := old.updated_at;
  else
    new.updated_at := now();
  end if;
  return new;
end $$;
drop trigger if exists t_settings on public.settings;
create trigger t_settings before update on public.settings for each row execute function public.settings_touch();
