-- Secciones editables: tabla categorias + menu_items.categoria_id (reemplaza la columna de texto categoria)
create table public.categorias (id bigint generated always as identity primary key, nombre text not null unique check (length(btrim(nombre)) between 1 and 40), orden int not null default 0, created_at timestamptz not null default now());
-- (migración de datos, RLS: lectura pública, escritura solo personal)
