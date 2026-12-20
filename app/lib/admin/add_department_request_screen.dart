import 'package:flutter/material.dart';

import '../models/department.dart';
import '../models/department_request.dart';
import '../services/firestore_service.dart';
import 'widgets/admin_field.dart';

/// Ajoute à la boîte une inscription reçue autrement que par le site : SMS de
/// secours envoyé par le visiteur, appel téléphonique, message WhatsApp…
class AddDepartmentRequestScreen extends StatefulWidget {
  const AddDepartmentRequestScreen({super.key, this.initialDept = ''});

  final String initialDept;

  @override
  State<AddDepartmentRequestScreen> createState() => _AddDepartmentRequestScreenState();
}

class _AddDepartmentRequestScreenState extends State<AddDepartmentRequestScreen> {
  final _nom = TextEditingController();
  final _contact = TextEditingController();
  final _localite = TextEditingController();
  final _message = TextEditingController();
  late String _dept = widget.initialDept;
  final Set<String> _days = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [_nom, _contact, _localite, _message]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    final error = DepartmentRequest.validateManual(
      dept: _dept,
      nom: _nom.text,
      contact: _contact.text,
      localite: _localite.text,
      message: _message.text,
    );
    if (error != null) return _snack(error);
    setState(() => _saving = true);
    try {
      await FirestoreService.instance.addManualDepartmentRequest(
        DepartmentRequest(
          id: '',
          dept: _dept,
          nom: _nom.text.trim(),
          contact: _contact.text.trim(),
          localite: _localite.text.trim(),
          jours: [for (final day in weekDays) if (_days.contains(day)) day],
          message: _message.text.trim(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Ajout impossible : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter une inscription')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Inscription reçue autrement', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  const Text('Recopiez ici une inscription reçue par SMS, par appel ou sur WhatsApp : elle rejoint les autres dans la boîte.'),
                  const SizedBox(height: 14),
                  AdminChoiceField(
                    label: 'Département *',
                    value: _dept,
                    options: {for (final d in departmentCatalog) d.code: d.name},
                    emptyLabel: 'Choisir',
                    onChanged: (v) => setState(() => _dept = v),
                  ),
                  AdminTextField(controller: _nom, label: 'Nom et prénom *', maxLength: 95, textCapitalization: TextCapitalization.words),
                  AdminTextField(
                    controller: _contact,
                    label: 'Téléphone ou e-mail *',
                    keyboardType: TextInputType.emailAddress,
                    maxLength: 150,
                  ),
                  AdminTextField(controller: _localite, label: 'Église ou localité (facultatif)', maxLength: 120),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('Disponibilités (facultatif)', style: theme.textTheme.bodySmall),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final day in weekDays)
                          FilterChip(
                            label: Text(day),
                            selected: _days.contains(day),
                            onSelected: (on) => setState(() => on ? _days.add(day) : _days.remove(day)),
                          ),
                      ],
                    ),
                  ),
                  AdminTextField(
                    controller: _message,
                    label: 'Message (facultatif)',
                    maxLines: 3,
                    maxLength: 600,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(_saving ? 'Ajout…' : 'Ajouter à la boîte'),
            ),
          ),
        ],
      ),
    );
  }
}
