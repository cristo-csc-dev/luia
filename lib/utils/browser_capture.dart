import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:web/web.dart' as web;

import 'simple_image_cropper.dart';

class WebViewCapture extends StatefulWidget {
  const WebViewCapture({super.key, required this.initialUrl});
  final String initialUrl;

  @override
  State<WebViewCapture> createState() => _BrowserCaptureState();
}

class _BrowserCaptureState extends State<WebViewCapture> {
  bool _busy = false;
  late final JSFunction _pasteListener = _paste.toJS;

  @override
  void initState() {
    super.initState();
    web.document.addEventListener('paste', _pasteListener);
  }

  @override
  void dispose() {
    web.document.removeEventListener('paste', _pasteListener);
    super.dispose();
  }

  void _paste(web.ClipboardEvent event) {
    if (_busy || ModalRoute.of(context)?.isCurrent != true) return;
    final file = event.clipboardData?.files.item(0);
    if (file == null || !file.type.startsWith('image/')) return;
    event.preventDefault();
    _import(() async => (await file.arrayBuffer().toDart).toDart.asUint8List());
  }

  Future<void> _open() async {
    try {
      final raw = widget.initialUrl.trim();
      final uri = Uri.parse(raw.contains('://') ? raw : 'https://$raw');
      if (['https', 'http'].contains(uri.scheme) &&
          uri.host.isNotEmpty &&
          await launchUrl(uri, webOnlyWindowName: '_blank')) {
        return;
      }
    } catch (_) {
      // Invalid URL or unavailable browser.
    }
    if (mounted) {
      _message(
        'No se pudo abrir el enlace. Comprueba la dirección del producto.',
      );
    }
  }

  Future<Uint8List> _capture() async {
    final stream = await web.window.navigator.mediaDevices
        .getDisplayMedia(
          web.DisplayMediaStreamOptions(audio: false.toJS, video: true.toJS),
        )
        .toDart;
    final video = web.HTMLVideoElement();
    try {
      video.muted = true;
      video.srcObject = stream;
      await video.play().toDart.timeout(const Duration(seconds: 10));
      final canvas = web.HTMLCanvasElement()
        ..width = video.videoWidth
        ..height = video.videoHeight;
      canvas.context2D.drawImage(video, 0, 0);
      return base64Decode(canvas.toDataURL().split(',').last);
    } finally {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
      video.srcObject = null;
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _import(Future<Uint8List?> Function() read) async {
    if (_busy) return;
    setState(() => _busy = true);
    var uploading = false;
    try {
      final bytes = await read();
      if (bytes == null || !mounted) return;
      final cropped = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(
          builder: (_) => SimpleImageCropper(imageBytes: bytes),
        ),
      );
      if (cropped == null || !mounted) return;
      uploading = true;
      final ref = FirebaseStorage.instance.ref(
        'wish_images/${const Uuid().v4()}.png',
      );
      await ref.putData(cropped, SettableMetadata(contentType: 'image/png'));
      final url = await ref.getDownloadURL();
      if (mounted) Navigator.of(context).pop(url);
    } catch (_) {
      if (mounted) {
        _message(
          uploading
              ? 'No se pudo guardar la imagen. Vuelve a intentarlo.'
              : 'No se obtuvo la imagen. Puedes pegar una captura o elegir un archivo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Imagen del producto')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    '1. Busca la imagen',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Abre la tienda en otra pestaña y deja la imagen a la vista. Después vuelve a Luia.',
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _open,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Abrir producto'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    '2. Captura y recorta',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Selecciona solo la pestaña del producto. Luia tomará una captura y dejará de compartir de inmediato. Solo se subirá el recorte que confirmes.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _import(_capture),
                    icon: const Icon(Icons.screenshot_monitor),
                    label: const Text('Capturar pestaña'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'También puedes copiar la imagen y pegarla aquí con Ctrl+V o ⌘V.',
                  ),
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _import(() async {
                            final file = await ImagePicker().pickImage(
                              source: ImageSource.gallery,
                            );
                            return file?.readAsBytes();
                          }),
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('Elegir archivo'),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
