import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ReservationButton extends StatefulWidget {
  final ButtonStyle style;
  final String owner, list, item, uid;
  ReservationButton({
    required this.style,
    required this.owner,
    required this.list,
    required this.item,
    required this.uid,
  }) : super(key: ValueKey((owner, list, item, uid)));

  @override
  State<ReservationButton> createState() => _ReservationButtonState();
}

typedef _Doc = DocumentSnapshot<Map<String, dynamic>>;

class _ReservationButtonState extends State<ReservationButton> {
  late final lock = FirebaseFirestore.instance.doc(
    'wishReservations/${widget.owner}/lists/${widget.list}/items/${widget.item}',
  );
  late final details = lock.collection('holders').doc(widget.uid);
  late var status = confirmed(lock);
  late var personal = confirmed(details);
  bool busy = false;

  // Each subscription needs a fresh listener, including after closing the editor.
  Stream<_Doc> confirmed(DocumentReference<Map<String, dynamic>> ref) =>
      Stream<_Doc>.multi((events) {
        Timer? timer;
        void waitForServer() {
          timer ??= Timer(const Duration(seconds: 12), () {
            events.addError(TimeoutException('Sin confirmación de Firestore'));
          });
        }

        waitForServer();
        final subscription = ref
            .snapshots(includeMetadataChanges: true)
            .listen(
              (doc) {
                if (doc.metadata.isFromCache || doc.metadata.hasPendingWrites) {
                  waitForServer();
                  return;
                }
                timer?.cancel();
                timer = null;
                events.add(doc);
              },
              onError: (Object error) {
                timer?.cancel();
                events.addError(error);
              },
              onDone: () {
                timer?.cancel();
                events.close();
              },
            );
        events.onCancel = () {
          timer?.cancel();
          return subscription.cancel();
        };
      });

  void refresh() {
    status = confirmed(lock);
    personal = confirmed(details);
  }

  Future<void> save([Map<String, dynamic>? data, bool cancel = false]) async {
    setState(() => busy = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      if (cancel) {
        batch.delete(details);
        batch.delete(lock);
      } else if (data == null) {
        batch.set(lock, <String, dynamic>{});
        batch.set(details, <String, dynamic>{
          'notes': '',
          'orderNumber': '',
          'orderUrl': '',
        });
      } else {
        batch.update(details, data);
      }
      await batch.commit().timeout(const Duration(seconds: 15));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              cancel
                  ? 'Reserva cancelada'
                  : data == null
                  ? 'Has reservado este deseo'
                  : 'Datos guardados',
            ),
          ),
        );
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'La operación sigue pendiente. Se comprobará al recuperar la conexión.',
            ),
          ),
        );
      }
    } on FirebaseException catch (error) {
      debugPrint('Error al guardar la reserva (${error.code})');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo completar la operación. Comprueba el estado de la reserva.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          refresh();
        });
      }
    }
  }

  Future<void> edit(Map<String, dynamic> data) async {
    final form = GlobalKey<FormState>();
    final values = Map<String, dynamic>.from(data);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mi reserva'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Solo tú puedes ver estos datos.'),
              for (final (field, label, limit) in [
                ('orderNumber', 'Número de pedido', 150),
                ('orderUrl', 'Enlace del pedido', 2048),
                ('notes', 'Notas', 2000),
              ])
                TextFormField(
                  initialValue: data[field] as String?,
                  decoration: InputDecoration(labelText: label),
                  maxLength: limit,
                  maxLines: field == 'notes' ? 4 : 1,
                  keyboardType: field == 'orderUrl' ? TextInputType.url : null,
                  validator: (input) {
                    final value = input?.trim() ?? '';
                    if (field != 'orderUrl' || value.isEmpty) return null;
                    final uri = Uri.tryParse(value);
                    return uri != null &&
                            uri.host.isNotEmpty &&
                            (value.startsWith('https://') ||
                                value.startsWith('http://'))
                        ? null
                        : 'Introduce una URL http o https';
                  },
                  onSaved: (v) => values[field] = v?.trim() ?? '',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar reserva'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                form.currentState!.save();
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (result) return save(values);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cancelar la reserva?'),
        content: const Text(
          'Se borrarán los datos del pedido y otro contacto podrá reservar este deseo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mantener'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancelar reserva'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await save(null, true);
  }

  Widget watch(Stream<_Doc> stream, Widget Function(_Doc) render) =>
      StreamBuilder<_Doc>(
        key: ObjectKey(stream),
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            final code = error is FirebaseException ? error.code : 'unknown';
            if (code == 'permission-denied') return const SizedBox.shrink();
            debugPrint('Error al consultar la reserva ($code)');
            return Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('No se pudo consultar la reserva'),
                TextButton(
                  onPressed: () => setState(refresh),
                  child: const Text('Reintentar'),
                ),
              ],
            );
          }
          final doc = snapshot.data;
          if (doc == null || busy) {
            return const Text('Comprobando reserva…');
          }
          return render(doc);
        },
      );

  @override
  Widget build(BuildContext context) => watch(status, (doc) {
    if (!doc.exists) {
      return ElevatedButton.icon(
        style: widget.style,
        onPressed: () => save(),
        icon: const ExcludeSemantics(
          child: Text('🙋', style: TextStyle(fontSize: 18, height: 1)),
        ),
        label: const Text('Yo me ocupo'),
      );
    }
    return watch(
      personal,
      (mine) => mine.exists
          ? ElevatedButton.icon(
              style: widget.style,
              onPressed: () => edit(mine.data()!),
              icon: const Icon(Icons.edit_note, size: 18),
              label: const Text('Ver reserva'),
            )
          : ElevatedButton.icon(
              style: widget.style,
              onPressed: null,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Ya reservado'),
            ),
    );
  });
}
