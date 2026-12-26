import 'package:flutter/material.dart';

import '../localization/nutri_i18n.dart';

DateTime weekMonday(DateTime date) =>
    DateTime(date.year, date.month, date.day - date.weekday + 1);

DateTime weekOffset(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

class PlannerWeekPicker extends StatefulWidget {
  const PlannerWeekPicker({
    super.key,
    required this.initialDate,
    required this.existing,
  });

  final DateTime initialDate;
  final Set<DateTime> existing;

  @override
  State<PlannerWeekPicker> createState() => _PlannerWeekPickerState();
}

class _PlannerWeekPickerState extends State<PlannerWeekPicker> {
  late DateTime selected = weekMonday(widget.initialDate);
  late DateTime month = DateTime(widget.initialDate.year, widget.initialDate.month);
  final today = DateUtils.dateOnly(DateTime.now());

  void shift(int delta) {
    setState(() {
      month = DateTime(month.year, month.month + delta);
      selected = weekMonday(month);
      if (selected.month != month.month) selected = weekOffset(selected, 7);
    });
  }

  String date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  String range(DateTime monday) =>
      '${date(monday)} – ${date(weekOffset(monday, 6))}';

  @override
  Widget build(BuildContext context) {
    final tr = NutriI18n.t;
    final scheme = Theme.of(context).colorScheme;
    final first = weekMonday(month);
    final next = DateTime(month.year, month.month + 1);
    final lang = NutriI18n.languageCode;
    final months = switch (lang) {
      'en' => 'January February March April May June July August September October November December',
      'pt' => 'Janeiro Fevereiro Março Abril Maio Junho Julho Agosto Setembro Outubro Novembro Dezembro',
      _ => 'Enero Febrero Marzo Abril Mayo Junio Julio Agosto Septiembre Octubre Noviembre Diciembre',
    };
    final days = switch (lang) {
      'en' => 'M T W T F S S',
      'pt' => 'S T Q Q S S D',
      _ => 'L M X J V S D',
    };
    final exists = widget.existing.contains(selected);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      scrollable: true,
      title: Text(tr('Elegir semana')),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconButton(
              tooltip: tr('Mes anterior'),
              onPressed: () => shift(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(child: Text('${months.split(' ')[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium)),
            IconButton(
              tooltip: tr('Mes siguiente'),
              onPressed: () => shift(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
          Row(children: [
            for (final label in days.split(' '))
              Expanded(child: Center(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)))),
          ]),
          for (int i = 0; weekOffset(first, i * 7).isBefore(next); i++)
            weekRow(weekOffset(first, i * 7), scheme),
          TextButton(
            onPressed: () => setState(() {
              month = DateTime(today.year, today.month);
              selected = weekMonday(today);
            }),
            child: Text(tr('Semana actual')),
          ),
          Text(range(selected), style: Theme.of(context).textTheme.titleMedium),
          if (exists) Text(tr('Ya hay un plan para esta semana.'), textAlign: TextAlign.center),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: () => Navigator.pop(context, selected),
          child: Text(tr(exists ? 'Abrir semana' : 'Crear semana')),
        ),
      ],
    );
  }

  Widget weekRow(DateTime monday, ColorScheme colors) {
    final active = monday == selected;
    final dates = List.generate(7, (i) => weekOffset(monday, i));
    return Semantics(
      button: true,
      selected: active,
      label: range(monday),
      onTap: () => setState(() => selected = monday),
      excludeSemantics: true,
      child: Material(
        borderRadius: BorderRadius.circular(10),
        color: active ? colors.primary : Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => selected = monday),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(children: [
              for (final d in dates)
                Expanded(child: Center(child: Text('${d.day}', style: TextStyle(
                  color: active ? colors.onPrimary : d.month == month.month ? colors.onSurface : colors.outline,
                  fontWeight: d == today || active ? FontWeight.bold : FontWeight.normal,
                  decoration: d == today ? TextDecoration.underline : null,
                )))),
            ]),
          ),
        ),
      ),
    );
  }
}
