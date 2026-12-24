# Configuración de la app web en Firebase Hosting

Consulta [el despliegue por servicio](deployment.md). Hostinger sirve la portada PHP y las páginas públicas.

## Preparación por dominio

1. Vincular app.luia.app al sitio luia-app en Firebase Hosting.
2. Añadir `app.luia.app` en Firebase Authentication > Settings > Authorized domains.
   No incluir `https://` ni rutas. Este ajuste es remoto y no se aplica con
   `firebase deploy`.
3. Revisar la configuración CORS activa del bucket antes de actualizarla:

   ```powershell
   gcloud storage buckets describe gs://luia-48689.firebasestorage.app --format="default(cors_config)"
   ```

   Incorporar el origen HTTPS definitivo a `storage-cors.json`, conservando los
   orígenes que sigan en uso. Para producción, permitir también las operaciones
   de subida y edición que necesite la app. Aplicar el archivo reemplaza la
   configuración CORS completa del bucket:

   ```powershell
   gcloud storage buckets update gs://luia-48689.firebasestorage.app --cors-file=storage-cors.json
   ```

Las funciones existentes invocadas por la app son callable y gestionan CORS.
Los permisos de datos siguen dependiendo de Firebase Authentication, las reglas
de Firestore/Storage y las validaciones de las funciones.

## Comprobación desde la URL pública

- Entrar directamente a una ruta interna y recargarla.
- Iniciar y cerrar sesión con una cuenta de prueba.
- Leer datos y crear/editar un elemento de prueba.
- Subir y visualizar una imagen de prueba.
- Invocar las funciones de la app y comprobar la consola y la pestaña Network.

El 19 de diciembre de 2026 se aplicó y verificó mediante las API de Firebase
el dominio autorizado `app.luia.app` y el origen CORS `https://app.luia.app`.
Se conservaron los dominios y las reglas CORS remotas existentes.
El script `scripts/configure-web-firebase.cjs` permite repetir esa configuración
con una sesión existente de Firebase CLI; no imprime credenciales.
