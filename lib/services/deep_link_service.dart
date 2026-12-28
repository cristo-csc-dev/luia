// lib/services/deep_link_service.dart
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:luia/utils/shared_wish_link.dart';

class DeepLinkService {
  final StreamController<Uri> _linkStreamController =
      StreamController<Uri>.broadcast();
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;

  Stream<Uri> get linkStream => _linkStreamController.stream;

  Future<void> init() async {
    await _initLinks();
  }

  void dispose() {
    _subscription?.cancel();
    _linkStreamController.close();
  }

  Future<void> _initLinks() async {
    try {
      // On Android app_links delivers the initial intent on the stream too.
      final Uri? initialUri =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? null
          : await _appLinks.getInitialLink();
      if (_linkStreamController.isClosed) return;
      debugPrint('DeepLinkService: initialUri=$initialUri');
      if (initialUri != null) {
        _linkStreamController.add(initialUri);
      }
    } on FormatException catch (e) {
      debugPrint('DeepLink initial URI error: $e');
    }

    if (_linkStreamController.isClosed) return;
    _subscription = _appLinks.uriLinkStream.listen(
      (Uri uri) {
        debugPrint('DeepLinkService: uriLinkStream event: $uri');
        _linkStreamController.add(uri);
      },
      onError: (Object err) {
        debugPrint('DeepLink stream error: $err');
      },
    );
  }

  void handleUri(Uri uri, BuildContext context) {
    debugPrint('DeepLinkService.handleUri: received uri=$uri');

    final location = locationFromSharedUri(uri);
    if (location.isEmpty) {
      debugPrint('DeepLinkService: resolved empty location for uri=$uri');
      return;
    }

    debugPrint('DeepLinkService: resolved location=$location');
    final router = GoRouter.of(context);
    if (router.routeInformationProvider.value.uri.toString() != location) {
      router.go(location);
    }
  }
}
