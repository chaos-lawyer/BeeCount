import 'package:flutter/material.dart';

class BeeTagData {
  const BeeTagData(this.id, this.label, this.color);
  final String id, label;
  final Color color;
}

enum BeeTransactionKind { expense, income, transfer }

/// Available to both themed app screens and off-screen widget rendering.
Color beeFinancialInk({required bool red, required bool dark}) => red
    ? (dark ? const Color(0xffff9993) : const Color(0xffb03e3e))
    : (dark ? const Color(0xff77d5be) : const Color(0xff087361));

Color beeReceiptInk(bool dark) =>
    dark ? const Color(0xffd6bdff) : const Color(0xff6443a0);

Color beeAdvanceInk(bool dark) =>
    dark ? const Color(0xff91caff) : const Color(0xff205da1);

/// Shared semantic palette. Reversing the user's color convention changes the
/// mapping without changing signs, amounts or transaction kinds.
Color beeTransactionColor(BuildContext context, BeeTransactionKind kind,
    {bool incomeIsRed = true}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final android = Theme.of(context).platform == TargetPlatform.android;
  final mapped = incomeIsRed
      ? kind
      : switch (kind) {
          BeeTransactionKind.expense => BeeTransactionKind.income,
          BeeTransactionKind.income => BeeTransactionKind.expense,
          BeeTransactionKind.transfer => BeeTransactionKind.transfer,
        };
  return switch (mapped) {
    BeeTransactionKind.expense when android =>
      beeFinancialInk(red: false, dark: dark),
    BeeTransactionKind.income when android =>
      beeFinancialInk(red: true, dark: dark),
    BeeTransactionKind.expense =>
      dark ? const Color(0xff79c8ad) : const Color(0xff25856d),
    BeeTransactionKind.income =>
      dark ? const Color(0xffe49a8d) : const Color(0xffbd5d50),
    BeeTransactionKind.transfer =>
      Theme.of(context).colorScheme.onSurfaceVariant,
  };
}

/// Mirrors the existing transaction row: full date overrides the time switch;
/// a time-only row suppresses exact midnight, but keeps non-zero seconds.
String? formatBeeTransactionTimestamp(DateTime? value,
    {bool showTime = false, bool showFullDate = false}) {
  if (value == null) return null;
  String pad(int n) => n.toString().padLeft(2, '0');
  if (showFullDate) {
    return '${value.year}-${pad(value.month)}-${pad(value.day)} ${pad(value.hour)}:${pad(value.minute)}';
  }
  if (!showTime ||
      (value.hour == 0 && value.minute == 0 && value.second == 0)) {
    return null;
  }
  return '${pad(value.hour)}:${pad(value.minute)}:${pad(value.second)}';
}
