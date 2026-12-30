# Control de PCB con QR compartidos

Una aplicación en español para que los líderes registren inventarios y otros equipos verifiquen los lotes desde el navegador. Una planta por proyecto de Supabase. Requiere conexión durante el uso.

## Configuración inicial

1. Usa un proyecto de Supabase dedicado y autorizado para la prueba. Ejecuta una vez [la migración](supabase/migrations/20261230000100_inventory.sql) en SQL Editor. El esquema pcb debe permanecer fuera de los esquemas expuestos por la Data API. Expón public para usar la función pcb_control.
2. En Authentication desactiva el registro abierto y crea las cuentas de prueba con correo y contraseña. Usa el SQL de abajo para asignar permisos. Comprueba que la consulta afectó una fila. Un usuario autenticado sin membresía no puede leer inventarios.
3. En [docs/config.js](docs/config.js) configura PROJECT con la URL https del proyecto sin diagonal final y PUBLISHABLE con su clave pública sb_publishable_. Nunca subas claves secretas, contraseñas, bases ni archivos de inventario al repositorio.
4. Publica solamente el contenido de docs/ en un sitio HTTPS aprobado para iniciar sesión. Usa una URL estable que termine en / y conserva la ruta de publicación tras imprimir los QR. No requiere compilar ni instalar nada en las laptops cliente. Para desarrollo local se puede servir docs/ en localhost. Las etiquetas de localhost solo sirven para pruebas en esa computadora.
5. Prueba con datos ficticios, dos cuentas y dos equipos. Confirma que la red permite el acceso al sitio y a Supabase. Antes de utilizar datos de planta verifica la autorización de almacenamiento, privacidad, retención y respaldos.

### Asignar acceso desde el SQL Editor privado

Reemplaza los valores de ejemplo dentro del editor. Usa nombres distintos y uno de los roles indicados. La administración de usuarios se hace desde Supabase.

```sql
insert into pcb.members(id,display_name,role)
select id,'Lider de prueba','lider' from auth.users
where lower(email)=lower('lider@example.org')
on conflict (id) do update set role=excluded.role, display_name=excluded.display_name;
```

- **lider** carga Excel, imprime, verifica y retira sus propias cargas.
- **auditor** consulta y verifica. Puede leer los libros completos como los demás miembros.
- **admin** también puede retirar cualquier carga y consultar el historial central.
- Para revocar acceso elimina la membresía en pcb.members y gestiona la cuenta en Authentication. Los cambios se aplican a las consultas siguientes. Una copia ya descargada puede permanecer en el equipo.

## Operación

1. En Etiquetar selecciona un Excel .xlsx o .xlsm sin contraseña, de hasta 8 MiB. El archivo completo se guarda automáticamente en la base. Usa un encabezado de modelo por columna y códigos en formato texto. El lector reconoce Main Lot de 20 caracteres y Sub Lot de 24. Revisa códigos desconocidos y posibles duplicados antes de imprimir.
2. Indica área, responsable, fecha y unidad. Para una tarima mixta agrupa las columnas correspondientes. Para varios magazines usa una columna por unidad y confirma los números. El conteo físico es independiente de las lecturas Main y Sub.
3. Genera e imprime las fichas. El QR contiene un enlace con identificador aleatorio. Si cambia el material genera una ficha nueva y retira la anterior. Cada enlace apunta a la versión original.
4. En otra laptop entra al mismo sitio y selecciona Verificar en piso. Escanea con un lector 2D configurado como teclado, con el mismo idioma del equipo y sufijo Enter. También puedes abrir el enlace con la cámara del celular. Al iniciar sesión aparece la ficha con el desglose y los lotes. Si un Sub no coincide con el formato del Main anterior, aparece Revisar.
5. Escanea cada PCB de la muestra. Una coincidencia confirma la presencia de ese código en el archivo. El muestreo no certifica la unidad completa. Las lecturas se envían al servidor. Espera la confirmación o descarga el CSV antes de cerrar. El historial guarda los resultados declarados por la aplicación cliente y no es una certificación independiente.
6. Ver inventarios registrados permite buscar y retirar. Una versión idéntica conserva el primer propietario. El retiro elimina el Excel y sus enlaces compartidos para todos. El historial conserva los códigos verificados y los datos de las fichas. La vista de administrador muestra las últimas 500 entradas por tipo.

## Migración y pruebas

Las cuentas y los libros del programa de Windows no se transfieren automáticamente. Para probar etiquetas antiguas de Control de unidad (LDM1), registra el archivo original idéntico y escanea en Verificar en piso. Estas etiquetas contienen datos aportados por el emisor y no autentican la procedencia. Para el despliegue imprime los enlaces nuevos.

En Linux x64 con Node 24 ejecuta npm ci y npm test. La prueba usa PostgreSQL embebido con PGlite y dos sesiones de Chromium. Simula la autenticación y el transporte HTTP de Supabase. Comprueba importación de un libro sintético, apertura por enlace, permisos, coincidencia, repetición, ausencia y retiro. Falta validar el proyecto real y el escáner de planta después de publicar.
