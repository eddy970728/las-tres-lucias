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

Se entra al panel con **usuario y clave**, sin correo.

| Permiso | 👑 Administrador (Yohan Cobos) | 🧑‍🍳 Gestor (encargado) |
|---|:-:|:-:|
| Ver y mover pedidos | ✅ | ✅ |
| Crear, editar, ocultar y borrar productos (nombre, descripción, precio en CUP o USD) | ✅ | ✅ |
| Crear, renombrar, ordenar y borrar secciones (Snacks, Pastas, Bebidas…) | ✅ | ✅ |
| Cambiar la tasa del dólar, el horario y la dirección | ✅ | ✅ |
| Cambiar el WhatsApp y el teléfono de contacto | ✅ | ❌ |
| Pausar los pedidos en línea e imprimir los QR | ✅ | ✅ |
| Ver ventas por día y lo más vendido | ✅ | ❌ |
| Crear gestores, cambiarles la clave o eliminarlos | ✅ | ❌ |
| Generar un nuevo código maestro | ✅ | ❌ |

### 🔐 Código maestro (guardarlo a toda costa)

- Con el código maestro se **crea la cuenta del administrador** la primera vez, y también se **recupera** si se olvida la clave.
- Se usa en el panel con el enlace *"¿Primera vez o perdiste la clave de administrador? Usar código maestro"*: código + usuario `Yohan Cobos` + una clave nueva.
- Solo se guarda su huella cifrada: **nadie puede volver a verlo**, tampoco Supabase.
- Tras 10 intentos fallidos se bloquea 1 hora.
- **Para entregárselo al dueño:** él entra con el código y elige su propia clave. Después, en 👥 Personal → **Generar nuevo código maestro**, crea uno que solo él conozca. El anterior deja de funcionar al instante.

### Gestores

El administrador los crea en **👥 Personal** con un nombre de usuario (por ejemplo `María Pérez`) y una clave inicial. Ellos entran al panel con ese usuario y esa clave, y pueden cambiar la clave en **Ajustes → Mi cuenta**.

## Protección contra trolls

1. **Mesas abiertas y cerradas.** Arriba en Pedidos están las mesas: 🟢 abierta, ⚪ cerrada. Se tocan para abrir o cerrar. Cuando los clientes pagan y se van, hay que **cerrar la mesa**. En las tarjetas "Listos" también hay un botón 🔒 Cerrar mesa.
2. **Por confirmar.** Si llega un pedido de una mesa cerrada, aparece en el recuadro amarillo. Si hay gente en la mesa, se toca **✔ Confirmar** y la mesa queda abierta. Si está vacía, **Rechazar**.
3. **Cierre automático.** La mesa se cierra sola 2 horas después de su último pedido. El tiempo se cambia en Ajustes.
4. **Bloquear 🚫.** En un pedido sospechoso se toca dos veces y ese celular ya no puede pedir más. El administrador puede desbloquearlo en 👥 Personal.
5. **Un pedido pendiente a la vez** por celular. Puede volver a pedir cuando el anterior pasa a "Preparando".

## Trabaja con nosotros

Sección de la carta pública (debajo de Visítanos) con los derechos del empleado, cómo presentarse, dirección, horario de recepción y WhatsApp. Todo se edita en **Ajustes → 💼 Trabaja con nosotros** (solo el administrador) y se puede ocultar cuando no buscan personal.

## Privacidad

- **Aviso de privacidad:** `privacidad.html` (enlace al pie de la carta y pestaña 🔒 Privacidad del panel, para administrador y gestores).
- **Visitantes desde casa:** ven el mensaje *"No recopilamos información personal de quienes visitan nuestra carta"* debajo de Visítanos. No se les guarda nada en el servidor; su cuenta estimada queda solo en su celular.
- **Pedidos:** al enviar aceptan el aviso. El identificador anónimo del celular se crea solo al pedir.
- **Borrado automático a los 90 días** de nombre, nota e identificador (tarea diaria en Supabase). Quedan productos y totales para las ventas.
- **Borrado a pedido:** el administrador lo hace en 🔒 Privacidad → *Borrar datos de un cliente*.
- **Tipografías** servidas desde el propio sitio (carpeta `fonts/`), sin Google.
- Es un texto base y no reemplaza un asesoramiento legal en Cuba.

## Fase 2

