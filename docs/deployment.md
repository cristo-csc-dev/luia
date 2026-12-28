# Despliegue de Luia

Ejecuta los comandos de PowerShell desde la raíz, donde están firebase.json y .firebaserc. Los dos sitios pertenecen al mismo proyecto. Los nombres app y landing ya están asignados en .firebaserc.

~~~powershell
Set-Location 'C:\Users\cristobal_sc\AndroidStudioProjects\luia'
firebase.cmd hosting:sites:list --project luia-48689
~~~

Si la sesión ha caducado, ejecuta `firebase.cmd login`. Usa Flutter del proyecto, Firebase CLI y Node.js 22. El flujo de GitHub Actions compila la web, pero no la publica.

## 1. Aplicación Flutter en Firebase Hosting

En Firebase Console → Hosting, selecciona el sitio luia-app y comprueba que app.luia.app figure conectado con HTTPS. Si falta, añade el dominio y aplica en el proveedor DNS solo los registros que indique Firebase para ese subdominio. No lo redirijas al directorio PHP. Comprueba los dominios autorizados en Authentication y el origen de Storage según [la configuración web](hostinger-web.md).

~~~powershell
flutter pub get
flutter build web --release
if ($LASTEXITCODE -eq 0) { firebase.cmd deploy --only "hosting:app" --project luia-48689 }
~~~

Publica build/web en luia-app.web.app y luia-app.firebaseapp.com, además del dominio personalizado vinculado. Comprueba el inicio de sesión y recarga una ruta interna. Para actualizar enlaces en instalaciones móviles hay que distribuir una nueva versión de la app.

## 2. Web pública en Hostinger

Sigue [la guía de Hostinger](../hostinger/README.md). El contacto de privacidad y soporte es support@luia.app. Haz copia de la web anterior. Comprueba que luia.app y www.luia.app sirvan la web desde Hostinger antes de activar las redirecciones de Firebase para evitar bucles.

- Abre /privacy_policy.html, /soporte.html y /home/profile/delete-account/ en el dominio público.
- Comprueba en ambos dominios que https://app.luia.app/.well-known/assetlinks.json y https://www.luia.app/.well-known/assetlinks.json responden con JSON y estado 200 sin redirección. Revisa [las firmas Android](assetlinks_instructions.md).
- Abre en navegador un enlace /wish/ID y otro /list/ID/wish/ID?ownerId=USUARIO con datos de prueba. Verifica que se conservan los parámetros hasta después del inicio de sesión.
- Si la clave web tiene restricciones de origen, comprueba los dos dominios públicos para el acceso a Identity Toolkit. Prueba el borrado completo solo en un entorno de prueba.

## 3. Páginas de continuación de Firebase Auth

~~~powershell
firebase.cmd deploy --only "hosting:landing" --project luia-48689
~~~

Publica firebase_hosting/public en luia-48689.firebaseapp.com y luia-48689.web.app. Ambos dominios sirven el mismo sitio. Comprueba /email-verified/ y /password-reset/ antes de cambiar las funciones. La raíz sirve para correos antiguos. Las páginas informativas no validan códigos. Firebase Auth se encarga de ello en /__/auth/action. Las antiguas rutas públicas deben responder con 302 hacia Hostinger.

## 4. Cloud Functions

Instala dependencias desde la raíz si es una instalación nueva o cambió el archivo de bloqueo. La configuración ejecuta lint y compilación antes del despliegue.

~~~powershell
npm.cmd --prefix functions ci
firebase.cmd deploy --only "functions:sendWelcomeEmail,functions:sendCustomPasswordReset" --project luia-48689
~~~

Comprueba los dos flujos con una cuenta de prueba y correos nuevos. Las URL de continuación no cambian en los mensajes ya enviados.

Para publicar el backend completo, incluido deleteMyAccount y los triggers, usa en su lugar el siguiente comando. Revisa cualquier aviso de eliminación antes de continuar.

~~~powershell
firebase.cmd deploy --only functions --project luia-48689
~~~

Para publicar únicamente el borrado y sus triggers consulta [la guía de eliminación](../functions/ACCOUNT_DELETION.md). Los comandos de Hosting no cambian DNS, reglas de Firestore o Storage ni los archivos de Hostinger.
