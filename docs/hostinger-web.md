# Luia web en Hostinger

La app usa el proyecto Firebase `luia-48689`. Hostinger sirve los archivos
estáticos; no es necesario un backend PHP para acceder a Firebase.

## Preparación por dominio

1. Usar `https://app.luia.app` como origen de la aplicación. Mantener las páginas
   actuales de `https://www.luia.app` en su directorio existente. Crear el
   subdominio `app` en Hostinger con un directorio independiente y HTTPS.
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

## Compilación y publicación

```powershell
flutter build web --release
```

Subir el contenido de `build/web` al directorio del dominio en Hostinger,
incluido `.htaccess`. El archivo `web/.htaccess` configura la entrada a rutas
de Flutter y la revalidación de los archivos de arranque. Comprobar que se haya
copiado al resultado de compilación. Estas instrucciones suponen publicación
en la raíz del dominio o subdominio, no en una subcarpeta.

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

Queda pendiente crear el subdominio en Hostinger, publicar la compilación y
validar los flujos anteriores desde la URL pública.
