import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../application/patient_import.dart';
import '../data/patient_repository.dart';
import '../domain/patient.dart';

class PatientImportDialog extends StatefulWidget {
  final PatientRepository repository;
  final int? Function() activeLimit;

  const PatientImportDialog({super.key, required this.repository, required this.activeLimit});

  @override
  State<PatientImportDialog> createState() => _PatientImportDialogState();
}

class _PatientImportDialogState extends State<PatientImportDialog> {
  bool busy = false;
  PatientPreview? preview;
  List<Patient> snapshot = [];
  String? error;
  final selected = <int>{};

  Future<void> pick() async {
    setState(() {busy = true; error = null;});
    try {
      final file = await openFile(acceptedTypeGroups: const [
        XTypeGroup(label: 'Excel o CSV', extensions: ['xlsx', 'csv'],
          uniformTypeIdentifiers: ['org.openxmlformats.spreadsheetml.sheet','public.comma-separated-values-text']),
      ]);
      if (file == null || !mounted) return;
      preview = null;
      selected.clear();
      if (await file.length() > PatientImport.maxBytes) {
        throw const ImportProblem('El archivo supera los 2 MB.');
      }
      snapshot = await widget.repository.importSnapshot();
      preview = PatientImport.preview(file.name, await file.readAsBytes(), snapshot);
      selected.addAll(preview!.ready.keys);
    } on ImportProblem catch (e) {
      error = e.message;
    } catch (_) {
      error = 'No se pudo abrir el archivo. Probá de nuevo.';
    } finally {
      if (mounted) setState(() {busy = false;});
    }
  }

  Future<void> save() async {
    if (busy || selected.isEmpty) return;
    setState(() {busy = true; error = null;});
    try {
      await widget.repository.importPatients(snapshot,
        selected.map((i) => preview!.ready[i]!).toList(), activeLimit: widget.activeLimit());
      if (mounted) Navigator.pop(context, selected.length);
    } catch (_) {
      if (mounted) setState(() {
        busy = false;
        error = 'No se guardó el lote. Volvé a elegir el archivo para actualizar la vista previa.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final limit = widget.activeLimit();
    final available = limit == null ? null :
        (limit - snapshot.where((v) => v.isActive).length).clamp(0,limit);
    final over = available != null && selected.length > available;
    final keys = p == null ? <int>[] : ([...p.skipped.keys,...p.ready.keys]..sort());
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: const Text('Importar pacientes'),
        content: SizedBox(width: 510, height: 420, child: ListView.builder(
          itemCount: keys.length + 1,
          itemBuilder: (_, index) {
            if (index == 0) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (p == null) ...[
                  const Text('Elegí un Excel (.xlsx, primera hoja) o CSV UTF-8. Hasta 500 pacientes y 2 MB. El archivo se procesa en este equipo.'),
                  const SizedBox(height: 12),
                  const Text('En la primera fila escribí Nombre. También podés incluir Apellido, Teléfono, Correo y Fecha de nacimiento (día/mes/año).'),
                  const SizedBox(height: 12),
                  const Text('Ejemplo\nNombre,Apellido,Teléfono\nAna,Pérez,0981000000\n\nUsá formato texto para conservar el cero del teléfono.'),
                ],
                OutlinedButton.icon(onPressed: busy ? null : pick, icon: const Icon(Icons.upload_file),
                    label: Text(p == null ? 'Elegir archivo' : 'Cambiar archivo')),
                if (busy) const LinearProgressIndicator(),
                if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                if (p != null) ...[
                  Text('${p.ready.length} disponibles · ${p.skipped.length} omitidos'),
                  const Text('Solo se agregarán las fichas seleccionadas. No se modifican las existentes.'),
                  if (p.ignored.isNotEmpty) Text('Columnas que se omiten: ${p.ignored.join(", ")}'),
                  if (available != null) Text('Gratis admite 3 pacientes activos. Podés agregar hasta $available.'),
                  if (p.ready.isNotEmpty) TextButton(onPressed: busy ? null : () => setState(() {
                    if (selected.isEmpty) {selected.addAll(p.ready.keys);} else {selected.clear();}
                  }), child: Text(selected.isEmpty ? 'Seleccionar todos' : 'Desmarcar todos')),
                ],
              ]);
            }
            final i = keys[index-1];
            final patient = p!.ready[i];
            if (patient == null) return ListTile(title: Text('Fila $i · ${p.skipped[i]}'));
            return CheckboxListTile(contentPadding: EdgeInsets.zero,
              title: Text('$i · ${patient.displayName}'),
              subtitle: Text([if (patient.dateOfBirth != null) patient.dateOfBirth!.toIso8601String().split('T').first,
                patient.phone,patient.email].whereType<String>().join(' · ')),
              value: selected.contains(i), onChanged: busy ? null : (v) => setState(() {
                if (v == true) {selected.add(i);} else {selected.remove(i);}
              }));
          })),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
          if (p != null) FilledButton(onPressed: busy || over || selected.isEmpty ? null : save,
              child: Text(over ? 'Elegí hasta $available' : 'Importar (${selected.length})')),
        ],
      ),
    );
  }
}
