# 08 — Manual de usuario y preguntas frecuentes

Guía de uso de ServiGest Ecuador para usuarios finales y personal de soporte. Está organizada por rol.
La interfaz puede variar, pero el flujo de negocio es el mismo que aplica la API.

---

## 1. Acceso al sistema

1. Abre la aplicación web de ServiGest.
2. Introduce tu **correo** y **contraseña**.
3. Pulsa **Iniciar sesión**.

La sesión se mantiene de forma segura durante 7 días. El token de acceso se renueva automáticamente;
si la sesión caduca, vuelve a iniciar sesión.

### 1.1 Requisitos de contraseña

- Entre 10 y 72 caracteres.
- Al menos una mayúscula, una minúscula, un número y un símbolo.
- No reutilices contraseñas de otros sistemas.

### 1.2 ¿Olvidaste tu contraseña?

1. Pulsa **¿Olvidaste tu contraseña?**
2. Escribe tu correo y confirma.
3. Recibirás un enlace de restablecimiento si el correo está registrado.
4. Abre el enlace y define una contraseña nueva.

Por seguridad, el sistema no indica si un correo existe o no. Si no llega el mensaje, revisa spam o
contacta a soporte.

---

## 2. Roles y qué puede hacer cada uno

| Rol | Puede… |
| :--- | :--- |
| **Cliente** | Crear solicitudes, ver las de su empresa, cancelar, cerrar y adjuntar archivos. |
| **Técnico** | Ver sus solicitudes asignadas, iniciar, pedir información, reanudar y resolver. |
| **Coordinador** | Aprobar, asignar/reasignar, reabrir, ver el panel y supervisar todo. |
| **Administrador** | Todo lo anterior más usuarios, clientes, sedes, equipos y catálogos. |

---

## 3. Guía del cliente

### 3.1 Crear una solicitud

1. Entra a **Solicitudes → Nueva solicitud**.
2. Selecciona la **sede** y, si aplica, el **equipo**.
3. Elige la **categoría** del servicio.
4. Selecciona la **prioridad** según el impacto:
   - **Crítica:** operación detenida.
   - **Alta:** afecta a un servicio importante.
   - **Media:** molestia con alternativa.
   - **Baja:** mejora o instalación planificada.
5. Describe el problema con el mayor detalle posible (mínimo 20 caracteres).
6. Adjunta fotos o PDF si ayudan al diagnóstico.
7. Pulsa **Registrar**.

Recibirás un código de seguimiento con el formato `SOL-AAAAMM-NNNNN`.

### 3.2 Seguir una solicitud

En **Mis solicitudes** puedes ver:

- El **estado** actual.
- La **prioridad** y la **fecha límite** de atención.
- El **técnico asignado**.
- El **historial** de cambios y comentarios.

### 3.3 Estados que verás

| Estado | Significado |
| :--- | :--- |
| **Registrada** | Recibida, pendiente de aprobación. |
| **Aprobada** | Aceptada por coordinación, pendiente de asignación. |
| **Asignada** | Un técnico fue asignado. |
| **En proceso** | El técnico está trabajando. |
| **Pendiente de información** | Se necesita un dato o documento tuyo. |
| **Resuelta** | El técnico documentó la solución. |
| **Cerrada** | Confirmada y finalizada. |
| **Cancelada** | Anulada con motivo. |

### 3.4 Cerrar una solicitud

Cuando esté **Resuelta**, revisa la solución y pulsa **Cerrar**. Si el problema persiste, no la
cierres: escribe un comentario para que coordinación la reabra.

### 3.5 Cancelar una solicitud

Puedes cancelar mientras no esté cerrada. Se exige un **motivo** (mínimo 10 caracteres).

---

## 4. Guía del técnico

### 4.1 Ver tu trabajo

En **Mis asignaciones** aparecen las solicitudes asignadas a ti. Verás prioridad, fecha límite, sede y
descripción.

### 4.2 Flujo de atención

1. **Iniciar:** marca la solicitud como **En proceso** al comenzar.
2. **Solicitar información:** si falta un dato, usa esta acción con un comentario claro (mínimo 10
   caracteres). El plazo de atención se **pausa**.
3. **Reanudar:** cuando recibas la información, reanuda; el plazo se recalcula.
4. **Resolver:** documenta la solución con al menos 30 caracteres. Sé específico: causa, acción y
   validación.
5. Adjunta evidencias (fotos, PDF) cuando aporten.

> Solo el técnico asignado puede iniciar, solicitar información, reanudar y resolver.

### 4.3 Buenas prácticas

- Registra el trabajo en el momento, no al final del día.
- Usa descripciones verificables (“se reemplazó la fuente y se validó el arranque”).
- Si necesitas apoyo de otra especialidad, pide reasignación a coordinación.

