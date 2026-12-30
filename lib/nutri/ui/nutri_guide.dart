import '../config/app_build_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../localization/nutri_i18n.dart';

String guideText(String es, String en, String pt) => switch (NutriI18n.languageCode) {
  'en' => en,
  'pt' => pt,
  _ => es,
};

Future<void> showNutriFeedback(BuildContext context) async {
  final tr = guideText;
  const address = 'soporte@nutrikuaa.com';
  final subject = tr('Sugerencias para Nutrikuaa Nutri', 'Nutrikuaa Nutri feedback', 'Sugestões para Nutrikuaa Nutri');
  final uri = Uri(scheme: 'mailto', path: address, query: 'subject=${Uri.encodeComponent(subject)}');
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(subject),
      content: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(tr('¿Qué querías hacer? Contanos en qué pantalla estabas y qué mejorarías.',
            'What were you trying to do? Tell us which screen you were on and what you would improve.',
            'O que você queria fazer? Conte em qual tela estava e o que melhoraria.')),
        const SizedBox(height: 12),
        Text(tr('No incluyas datos de pacientes, capturas clínicas, contraseñas ni archivos de respaldo.',
            'Do not include patient data, clinical screenshots, passwords or backups.',
            'Não inclua dados de pacientes, capturas clínicas, senhas ou backups.')),
        const SizedBox(height: 12),
        const SelectableText(address),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(tr('Cerrar', 'Close', 'Fechar'))),
        TextButton(onPressed: () async {
          try {
            await Clipboard.setData(const ClipboardData(text: address));
            if (dialog.mounted) Navigator.pop(dialog);
          } catch (_) {
            if (dialog.mounted) ScaffoldMessenger.of(dialog).showSnackBar(SnackBar(
              content: Text(tr('Seleccioná la dirección para copiarla.', 'Select the address to copy it.', 'Selecione o endereço para copiar.'))));
          }
        }, child: Text(tr('Copiar correo', 'Copy email', 'Copiar e-mail'))),
        FilledButton(onPressed: () async {
          try {
            if (await launchUrl(uri, webOnlyWindowName: '_self')) return;
          } catch (_) {
            // The address remains selectable even without a configured mail app.
          }
          if (dialog.mounted) ScaffoldMessenger.of(dialog).showSnackBar(
            const SnackBar(content: Text(address)));
        }, child: Text(tr('Abrir correo', 'Open email', 'Abrir e-mail'))),
      ],
    ),
  );
}

Future<int?> showNutriGuide(BuildContext context, int current) {
  final tr = guideText;
  final steps = [
    (1, Icons.person_outline, tr('Pacientes', 'Patients', 'Pacientes'),
      tr('Creá una ficha ficticia y guardá sus objetivos diarios.', 'Create a fictional patient and save daily goals.', 'Crie uma ficha fictícia e salve as metas diárias.')),
    (0, Icons.calendar_month_outlined, tr('Planificador', 'Planner', 'Planejador'),
      tr('Elegí el paciente y pulsá Nueva semana. Seleccioná una fila del calendario. Elegí día, comida, alimento y gramos.', 'Select a patient and choose New week. Pick a calendar row, then a day, meal, food and grams.', 'Escolha o paciente e toque em Nova semana. Selecione uma linha do calendário, dia, refeição, alimento e gramas.')),
    (2, Icons.restaurant_outlined, tr('Recetas', 'Recipes', 'Receitas'),
      tr('Agregá ingredientes y definí las porciones. Reutilizá la receta en el plan.', 'Add ingredients and servings. Reuse the recipe in the plan.', 'Adicione ingredientes e porções. Reutilize a receita no plano.')),
    (3, Icons.picture_as_pdf_outlined, tr('Documentos', 'Documents', 'Documentos'),
      tr('Revisá días, porciones y preparación antes de descargar el PDF sin cifrar.', 'Review days, portions and preparation before downloading the unencrypted PDF.', 'Revise dias, porções e preparo antes de baixar o PDF sem criptografia.')),
    (4, Icons.menu_book_outlined, tr('Biblioteca', 'Library', 'Biblioteca'),
      tr('Si falta un alimento, probá USDA completo. Verificá si el peso corresponde al alimento crudo o cocido.', 'Try the full USDA catalog for missing foods. Check whether weights are raw or cooked.', 'Use o catálogo USDA completo. Confira se o peso é do alimento cru ou cozido.')),
    (5, Icons.settings_outlined, tr('Configuración', 'Settings', 'Configurações'),
      tr('Guardá un respaldo cifrado antes de cambiar de navegador o dirección web.', 'Save an encrypted backup before switching browsers or web addresses.', 'Salve um backup criptografado antes de trocar de navegador ou endereço.')),
  ];
  return showDialog<int>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      title: Text(tr('Tu primera consulta', 'Your first consultation', 'Sua primeira consulta')),
      contentPadding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      content: SizedBox(width: 490, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(NutriBuildInfo.isProduction
            ? tr('Elegí una sección para empezar.', 'Choose a section to begin.', 'Escolha uma seção para começar.')
            : tr('Usá datos ficticios. Elegí una sección para empezar.', 'Use fictional data. Choose a section to begin.', 'Use dados fictícios. Escolha uma seção para começar.')),
        for (final step in steps)
          ListTile(
            leading: Icon(step.$2),
            selected: current == step.$1,
            title: Text(step.$3),
            subtitle: Text(step.$4),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(dialog, step.$1),
          ),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(tr('Omitir guía', 'Skip guide', 'Pular guia'))),
        FilledButton(onPressed: () => Navigator.pop(dialog, 1), child: Text(tr('Ir a pacientes', 'Go to patients', 'Ir para pacientes'))),
      ],
    ),
  );
}
