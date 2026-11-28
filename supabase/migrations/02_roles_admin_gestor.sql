-- Roles: admin (dueño) y gestor (encargado) + reportes de ventas
alter table public.staff add column rol text not null default 'gestor' check (rol in ('admin','gestor'));
alter table public.staff add column email text;

create function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select rol from public.staff where user_id = (select auth.uid());
$$;
create function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff where user_id = (select auth.uid()) and rol = 'admin');
$$;
revoke all on function public.my_role() from public, anon;
revoke all on function public.is_admin() from public, anon;
grant execute on function public.my_role() to authenticated;
grant execute on function public.is_admin() to authenticated;
revoke execute on function public.is_staff() from anon;

drop policy staff_select on public.staff;
create policy staff_select on public.staff for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

create function public.ventas_por_dia(p_desde date, p_hasta date)
returns table (dia date, pedidos bigint, total_cup numeric, total_usd numeric)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Solo el administrador puede ver las ventas'; end if;
  return query
    select (o.created_at at time zone 'America/Havana')::date as dia, count(*)::bigint,
           sum(o.total_cup), round(sum(o.total_cup / o.tasa), 2)
    from public.orders o
    where o.estado <> 'cancelado'
      and (o.created_at at time zone 'America/Havana')::date between p_desde and p_hasta
    group by 1 order by 1 desc;
end $$;

create function public.top_productos(p_desde date, p_hasta date)
returns table (nombre text, cantidad bigint, total_cup numeric)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Solo el administrador puede ver las ventas'; end if;
  return query
    select i.nombre, sum(i.cantidad)::bigint, sum(i.cantidad * i.precio_cup)
    from public.order_items i join public.orders o on o.id = i.order_id
    where o.estado <> 'cancelado'
      and (o.created_at at time zone 'America/Havana')::date between p_desde and p_hasta
    group by i.nombre order by 2 desc limit 15;
end $$;

revoke all on function public.ventas_por_dia(date, date) from public, anon;
revoke all on function public.top_productos(date, date) from public, anon;
grant execute on function public.ventas_por_dia(date, date) to authenticated;
grant execute on function public.top_productos(date, date) to authenticated;
