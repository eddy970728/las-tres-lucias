// Edge Function: gestionar-personal
// Solo el ADMINISTRADOR puede crear, cambiar de rol, resetear contraseña o quitar cuentas del personal.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // 1) ¿Quién llama? Debe tener sesión iniciada y ser administrador
  const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Falta iniciar sesión" }, 401);
  const { data: u, error: uErr } = await sb.auth.getUser(token);
  if (uErr || !u?.user) return json({ error: "Sesión inválida" }, 401);
  const me = u.user;
  const { data: myRow } = await sb.from("staff").select("rol").eq("user_id", me.id).maybeSingle();
  if (myRow?.rol !== "admin") return json({ error: "Solo el administrador puede gestionar el personal" }, 403);

  let body: Record<string, string>;
  try { body = await req.json(); } catch { return json({ error: "Datos inválidos" }, 400); }
  const { action } = body;
  const rolOk = (r: string) => r === "admin" || r === "gestor";
  const countAdmins = async () =>
    (await sb.from("staff").select("user_id", { count: "exact", head: true }).eq("rol", "admin")).count ?? 0;

  try {
    if (action === "create") {
      const email = String(body.email || "").trim().toLowerCase();
      const password = String(body.password || "");
      const nombre = String(body.nombre || "").trim().slice(0, 60);
      const rol = String(body.rol || "gestor");
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return json({ error: "Correo inválido" }, 400);
      if (password.length < 8) return json({ error: "La contraseña debe tener al menos 8 caracteres" }, 400);
      if (!rolOk(rol)) return json({ error: "Rol inválido" }, 400);
      const { data, error } = await sb.auth.admin.createUser({ email, password, email_confirm: true });
      if (error) {
        const msg = /already|registered|exists/i.test(error.message) ? "Ya existe una cuenta con ese correo" : error.message;
        return json({ error: msg }, 400);
      }
      const { error: e2 } = await sb.from("staff").insert({ user_id: data.user.id, nombre, email, rol });
      if (e2) { await sb.auth.admin.deleteUser(data.user.id); return json({ error: e2.message }, 400); }
      return json({ ok: true });
    }

    const id = String(body.user_id || "");
    const { data: target } = await sb.from("staff").select("user_id, rol").eq("user_id", id).maybeSingle();
    if (!target) return json({ error: "Esa cuenta no existe" }, 404);

    if (action === "set_role") {
      const rol = String(body.rol || "");
      if (!rolOk(rol)) return json({ error: "Rol inválido" }, 400);
      if (id === me.id) return json({ error: "No puedes cambiar tu propio rol" }, 400);
      await sb.from("staff").update({ rol }).eq("user_id", id);
      return json({ ok: true });
    }
    if (action === "reset_password") {
      const password = String(body.password || "");
      if (password.length < 8) return json({ error: "La contraseña debe tener al menos 8 caracteres" }, 400);
      const { error } = await sb.auth.admin.updateUserById(id, { password });
      if (error) return json({ error: error.message }, 400);
      return json({ ok: true });
    }
    if (action === "remove") {
      if (id === me.id) return json({ error: "No puedes eliminar tu propia cuenta" }, 400);
      if (target.rol === "admin" && (await countAdmins()) <= 1) return json({ error: "Debe quedar al menos un administrador" }, 400);
      const { error } = await sb.auth.admin.deleteUser(id); // borra también su fila en staff
      if (error) return json({ error: error.message }, 400);
      return json({ ok: true });
    }
    return json({ error: "Acción desconocida" }, 400);
  } catch (e) {
    return json({ error: String((e as Error)?.message || e) }, 500);
  }
});
