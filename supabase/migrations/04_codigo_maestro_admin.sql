-- Código maestro (solo se guarda su SHA-256). Ver Edge Function gestionar-personal (claim_master / rotate_master).
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
create table private.master_key (id int primary key default 1 check (id = 1), hash text, fails int not null default 0, last_fail timestamptz, updated_at timestamptz not null default now());
insert into private.master_key (id) values (1);
-- funciones check_master_hash, set_master_hash, find_user_id_by_email: solo service_role (ver proyecto)
