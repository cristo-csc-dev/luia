# Android App Links de Luia

El paquete com.luia acepta enlaces HTTPS de dos dominios. Los nuevos enlaces compartidos usan app.luia.app. El manifiesto mantiene www.luia.app para enlaces anteriores.

| Dominio | Archivo fuente | Publicación |
| --- | --- | --- |
| app.luia.app | web/.well-known/assetlinks.json | Firebase Hosting, destino app |
| www.luia.app | hostinger/public_html/.well-known/assetlinks.json | Hostinger |

## Firmas

Compara las huellas SHA-256 de ambos archivos con el certificado **de firma de la aplicación** de Play Console. El certificado de subida del AAB puede ser distinto. Conserva solo las firmas que deban abrir los enlaces. La huella que empieza por EB:38 corresponde al APK debug local. Para validar una distribución concreta, comprueba el certificado del APK instalado.

## Publicación desde la raíz de Luia

Firebase Hosting sirve el JSON estático con appAssociation en NONE. Verifica que app.luia.app esté vinculado al sitio luia-app. No redirijas la URL de asociación a otro dominio.

~~~powershell
flutter build web --release
if ($LASTEXITCODE -ne 0) { throw 'Error al compilar la web' }
if (!(Test-Path build/web/.well-known/assetlinks.json)) { throw 'Falta assetlinks.json' }
firebase.cmd deploy --only hosting:app --project luia-48689
Invoke-RestMethod https://app.luia.app/.well-known/assetlinks.json | ConvertTo-Json -Depth 6
~~~

El JSON debe incluir com.luia y la relación delegate_permission/common.handle_all_urls. Comprueba también www.luia.app. Ambos deben devolver 200 directamente y application/json.

Genera y distribuye una nueva versión de Android con el manifiesto actualizado. Incrementa el número de compilación para Play si ya está publicado.

~~~powershell
flutter build appbundle --release
~~~

## Prueba en un dispositivo Android 12 o superior

Instala la versión nueva, conecta el teléfono y ejecuta desde PowerShell con adb disponible.

~~~powershell
adb shell pm verify-app-links --re-verify com.luia
# Espera unos minutos antes de consultar el resultado.
adb shell pm get-app-links --user cur com.luia
adb shell am start -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d https://app.luia.app/
~~~

Comprueba que app.luia.app aparezca como verified y que esté habilitada la apertura de enlaces compatibles. Prueba también un deseo real con la app cerrada y abierta, tras iniciar sesión y desde un navegador sin la app instalada. No fuerces el paquete en am start, para comprobar que Android lo elige por sí mismo.
