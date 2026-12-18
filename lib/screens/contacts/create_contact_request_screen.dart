
import 'package:flutter/material.dart';
import 'package:luia/auth/user_auth.dart';
import 'package:luia/dao/user_dao.dart';

class CreateContactRequestScreen extends StatefulWidget {
  const CreateContactRequestScreen({super.key});

  @override
  State<CreateContactRequestScreen> createState() => _CreateContactRequestScreenState();
}

class _CreateContactRequestScreenState extends State<CreateContactRequestScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _messageController = TextEditingController();
  String _senderEmail = '';
  bool _isMessageCustomized = false;

  String get _senderName {
    final name = _nameController.text.trim();
    return name.isNotEmpty ? name : _senderEmail;
  }

  void _updateDefaultMessage() {
    if (_isMessageCustomized) return;
    final name = _senderName;
    final defaultName = name.isNotEmpty ? name : 'un amigo';
    _messageController.text =
        'Hola, soy $defaultName. ¿Me agregas como luia-contacto?';
  }

  @override
  void initState() {
    super.initState();
    final currentUser = UserAuth.instance.getCurrentUser();
    _senderEmail = currentUser.email?.trim() ?? '';
    final name = currentUser.displayName?.trim() ?? '';
    _nameController.text = name.isNotEmpty ? name : _senderEmail;
    _updateDefaultMessage();
    _nameController.addListener(_updateDefaultMessage);
  }

  void _addContact() async {
    // Aquí es donde se conectará con la base de datos o el servicio
    // para añadir el contacto. Por ahora, solo imprimimos los datos.
    final name = _senderName;
    final email = _emailController.text.trim();
    final message = _messageController.text;
    
    //try {
      if (name.isNotEmpty && email.isNotEmpty) {
        await UserDao().sendContactRequest(email: email, name: name, message: message);
        print('Añadir contacto: $name, $email');
        Navigator.of(context).pop();
      } else {
        // Mostrar un mensaje de error si los campos están vacíos
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Por favor, rellena todos los campos.')),
        );
      }
    /*} catch (e, stacktrace) {
      // Manejar errores al enviar la solicitud de contacto
      dev.log('Error al enviar la solicitud de contacto: $e\n$stacktrace');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((e as Exception).toString())),
      );
    }*/ 
  }

  @override
  void dispose() {
    _nameController.removeListener(_updateDefaultMessage);
    _nameController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Añadir Contacto'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Tu nombre o alias',
                  hintText: 'Cómo te verá tu contacto',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Por favor, introduce tu nombre o alias.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email del contacto',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Por favor, introduce el email del contacto.';
                  }
                  if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                    return 'Introduce un email válido.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _messageController,
                onChanged: (_) => _isMessageCustomized = true,
                decoration: const InputDecoration(
                  labelText: 'Mensaje personalizado (opcional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3, // Define el área de texto de 3 líneas
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _addContact,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Enviar Solicitud'),
              ),
          ],
        ),
      ),
    );
  }
}