---

## 5. Guía del coordinador

### 5.1 Aprobar solicitudes

Revisa las solicitudes **Registradas**, valida la información y apruébalas. Si faltan datos, pide
aclaración antes de aprobar.

### 5.2 Asignar o reasignar

1. Abre la solicitud aprobada.
2. Elige un técnico **disponible**, con la **especialidad** de la categoría y con **carga** libre.
3. Confirma la asignación.

Si reasignas, escribe el **motivo** (mínimo 10 caracteres). El sistema valida especialidad,
disponibilidad y carga máxima.

### 5.3 Reabrir

- **Reabrir trabajo** (desde *Resuelta*): devuelve a **En proceso** para corregir.
- **Reapertura** (desde *Cerrada*): vuelve a **Aprobada** y exige un motivo de al menos 20 caracteres.

### 5.4 Panel

El panel muestra solicitudes por estado y prioridad, carga por técnico, promedio de resolución,
cumplimiento de SLA y vencidas. Puedes filtrar por rango de fechas, cliente y categoría.

---

## 6. Guía del administrador

- **Usuarios:** crear, editar y desactivar. Un usuario **Cliente** debe estar asociado a un cliente.
- **Clientes, sedes y equipos:** mantener el catálogo actualizado.
- **Técnicos:** crear a partir de un usuario, definir especialidades, disponibilidad y carga máxima.
- **Catálogos:** especialidades, categorías, estados, parámetros de SLA y feriados.
- **Parámetros:** cambiar horas de SLA o calendario afecta a las **nuevas** solicitudes; documenta el
  cambio.

Al desactivar un usuario o entidad, el registro no se borra: queda **inactivo** para conservar el
historial.

---

## 7. Notificaciones

- La campana muestra las notificaciones no leídas.
- Se actualizan en tiempo real mientras la aplicación está abierta.
- Puedes marcar una o todas como leídas.
- Recibirás avisos de registro, asignación, cambios de estado, solicitud de información, cierre y
  reapertura.

Si no ves actualizaciones en tiempo real, recarga la página; la bandeja sigue guardando el historial.

---

## 8. Adjuntos

- Formatos permitidos: **PDF, PNG, JPEG, WebP**.
- Tamaño máximo: **10 MB** por archivo.
- Solo pueden verlos quienes tienen acceso a la solicitud.
- Para fotos, usa buena iluminación y enfoca la etiqueta o el equipo.

---

## 9. Preguntas frecuentes (FAQ)

**¿Por qué no puedo cerrar mi solicitud?**
Debe estar en estado **Resuelta** y tener una resolución documentada por el técnico.

**¿Por qué me pide “versión” o me da error de conflicto?**
Otra persona modificó la solicitud mientras la tenías abierta. Recarga y vuelve a intentar.

**¿Por qué no puedo asignar a un técnico?**
Puede estar no disponible, sin la especialidad requerida o con la carga máxima alcanzada.

**¿Qué significa “Pendiente de información”?**
El técnico necesita un dato o documento. El plazo de atención está pausado hasta que respondas.

**¿Se detiene el plazo cuando pido información?**
Sí. Al reanudar, el sistema recalcula la fecha límite sumando el tiempo pausado.

**¿Puedo eliminar una solicitud?**
No se elimina: se **cancela** con un motivo. Así se conserva la auditoría.

**¿Puedo recuperar una solicitud cancelada?**
No directamente; coordinación puede crear una nueva o valorar una reapertura si corresponde.

**¿Quién puede ver mi solicitud?**
Tu organización, el técnico asignado, coordinación y administración. Otros clientes no tienen acceso.

**¿Por qué no recibo el correo de recuperación?**
Puede tardar unos minutos o caer en spam. Si el problema continúa, contacta a soporte; por seguridad
no se confirma si el correo existe.

**¿Cuánto tarda la atención?**
Depende de la prioridad: Crítica 4 h, Alta 8 h, Media 24 h y Baja 72 h **laborables** (08:00–17:00,
con almuerzo de 13:00 a 14:00 y feriados excluidos).

**¿La aplicación funciona en el móvil?**
Sí, es web responsive. Para adjuntar fotos puedes usar la cámara del dispositivo.

**¿Qué hago si la aplicación muestra un error 500?**
Anota la hora, la acción y el identificador de la solicitud; comparte el mensaje con soporte. No
compartas tu contraseña.

---

## 10. Contacto y soporte

Al contactar a soporte, incluye:

- Nombre y correo de tu cuenta.
- Código de solicitud (`SOL-...`) o pantalla afectada.
- Descripción del problema y hora aproximada.
- Mensaje de error y, si es posible, captura de pantalla (sin datos sensibles).

No envíes contraseñas ni tokens por correo o chat.
