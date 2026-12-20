import 'package:flutter/material.dart';

import '../../services/admin_session.dart';
import '../../theme/app_theme.dart';
import '../access_code.dart';

/// Affiche [builder] quand cet appareil a déverrouillé la partie sécurisée de
/// l'administration, sinon demande le code (une seule fois par téléphone).
class AdminSessionGate extends StatefulWidget {
  const AdminSessionGate({
    super.key,
    required this.lockedTitle,
    required this.lockedMessage,
    required this.builder,
  });

  final String lockedTitle;
  final String lockedMessage;
  final WidgetBuilder builder;

  @override
  State<AdminSessionGate> createState() => _AdminSessionGateState();
}

class _AdminSessionGateState extends State<AdminSessionGate> {
  @override
  void initState() {
    super.initState();
    AdminSession.instance.ensureChecked();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminSession.instance,
      builder: (context, _) {
        final unlocked = AdminSession.instance.unlocked;
        if (unlocked == null) return const Center(child: CircularProgressIndicator());
        if (!unlocked) return AdminUnlockView(title: widget.lockedTitle, message: widget.lockedMessage);
        return widget.builder(context);
      },
    );
  }
}

/// Écran de saisie du code de la boîte de réception.
class AdminUnlockView extends StatefulWidget {
  const AdminUnlockView({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  State<AdminUnlockView> createState() => _AdminUnlockViewState();
}

class _AdminUnlockViewState extends State<AdminUnlockView> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = normalizeAccessCode(_code.text);
    if (code.isEmpty) {
      setState(() => _error = 'Saisissez le code de la boîte de réception.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await AdminSession.instance.unlock(code);
      if (!mounted) return;
      // En cas de succès, le parent (AdminSessionGate) remplace cet écran.
      if (!ok) {
        setState(() {
          _busy = false;
          _error = 'Code incorrect. Vérifiez-le (12 caractères, lettres et chiffres).';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Connexion impossible : vérifiez internet puis réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.lock_outline_rounded, size: 44, color: AppColors.primary),
        const SizedBox(height: 16),
        Text(widget.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Text(widget.message, textAlign: TextAlign.center),
        const SizedBox(height: 22),
        TextField(
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          textAlign: TextAlign.center,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(labelText: 'Code de la boîte de réception', errorText: _error),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(_busy ? 'Vérification…' : 'Déverrouiller'),
          ),
        ),
      ],
    );
  }
}
