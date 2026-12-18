import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

/// A seasonal welcome on Home only; shared links keep their destination.
class ReyesWelcomeScreen extends StatefulWidget {
  const ReyesWelcomeScreen({super.key, required this.child});

  final Widget child;

  @override
  State<ReyesWelcomeScreen> createState() => _ReyesWelcomeScreenState();
}

class _ReyesWelcomeScreenState extends State<ReyesWelcomeScreen>
    with WidgetsBindingObserver {
  static const _campaign = 'reyes2027';
  // Preview without changing the account's dismissal state.
  static const _preview = kDebugMode && bool.fromEnvironment('REYES_PREVIEW');
  static final _dismissedUsers = <String>{};
  VideoPlayerController? _controller;
  String? _userId;
  bool _showHome = false;
  bool _showWelcome = false;
  bool _finished = false;
  bool _resumePlayback = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GoRouterState.of(context).uri.path != '/home') {
      _finish(markDismissed: false);
      return;
    }
    if (_started) return;
    _started = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final userId = FirebaseAuth.instance.currentUser?.uid;
    _userId = userId;
    if (userId == null ||
        (!_preview &&
            (now.isBefore(DateTime(2026, 12, 1)) ||
                !now.isBefore(DateTime(2027, 1, 7)) ||
                _dismissedUsers.contains(userId)))) {
      _finish(markDismissed: false);
      return;
    }
    try {
      if (!_preview) {
        final profile = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 10));
        if (!mounted || _finished) return;
        final campaigns = profile.data()?['campaigns'];
        if (campaigns is Map &&
            campaigns[_campaign] is Map &&
            campaigns[_campaign]['dismissedAt'] != null) {
          _dismissedUsers.add(userId);
          debugPrint('Reyes welcome skipped: already dismissed');
          _finish(markDismissed: false);
          return;
        }
      }
      if (!mounted || _finished) return;
      setState(() => _showWelcome = true);
      final url = await FirebaseStorage.instance
          .refFromURL('gs://luia-48689.firebasestorage.app/videos/Reyes.mp4')
          .getDownloadURL()
          .timeout(const Duration(seconds: 8));
      if (!mounted || _finished) return;
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      _controller = controller;
      controller.addListener(_onVideoChanged);
      await controller.initialize().timeout(const Duration(seconds: 25));
      if (!mounted || _finished) return;
      await controller.setVolume(0);
      if (!mounted || _finished) return;
      // Attach VideoPlayer's surface before starting the playback clock.
      setState(() {});
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _finished) return;
      await controller.play();
      if (mounted && !_finished) setState(() {});
    } catch (error) {
      debugPrint('Reyes welcome unavailable: $error');
      _finish(markDismissed: false);
    }
  }

  void _onVideoChanged() {
    if (!mounted || _finished) return;
    final value = _controller!.value;
    if (value.hasError) {
      debugPrint('Reyes playback failed: ${value.errorDescription}');
      _finish(markDismissed: false);
    } else if (value.isInitialized &&
        value.duration > Duration.zero &&
        value.position >= value.duration) {
      _finish(markDismissed: true);
    } else {
      setState(() {});
    }
  }

  void _finish({required bool markDismissed}) {
    if (!mounted || _finished) return;
    _finished = true;
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onVideoChanged);
      unawaited(controller.dispose());
    }
    if (markDismissed && !_preview && _userId != null) {
      _dismissedUsers.add(_userId!);
      unawaited(_saveDismissal(_userId!));
    }
    setState(() => _showHome = true);
  }

  Future<void> _saveDismissal(String userId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'campaigns': {
          _campaign: {'dismissedAt': FieldValue.serverTimestamp()},
        },
      }, SetOptions(merge: true));
    } catch (error) {
      // Permit another attempt next session if the profile could not be saved.
      debugPrint('Could not save Reyes dismissal: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.resumed) {
      if (_resumePlayback) unawaited(controller.play());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (state == AppLifecycleState.inactive) {
        _resumePlayback = controller.value.isPlaying;
      }
      unawaited(controller.pause());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.removeListener(_onVideoChanged);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showHome || !_showWelcome) return widget.child;
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _finish(markDismissed: true);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF16043B),
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: ready
                    ? AspectRatio(
                        aspectRatio: controller.value.aspectRatio,
                        child: VideoPlayer(controller),
                      )
                    : const CircularProgressIndicator(color: Colors.white),
              ),
              if (ready && controller.value.isBuffering)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              Positioned(
                right: 12,
                top: 8,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.black54,
                  ),
                  onPressed: () => _finish(markDismissed: true),
                  child: const Text('Omitir'),
                ),
              ),
              if (ready)
                Positioned(
                  bottom: 12,
                  left: 12,
                  child: Row(
                    children: [
                      IconButton.filled(
                        tooltip: controller.value.isPlaying
                            ? 'Pausar'
                            : 'Reproducir',
                        onPressed: () => controller.value.isPlaying
                            ? controller.pause()
                            : controller.play(),
                        icon: Icon(
                          controller.value.isPlaying
                              ? Icons.pause
                              : Icons.play_arrow,
                        ),
                      ),
                      IconButton.filled(
                        tooltip: controller.value.volume == 0
                            ? 'Activar sonido'
                            : 'Silenciar',
                        onPressed: () => controller.setVolume(
                          controller.value.volume == 0 ? 1 : 0,
                        ),
                        icon: Icon(
                          controller.value.volume == 0
                              ? Icons.volume_off
                              : Icons.volume_up,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
