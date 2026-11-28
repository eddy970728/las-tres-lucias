# Las Tres Lucías — Web con pedidos por QR

*Creado por **LunaDoggyBru Studios***

## Qué hay

| Archivo | Para quién | Qué hace |
|---|---|---|
| `index.html` | Clientes | Carta con precios en CUP y USD, pedido desde la mesa (QR), seguimiento del pedido y botón para mandarlo también por WhatsApp |
| `panel.html` | Personal | Pedidos en tiempo real, menú y precios, tasa, ajustes, QR de mesas, ventas y cuentas |
| `supabase/` | Respaldo | Base de datos y función de cuentas (ya están instaladas en Supabase) |

**Base de datos:** proyecto Supabase `las-tres-lucias` (organización LunaDoggyBru Studios, región us-east-1). Ya está creado y configurado.

## Cómo se accede

1. **Publicar las dos páginas** en internet (gratis), por ejemplo en GitHub Pages:
   - Crear un repositorio `las-tres-lucias` y subir `index.html` y `panel.html`.
   - En el repositorio: Settings → Pages → Branch `main` → Save.
   - Queda así:
     - Clientes: `https://USUARIO.github.io/las-tres-lucias/`
     - Personal: `https://USUARIO.github.io/las-tres-lucias/panel.html`
2. **Clientes:** escanean el QR de su mesa y se abre la carta ya con su número de mesa. No necesitan cuenta.
3. **Personal:** entran a `panel.html` con su correo y contraseña. Conviene dejarlo abierto en la PC de la caja o la cocina.

## Cuentas y permisos

| Permiso | 👑 Administrador (dueño) | 🧑‍🍳 Gestor (encargado) |
|---|:-:|:-:|
| Ver y mover pedidos (Nuevo → Preparando → Listo → Entregado) | ✅ | ✅ |
| Agregar, editar, ocultar y borrar productos y precios | ✅ | ✅ |
| Cambiar la tasa del dólar, el horario, la dirección y el WhatsApp | ✅ | ✅ |
| Pausar o reanudar los pedidos en línea | ✅ | ✅ |
| Generar e imprimir los QR de las mesas | ✅ | ✅ |
| Ver ventas por día y lo más vendido | ✅ | ❌ |
| Crear cuentas, cambiar roles, resetear claves, eliminar cuentas | ✅ | ❌ |

- Cada uno puede cambiar su propia contraseña en **Ajustes → Mi cuenta**.
- No se puede borrar al último administrador.

### Crear la primera cuenta de administrador (una sola vez)

1. En supabase.com → proyecto `las-tres-lucias` → **Authentication → Users → Add user → Create new user**.
2. Poner el correo del dueño y una contraseña, y marcar **Auto Confirm User**.
3. Pedirle a Claude que la haga administrador, o ejecutar esto en el **SQL Editor**:
   ```sql
   insert into public.staff (user_id, nombre, email, rol)
   select id, 'Dueño', email, 'admin' from auth.users where email = 'CORREO_DEL_DUEÑO';
   ```
4. Desde ahí, el administrador crea la cuenta del gestor en **panel → 👥 Personal**.

**Recomendado:** en Authentication → Sign In / Providers, desactivar *Allow new users to sign up*. Aunque alguien lograra crearse una cuenta, no podría entrar al panel si no está en la lista del personal.

## Uso diario

- **Activar sonido** (botón arriba en el panel) al abrirlo, para que suene un aviso con cada pedido nuevo.
- **Se acabó un producto:** en Menú, desmarcar *Disponible* y se oculta al momento.
- **Cambió la tasa:** en Ajustes, todos los precios en USD se recalculan solos.
- **QR:** en la pestaña QR, poner la dirección de la página de clientes, la cantidad de mesas, **Generar** e **Imprimir**.

## Seguridad (ya configurada)

- Los clientes solo pueden ver la carta y crear pedidos. No pueden ver los pedidos de otros.
- Los precios se calculan en el servidor, así que un cliente no puede cambiarlos.
- Límite de 5 pedidos nuevos por mesa cada 10 minutos, contra bromas.
- La clave que va dentro de las páginas es la *pública* y es seguro que esté ahí.

## Para tener en cuenta

- **El plan gratis de Supabase pausa el proyecto tras 7 días sin uso.** Con pedidos diarios no pasa. Si se pausa, se reactiva desde supabase.com.
- **Probar desde Cuba antes de imprimir los QR.** Algunos servicios de EE. UU. bloquean el acceso desde Cuba. Hay que abrir la página de clientes y el panel desde un celular en Cuba y hacer un pedido de prueba.
- El WhatsApp de pedidos es **provisional** (+598 92 222 996). Se cambia en Ajustes.
- Para crear este proyecto gratis se pausó `pandaria-fit` (el plan gratis permite 2 proyectos activos). Se puede reactivar desde supabase.com.
