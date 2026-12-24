# Portada de luia.app

Sube el contenido de public_html a la raíz pública de luia.app en Hostinger. Usa PHP 8.2 o superior con cURL. Si existe un index.html predeterminado, guárdalo fuera de la raíz para que se sirva index.php. Excluye / de la caché de página completa si está activa.

Publica index.mp4, index.jpg, index.html u otro formato en gs://luia-48689.firebasestorage.app/index/. Se compara updated en cada carga. Puedes sobrescribir el mismo nombre. Usa HTML autónomo en UTF-8 con recursos incrustados o URL absolutas. Se muestra en un iframe aislado. Los formatos desconocidos se enlazan.

Firebase debe permitir listar y leer esa carpeta públicamente. Reserva la escritura a administradores. No se requieren claves ni MySQL.

Sube también .htaccess y .well-known/assetlinks.json. Usa la misma raíz para www y el dominio principal. Si hay reglas previas, integra las de .htaccess antes de las redirecciones generales. Mantén construction.html fuera del directorio público como archivo histórico. No subas el ZIP antiguo que solo contenía la portada.

Consulta [la guía de despliegue](../docs/deployment.md).