- **Llamadas de mesa:** con el pedido aceptado, el cliente puede llamar al mozo o pedir la cuenta. Aparecen en el panel con sonido. *Cobrado y cerrar mesa* cierra la mesa y los botones desaparecen del celular del cliente.
- **Destacados y ofertas:** se marcan en Menú → Editar. Se cobra el precio de oferta.
- **Horario semanal** en Ajustes, con "Abierto ahora / Cerrado" automático en hora de Cuba.
- **Redes y enlaces** editables por el administrador ("Síguenos" en la carta).
- **Ventas:** Excel con 5 hojas, lista de pedidos, borrado individual o total con doble confirmación (escribiendo `BORRAR TODO`).
- **QR en imagen** (PNG 1200×1650, uno o todos en un ZIP), con el crédito de LunaDoggyBru Studios abajo.
- **App instalable** (manifest + `sw.js`) para la carta y el panel, e **interfaz para celular y tableta**.
- **App de Windows:** la carpeta `app-windows/` (Electron) la construye GitHub Actions al cambiarla. Se descarga desde [Releases](https://github.com/eddy970728/las-tres-lucias/releases/latest/download/Panel-Las-Tres-Lucias.exe). El ícono es la taza de las tres Lucías (`icons/logo/las-tres-lucias.svg`).

## Fase 3: pedidos del local y caja

- **➕ Pedido en el local** (en Pedidos y en Caja): para lo que piden en persona o por teléfono. Se tocan los platos (con buscador y secciones), se elige mesa o mostrador y se envía a cocina o se marca como entregado y cobrado. Entra en las ventas con la etiqueta 🏪 Local.
- **🧾 Caja** (gestor: hoy y ayer · administrador: cualquier día):
  - Resumen del día: pedidos web y local, esperado en caja, pérdidas y pendientes.
  - **Pérdidas:** productos vencidos, rotos, invitaciones, etc., con motivo.
  - **Cierre de caja:** efectivo contado en CUP y USD. Si no coincide con lo esperado, la **justificación es obligatoria** (también la exige la base de datos). Se marca qué empleados trabajaron.
  - **📥 Exportar el día (Excel):** resumen con el encargado que cerró la caja, quién exportó, contado, diferencia, justificación y empleados; además pedidos, detalle, lo vendido y pérdidas.
- **👷 Empleados (opcional, en Personal):** nombre y cargo del resto del personal, sin cuenta. Si se registran, aparecen en el cierre y en el informe.
- **App de Windows 1.0.2:** instalador de un clic con acceso directo y pantalla de carga con el logo. Si no hay internet, lo dice y reintenta.

## Fase 4: menú del día, reservas y copia de seguridad

- **🍱 Menú del día y combos** (Menú → recuadro de arriba; gestor y administrador): un interruptor lo enciende o apaga. Al encenderlo, los platos y combos marcados como "menú del día" salen arriba de la carta, en su propio recuadro, con su título (ej: "Almuerzo de hoy") y lo que incluye cada combo. Al apagarlo desaparecen de la carta (no se borran) y la base de datos tampoco deja pedirlos. El campo "Qué incluye" sirve también para combos fijos de la carta normal.
- **📅 Reservas** (pestaña Reservas; gestor y administrador): un interruptor muestra u oculta el formulario "Reserva tu mesa" en la carta pública (no en la de las mesas). El cliente deja nombre, teléfono o WhatsApp, día, hora, personas y una nota; la web no deja elegir días cerrados ni horas fuera del horario. En el panel suena y avisa; se confirma o rechaza con un mensaje opcional y un botón "Avisar por WhatsApp" con el texto ya escrito. El cliente ve la respuesta en la misma página y puede cancelar. Se configura el máximo de personas y un aviso (ej: "Guardamos la mesa 15 minutos"). Límites anti-troll: 2 reservas esperando por celular, 4 por día, 60 días hacia adelante. Las reservas se borran solas 90 días después de su fecha.
- **🛟 Copia de seguridad semanal** (solo administrador): cada 7 días el panel muestra un aviso "Copia de seguridad semanal pendiente". El botón descarga un Excel con todo desde la última copia: pedidos, detalle, cierres de caja, pérdidas, reservas, carta, secciones, empleados, redes y ajustes. "Mañana" lo pospone un día. También se puede descargar cuando quieras en Ventas → "Descargar copia ahora". Descargar la copia no cambia la fecha de "carta actualizada" que ven los clientes.

## Uso diario

- **Activar sonido** (botón arriba en el panel) al abrirlo, para que suene un aviso con cada pedido nuevo.
- **Menú:** arriba está la **tasa del día**. Los productos se ven agrupados por sección, cada uno con su botón ✏️ Editar.
- **Precio:** se puede escribir en CUP o en USD, y el otro se calcula con la tasa. Se guarda en CUP.
- **Se acabó un producto:** con el interruptor verde se oculta al momento, sin borrarlo.
- **Secciones:** con el botón 🗂️ Secciones se agregan, renombran, ordenan con flechas y borran (solo si están vacías). Las secciones vacías no aparecen en la carta.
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
