-- =====================================================================
--  LAS TRES LUCÍAS — Base de datos para Supabase
--  Pegar TODO este archivo en Supabase > SQL Editor > New query > Run
--  (Ya aplicado en el proyecto las-tres-lucias; se guarda como respaldo)
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. TABLAS
-- ---------------------------------------------------------------------

-- Personal autorizado a usar el panel (dueño, cajero, cocina)
create table public.staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nombre  text,
  created_at timestamptz not null default now()
);

-- Ajustes generales (una sola fila)
create table public.settings (
  id         int primary key default 1 check (id = 1),
  nombre     text    not null default 'Las Tres Lucías',
  tasa       numeric(10,2) not null default 980 check (tasa > 0),   -- 1 USD = X CUP
  abierto    boolean not null default true,                         -- si es false no se aceptan pedidos
  horario    text default 'Lunes a sábado 8:00 – 22:00 · Domingo 9:00 – 20:00',
  direccion  text default 'Calle Ejemplo #123, entre A y B',
  telefono   text default '+53 5 000 0000',
  updated_at timestamptz not null default now()
);
insert into public.settings (id) values (1);

-- Productos del menú (precio base en CUP; el USD se calcula con la tasa)
create table public.menu_items (
  id          bigint generated always as identity primary key,
  categoria   text not null,
  nombre      text not null,
  descripcion text default '',
  precio_cup  numeric(12,2) not null check (precio_cup >= 0),
  disponible  boolean not null default true,
  orden       int not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- Pedidos
create table public.orders (
  id         uuid primary key default gen_random_uuid(),
  numero     bigint generated always as identity,
  mesa       text,                -- null = para recoger
  cliente    text,
  nota       text,
  estado     text not null default 'nuevo'
             check (estado in ('nuevo','preparando','listo','entregado','cancelado')),
  total_cup  numeric(12,2) not null default 0,
  tasa       numeric(10,2) not null,          -- tasa usada en el momento del pedido
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.orders (created_at desc);
create index on public.orders (estado);

-- Líneas de cada pedido (se guarda nombre y precio del momento)
create table public.order_items (
  id         bigint generated always as identity primary key,
  order_id   uuid not null references public.orders(id) on delete cascade,
  item_id    bigint references public.menu_items(id) on delete set null,
  nombre     text not null,
  precio_cup numeric(12,2) not null,
  cantidad   int not null check (cantidad between 1 and 50)
);
create index on public.order_items (order_id);
create index on public.order_items (item_id);

-- updated_at automático
create function public.touch_updated_at() returns trigger language plpgsql set search_path = public as $$
begin new.updated_at := now(); return new; end $$;
create trigger t_settings   before update on public.settings   for each row execute function public.touch_updated_at();
create trigger t_menu_items before update on public.menu_items for each row execute function public.touch_updated_at();
create trigger t_orders     before update on public.orders     for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- 2. SEGURIDAD (Row Level Security)
--    · Clientes (anon): ven el menú disponible y los ajustes. NO pueden leer pedidos.
--      Solo crean pedidos a través de la función place_order().
--    · Personal (usuarios en la tabla staff): ven y editan todo.
-- ---------------------------------------------------------------------

create function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff where user_id = (select auth.uid()));
$$;
revoke all on function public.is_staff() from public;
grant execute on function public.is_staff() to anon, authenticated;

alter table public.staff       enable row level security;
alter table public.settings    enable row level security;
alter table public.menu_items  enable row level security;
alter table public.orders      enable row level security;
alter table public.order_items enable row level security;

-- staff
create policy staff_select on public.staff for select to authenticated using ((select public.is_staff()));

-- settings
create policy settings_read   on public.settings for select to anon, authenticated using (true);
create policy settings_update on public.settings for update to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));

-- menu_items
create policy menu_read_public on public.menu_items for select to anon using (disponible);
create policy menu_read_staff  on public.menu_items for select to authenticated using (disponible or (select public.is_staff()));
create policy menu_insert on public.menu_items for insert to authenticated with check ((select public.is_staff()));
create policy menu_update on public.menu_items for update to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
create policy menu_delete on public.menu_items for delete to authenticated using ((select public.is_staff()));

-- orders / order_items: solo personal
create policy orders_staff      on public.orders      for all to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));
create policy order_items_staff on public.order_items for all to authenticated using ((select public.is_staff())) with check ((select public.is_staff()));

-- Permisos de tabla (RLS decide qué filas)
revoke all on public.staff, public.settings, public.menu_items, public.orders, public.order_items from anon, authenticated;
grant select on public.settings, public.menu_items to anon;
grant select on public.staff to authenticated;
grant select, update on public.settings to authenticated;
grant select, insert, update, delete on public.menu_items, public.orders, public.order_items to authenticated;

-- ---------------------------------------------------------------------
-- 3. FUNCIONES PÚBLICAS
-- ---------------------------------------------------------------------

-- Crear pedido. Los precios se toman de la base de datos (el cliente no puede cambiarlos).
-- p_items: [{"id": 3, "cantidad": 2}, ...]
create function public.place_order(p_mesa text, p_cliente text, p_nota text, p_items jsonb)
returns table (id uuid, numero bigint)
language plpgsql security definer set search_path = public as $$
declare
  v_tasa    numeric;
  v_abierto boolean;
  v_order   public.orders%rowtype;
  v_line    jsonb;
  v_item    public.menu_items%rowtype;
  v_qty     int;
  v_total   numeric := 0;
