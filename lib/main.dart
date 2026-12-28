import 'dart:async';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:luia/auth/user_auth.dart';
import 'firebase_options.dart';
import 'package:luia/routes.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:luia/services/contacts_manager.dart';
import 'package:luia/services/deep_link_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {

  if (kIsWeb) usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb && kReleaseMode) {
    ErrorWidget.builder = (details) {
      debugPrint('Error de interfaz: ${details.exceptionAsString()}\n${details.stack}');
      return const ColoredBox(
        color: Colors.white,
        child: Center(
          child: Text(
            'No se pudo mostrar esta sección. Recarga la página.',
            textDirection: TextDirection.ltr,
            style: TextStyle(inherit: false, color: Colors.black, fontSize: 16),
          ),
        ),
      );
    };
  }

  try {
    final firebaseOptions = DefaultFirebaseOptions.currentPlatform;
    debugPrint('Firebase init: project=${firebaseOptions.projectId} appId=${firebaseOptions.appId}');
    await Firebase.initializeApp(
      options: firebaseOptions,
    );
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
    // En web el logger estático abre Firestore con opciones predeterminadas
    // antes de que la primera consulta aplique la caché persistente.
    if (!kIsWeb) {
      await FirebaseFirestore.setLoggingEnabled(true);
    }
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') {
      rethrow;
    }
  }

  runApp(MyApp());
}

class MyApp extends StatefulWidget {

  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();

}

class _MyAppState extends State<MyApp> {
  late final GoRouter _router;
  late final DeepLinkService _deepLinkService;
  StreamSubscription<Uri>? _deepLinkSubscription;

  @override
  void initState() {
    super.initState();
    _router = getRouter(UserAuth.instance);
    _deepLinkService = DeepLinkService();

    // Escuchar cambios de estado de autenticación para cargar/limpiar contactos
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        ContactsManager.instance.loadForCurrentUser();
        ContactsManager.instance.startRealtimeUpdates();
      } else {
        ContactsManager.instance.clear();
      }
    });

    _deepLinkSubscription = _deepLinkService.linkStream.listen((uri) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final linkContext = _router.routerDelegate.navigatorKey.currentContext;
        if (linkContext != null) {
          _deepLinkService.handleUri(uri, linkContext);
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });

    _deepLinkService.init();
  }

  @override
  void dispose() {
    _deepLinkSubscription?.cancel();
    _deepLinkService.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return MaterialApp.router(
      title: 'Luia',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blueGrey,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.blueGrey,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Colors.blueGrey,
        ),
      ),
      routerConfig: _router,
    );
  }
}
