// Edge Function: gestionar-personal
// claim_master: con el CÓDIGO MAESTRO se crea o recupera la cuenta de administrador (sin sesión).
// El resto (crear gestores, resetear claves, quitar cuentas, nuevo código) solo lo puede hacer el administrador.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

const ALPHA = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
const normCode = (c: string) => String(c || "").toUpperCase().replace(/[^0-9A-Z]/g, "");
async function sha256(t: string) {
  const b = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t));
  return [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");
}
function newCode() {
  const r = crypto.getRandomValues(new Uint8Array(20));
  const raw = [...r].map((x) => ALPHA[x % 32]).join("");
  return { raw, pretty: raw.match(/.{5}/g)!.join("-") };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // 0) Código maestro (no requiere sesión): crea o recupera una cuenta de ADMINISTRADOR
  let body: Record<string, string>;
  try { body = await req.json(); } catch { return json({ error: "Datos inválidos" }, 400); }
  if (body.action === "claim_master") {
    const raw = normCode(body.code);
    const email = String(body.email || "").trim().toLowerCase();
    const password = String(body.password || "");
    const nombre = String(body.nombre || "").trim().slice(0, 60) || "Administrador";
    if (raw.length !== 20) return json({ error: "El código maestro tiene 20 caracteres" }, 400);
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return json({ error: "Usuario inválido" }, 400);
    if (password.length < 8) return json({ error: "La contraseña debe tener al menos 8 caracteres" }, 400);
    const { data: st, error: cErr } = await sb.rpc("check_master_hash", { p_hash: await sha256(raw) });
    if (cErr) return json({ error: cErr.message }, 500);
    if (st === "bloqueado") return json({ error: "Demasiados intentos. Espera una hora." }, 429);
    if (st !== "ok") return json({ error: "Código maestro incorrecto" }, 403);
    const { data: uid } = await sb.rpc("find_user_id_by_email", { p_email: email });
    let userId = uid as string | null;
    if (userId) {
      const { error } = await sb.auth.admin.updateUserById(userId, { password, email_confirm: true });
      if (error) return json({ error: error.message }, 400);
    } else {
      const { data, error } = await sb.auth.admin.createUser({ email, password, email_confirm: true });
      if (error) return json({ error: error.message }, 400);
      userId = data.user.id;
    }
    const { error: e2 } = await sb.from("staff").upsert({ user_id: userId, nombre, email, rol: "admin" });
    if (e2) return json({ error: e2.message }, 400);
    return json({ ok: true });
  }

  // 1) ¿Quién llama? Debe tener sesión iniciada y ser administrador
  const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Falta iniciar sesión" }, 401);
  const { data: u, error: uErr } = await sb.auth.getUser(token);
  if (uErr || !u?.user) return json({ error: "Sesión inválida" }, 401);
  const me = u.user;
  const { data: myRow } = await sb.from("staff").select("rol").eq("user_id", me.id).maybeSingle();
  if (myRow?.rol !== "admin") return json({ error: "Solo el administrador puede gestionar el personal" }, 403);

  const { action } = body;
  const countAdmins = async () =>
    (await sb.from("staff").select("user_id", { count: "exact", head: true }).eq("rol", "admin")).count ?? 0;

  try {
    if (action === "create") {
      const email = String(body.email || "").trim().toLowerCase();
      const password = String(body.password || "");
      const nombre = String(body.nombre || "").trim().slice(0, 60);
      const rol = "gestor"; // las cuentas nuevas siempre son de gestor
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return json({ error: "Usuario inválido" }, 400);
      if (password.length < 8) return json({ error: "La contraseña debe tener al menos 8 caracteres" }, 400);
      const { data, error } = await sb.auth.admin.createUser({ email, password, email_confirm: true });
      if (error) {
        const msg = /already|registered|exists/i.test(error.message) ? "Ya existe un usuario con ese nombre" : error.message;
        return json({ error: msg }, 400);
      }
      const { error: e2 } = await sb.from("staff").insert({ user_id: data.user.id, nombre, email, rol });
      if (e2) { await sb.auth.admin.deleteUser(data.user.id); return json({ error: e2.message }, 400); }
      return json({ ok: true });
    }

    if (action === "rotate_master") {
      const c = newCode();
      const { error } = await sb.rpc("set_master_hash", { p_hash: await sha256(c.raw) });
      if (error) return json({ error: error.message }, 500);
      return json({ ok: true, code: c.pretty });
    }

    const id = String(body.user_id || "");
    const { data: target } = await sb.from("staff").select("user_id, rol").eq("user_id", id).maybeSingle();
    if (!target) return json({ error: "Esa cuenta no existe" }, 404);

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
