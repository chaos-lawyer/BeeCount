import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/db.dart' show Category;
import '../../../../l10n/app_localizations.dart';
import '../../../../models/financial_amounts.dart';
import '../../../../utils/category_utils.dart';

class _Line {
  String name;
  String amount;
  _Line([this.name = '', this.amount = '']);
  int get cents {
    final s = amount.trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) return 0;
    return ((double.tryParse(s) ?? 0) * 100).round();
  }
}

/// Edit both independent breakdowns as a draft. Cancelling never mutates the bill.
class ExpenseAllocationDialog extends StatefulWidget {
  final int paid;
  final String currency;
  final List<Category> categories;
  final FinancialDetails original;
  const ExpenseAllocationDialog({
    super.key,
    required this.paid,
    required this.currency,
    required this.categories,
    required this.original,
  });
  @override
  State<ExpenseAllocationDialog> createState() => _AllocationState();
}

class _AllocationState extends State<ExpenseAllocationDialog> {
  String money(int value) => (value / 100).toStringAsFixed(2);
  late final parts = [
    for (final part in widget.original.splits)
      _Line(part.categoryId, money(part.amountMinor))
  ];
  late final shares = [
    for (final part in widget.original.shares)
      _Line(part.name, money(part.amountMinor))
  ];
  late String payer = widget.original.payer ?? '';
  late String priority = widget.original.refundCategoryId ?? '';
  bool invalid = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final names = {
      for (final p in widget.original.splits) p.categoryId: p.categoryName,
      for (final c in widget.categories)
        if (c.kind == 'expense' && (c.syncId?.isNotEmpty ?? false))
          c.syncId!: c.name,
    };
    final chosen = parts.map((p) => p.name).where(names.containsKey).toSet();
    Widget section(List<_Line> rows, bool categories) {
      final remaining = widget.paid - rows.fold<int>(0, (a, b) => a + b.cents);
      return Column(children: [
        Row(children: [
          Expanded(
              child: Text(categories ? l.allocationSplit : l.allocationShare,
                  style: Theme.of(context).textTheme.titleSmall)),
          if (rows.isNotEmpty)
            Text(money(remaining),
                style: TextStyle(
                    color: remaining == 0
                        ? null
                        : Theme.of(context).colorScheme.error)),
          IconButton(
              tooltip: l.commonAdd,
              icon: const Icon(Icons.add),
              onPressed: rows.length >= 50
                  ? null
                  : () => setState(() {
                        if (categories && rows.isEmpty) rows.add(_Line());
                        rows.add(_Line(
                            '',
                            rows.isNotEmpty &&
                                    remaining > 0 &&
                                    remaining != widget.paid
                                ? money(remaining)
                                : ''));
                      })),
        ]),
        for (final row in rows)
          Row(key: ObjectKey(row), children: [
            Expanded(
                flex: 3,
                child: categories
                    ? DropdownButton<String>(
                        value: names.containsKey(row.name) ? row.name : null,
                        isExpanded: true,
                        hint: Text(l.allocationSplit,
                            overflow: TextOverflow.ellipsis),
                        items: [
                          for (final pair in names.entries)
                            DropdownMenuItem(
                                value: pair.key,
                                child: Text(
                                    CategoryUtils.getDisplayName(
                                        pair.value, context),
                                    overflow: TextOverflow.ellipsis))
                        ],
                        onChanged: (value) =>
                            setState(() => row.name = value ?? ''),
                      )
                    : TextFormField(
                        initialValue: row.name,
                        maxLength: 80,
                        decoration: InputDecoration(
                            hintText: l.allocationShare, counterText: ''),
                        onChanged: (v) => row.name = v.trim())),
            const SizedBox(width: 8),
            Expanded(
                flex: 2,
                child: TextFormField(
                    initialValue: row.amount,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [LengthLimitingTextInputFormatter(16)],
                    decoration: const InputDecoration(hintText: '0.00'),
                    onChanged: (v) => setState(() => row.amount = v))),
            IconButton(
                tooltip: l.commonDelete,
                icon: const Icon(Icons.remove_circle_outline, size: 19),
                onPressed: () => setState(() {
                      rows.remove(row);
                      if (categories && rows.length == 1) rows.clear();
                    })),
          ]),
      ]);
    }

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      title: Text(l.allocationTitle),
      content: SizedBox(
          width: 430,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                    '${l.allocationActual} · ${widget.currency} ${money(widget.paid)}'),
                Text(l.allocationRule,
                    style: Theme.of(context).textTheme.bodySmall),
                section(parts, true),
                if (parts.isNotEmpty)
                  DropdownButton<String>(
                      isExpanded: true,
                      value: chosen.contains(priority) ? priority : '',
                      items: [
                        DropdownMenuItem(
                            value: '',
                            child: Text(l.allocationProportional,
                                overflow: TextOverflow.ellipsis)),
                        for (final id in chosen)
                          DropdownMenuItem(
                              value: id,
                              child: Text(
                                  '${l.allocationPriority} · ${names[id]}',
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => priority = v ?? '')),
                TextFormField(
                    initialValue: payer,
                    maxLength: 80,
                    decoration: InputDecoration(
                        labelText: l.allocationPayer,
                        hintText: l.allocationAuthor,
                        counterText: ''),
                    onChanged: (v) => payer = v.trim()),
                section(shares, false),
                if (invalid)
                  Text(l.allocationInvalid,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
              ])),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel)),
        FilledButton(
            onPressed: () {
              final details = widget.original.copyWith(
                splits: [
                  for (final p in parts)
                    ExpenseSplit(p.name, names[p.name] ?? '', p.cents)
                ],
                refundCategoryId: chosen.contains(priority) ? priority : '',
                shares: [
                  for (final p in shares) (name: p.name, amountMinor: p.cents)
                ],
                payer: payer,
              );
              try {
                details.validateAllocations('expense', widget.paid);
                Navigator.pop(context, details);
              } on ArgumentError {
                setState(() => invalid = true);
              }
            },
            child: Text(l.commonSave)),
      ],
    );
  }
}