begin
  select s.tasa, s.abierto into v_tasa, v_abierto from public.settings s where s.id = 1;
  if not v_abierto then
    raise exception 'La cafetería no está recibiendo pedidos en este momento';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 30 then
    raise exception 'Pedido vacío o inválido';
  end if;

  p_mesa    := nullif(left(btrim(coalesce(p_mesa, '')), 10), '');
  p_cliente := nullif(left(btrim(coalesce(p_cliente, '')), 60), '');
  p_nota    := nullif(left(btrim(coalesce(p_nota, '')), 300), '');
  if p_mesa is null and p_cliente is null then
    raise exception 'Indica la mesa o tu nombre';
  end if;

  -- freno simple contra abusos: máx. 5 pedidos nuevos por mesa/nombre en 10 minutos
  if (select count(*) from public.orders o
      where o.created_at > now() - interval '10 minutes'
        and o.estado = 'nuevo'
        and (o.mesa = p_mesa or (p_mesa is null and o.cliente = p_cliente))) >= 5 then
    raise exception 'Demasiados pedidos seguidos. Avisa al personal, por favor.';
  end if;

  insert into public.orders (mesa, cliente, nota, tasa)
  values (p_mesa, p_cliente, p_nota, v_tasa)
  returning * into v_order;

  for v_line in select * from jsonb_array_elements(p_items) loop
    v_qty := (v_line->>'cantidad')::int;
    if v_qty is null or v_qty < 1 or v_qty > 50 then
      raise exception 'Cantidad inválida';
    end if;
    select * into v_item from public.menu_items m
      where m.id = (v_line->>'id')::bigint and m.disponible;
    if not found then
      raise exception 'Un producto ya no está disponible. Actualiza el menú.';
    end if;
    insert into public.order_items (order_id, item_id, nombre, precio_cup, cantidad)
    values (v_order.id, v_item.id, v_item.nombre, v_item.precio_cup, v_qty);
    v_total := v_total + v_item.precio_cup * v_qty;
  end loop;

  update public.orders o set total_cup = v_total where o.id = v_order.id;
  return query select v_order.id, v_order.numero;
end $$;

-- Consultar el estado de un pedido (el cliente solo conoce el id de SU pedido)
create function public.order_status(p_id uuid)
returns table (numero bigint, estado text, total_cup numeric, tasa numeric)
language sql stable security definer set search_path = public as $$
  select o.numero, o.estado, o.total_cup, o.tasa from public.orders o where o.id = p_id;
$$;

revoke all on function public.place_order(text, text, text, jsonb) from public;
revoke all on function public.order_status(uuid) from public;
grant execute on function public.place_order(text, text, text, jsonb) to anon, authenticated;
grant execute on function public.order_status(uuid) to anon, authenticated;

-- ---------------------------------------------------------------------
-- 4. TIEMPO REAL (el panel recibe los pedidos al instante)
-- ---------------------------------------------------------------------
alter publication supabase_realtime add table public.orders;

-- ---------------------------------------------------------------------
-- 5. MENÚ DE EJEMPLO (cambiar luego desde el panel)
-- ---------------------------------------------------------------------
insert into public.menu_items (categoria, nombre, descripcion, precio_cup, orden) values
 ('Cafés','Cafecito cubano','Espresso dulce con espumita, como en casa.',150,1),
 ('Cafés','Cortadito','Café con un toque de leche caliente.',250,2),
 ('Cafés','Café con leche','Taza grande, ideal para el desayuno.',300,3),
 ('Jugos y batidos','Batido de mamey','Cremoso, con leche y hielo.',450,10),
 ('Jugos y batidos','Batido de mango','Mango maduro, leche y hielo.',450,11),
 ('Jugos y batidos','Jugo de guayaba','Natural, recién hecho.',300,12),
 ('Jugos y batidos','Guarapo','Jugo de caña frío con limón.',200,13),
 ('Para picar','Croquetas (6 u.)','De jamón, doraditas.',400,20),
 ('Para picar','Tostones','Plátano verde frito con mojo.',500,21),
 ('Para picar','Yuca con mojo','Yuca hervida con ajo y naranja agria.',450,22),
 ('Platos fuertes','Sándwich cubano','Cerdo asado, jamón, queso, pepino y mostaza.',1200,30),
 ('Platos fuertes','Ropa vieja','Carne deshilachada en salsa criolla, arroz blanco y maduros.',1800,31),
 ('Platos fuertes','Congrí con cerdo asado','Arroz moro, masas de cerdo y ensalada.',1600,32),
 ('Platos fuertes','Picadillo a la criolla','Con arroz blanco y plátano maduro.',1400,33),
 ('Postres','Flan de huevo','Casero, con almíbar.',400,40),
 ('Postres','Pudín de pan','Receta de la abuela.',350,41),
 ('Postres','Ensalada de frutas','Piña, papaya, mango y guayaba.',500,42);

-- =====================================================================
--  ÚLTIMO PASO (después de crear tu usuario en Authentication > Users):
--  insert into public.staff (user_id, nombre)
--  select id, 'Dueño' from auth.users where email = 'TU_CORREO@ejemplo.com';
-- =====================================================================
