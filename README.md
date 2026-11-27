# luia

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Compilar iOS con Codemagic desde Windows

El repositorio incluye `codemagic.yaml`, con Flutter 3.41.1 (la version usada
actualmente por este proyecto) y dos flujos que se ejecutan manualmente.
El flujo `ios-app-store` sube el IPA automaticamente a App Store Connect.
El envio a revision y la publicacion en la tienda siguen siendo manuales.

### Primera compilacion, sin credenciales de Apple

1. Sube el proyecto a tu repositorio Git, incluyendo `pubspec.lock`, la carpeta
   `ios`, `ios/Runner/GoogleService-Info.plist` y `codemagic.yaml`.
2. En Codemagic, selecciona **Add application** y conecta el repositorio.
3. Selecciona la rama y la configuracion `codemagic.yaml`.
4. Ejecuta **ios-unsigned**. Comprueba que termina correctamente.

Este flujo genera una app sin firma para verificar la compilacion; no permite
instalarla directamente en un iPhone.

### Generar un IPA para TestFlight / App Store

Necesitas una suscripcion activa a Apple Developer Program.

1. Registra el identificador **com.luia** en Apple Developer y crea la app con
   ese mismo identificador en App Store Connect.
2. En **Codemagic > Team settings > codemagic.yaml settings > Code signing
   identities**, configura un certificado Apple Distribution con su clave
   privada y un perfil de distribucion App Store para **com.luia**. Puedes
   subirlos o usar la integracion con App Store Connect para obtenerlos.
3. Configura la clave API en **Team integrations > Developer Portal** con el
   nombre exacto **luia**, que es el referenciado en `codemagic.yaml`.
4. Ejecuta **ios-app-store**. El IPA se sube a App Store Connect y tambien queda
   disponible en los artefactos del build.

El flujo aplica los perfiles con `xcode-project use-profiles` y exporta el IPA.
El numero de build usa `14 + PROJECT_BUILD_NUMBER` para superar el build 14
actual. Si ya has subido un numero mayor a Apple, ajusta esa base en el YAML.
El contador pertenece a la aplicacion de Codemagic: conserva esa aplicacion
para mantener la secuencia.

Tras el procesamiento de Apple, la compilacion aparecera en App Store Connect.
Completa alli cualquier requisito pendiente, como la informacion de cifrado,
y configura los testers de TestFlight. El flujo no envia automaticamente la
compilacion a revision beta ni a revision de App Store.

### Firebase y archivos en Git

El plist de Firebase esta incluido en los recursos del target Runner. Su
`BUNDLE_ID` coincide con `com.luia` y con `lib/firebase_options.dart`.
Es configuracion cliente, no una clave privada de cuenta de servicio.

Incluye los archivos lock de dependencias en Git. No subas `.env`, claves `.p8`,
certificados `.p12`, perfiles de firma, keystores, `node_modules`, `.dart_tool`
ni `build`; estan excluidos por `.gitignore`. Las credenciales de firma se
configuran exclusivamente en Codemagic.

Cuando una compilacion macOS genere `ios/Podfile.lock`, incorporalo a Git para
fijar tambien las dependencias nativas. No puede generarse con CocoaPods en
este entorno Windows.

Documentacion:
- https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/
- https://docs.codemagic.io/yaml-code-signing/signing-ios/
