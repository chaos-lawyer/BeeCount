import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../services/automation/page_rule_ledger.dart';
import '../utils/credit_card_statement.dart';
import 'db.dart';

/// A local statement overlay. The card is shared across personal ledgers,
/// never across users, currencies, statement dates or attribution rules.
class CreditStatementStore {
  CreditStatementStore._(this._prefs, this._owner);

  final SharedPreferences _prefs;
  final String _owner;
  static const maxMinor = 9007199254740991;

  static Future<CreditStatementStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    String owner = '';
    try {
      // Read only the cached session. Missing identity must not fall back
      // to a different user's local settings or hide the derived statement.
      owner = await PageRuleLedger.currentOwner();
    } catch (_) {}
    return CreditStatementStore._(prefs, owner);
  }

  String _key(Account card, DateTime date, CreditBillingDayRule rule) {
    final id = card.syncId?.trim();
    final identity = id != null && id.isNotEmpty
        ? 'sync-${Uri.encodeComponent(id)}'
        : 'local-${card.id}-${card.createdAt?.millisecondsSinceEpoch}';
    return 'cc_statement_v1/$_owner/$identity/${card.currency}/'
        '${date.toIso8601String().split("T").first}/${rule.storageValue}';
  }

  CreditStatementAdjustment read(
      Account card, DateTime date, CreditBillingDayRule rule) {
    if (_owner.isEmpty) return noStatementAdjustment;
    final raw = _prefs.get(_key(card, date, rule));
    if (raw is! String) return noStatementAdjustment;
    try {
      final value = jsonDecode(raw);
      if (value
          case {
            'amount_minor': final int? amount,
            'confirmed_paid': final bool paid
          }) {
        if (amount == null || amount >= 0 && amount <= maxMinor) {
          return (amountMinor: amount, confirmedPaid: paid);
        }
      }
    } on FormatException {
      // Invalid local data must not suppress payment reminders.
    }
    return noStatementAdjustment;
  }

  Future<bool> save(Account card, DateTime date, CreditBillingDayRule rule,
      {required CreditStatementAdjustment expected,
      required CreditStatementAdjustment next}) async {
    final amount = next.amountMinor;
    if (amount != null && (amount < 0 || amount > maxMinor)) return false;
    if (_owner.isEmpty ||
        _owner != await PageRuleLedger.currentOwner() ||
        read(card, date, rule) != expected) {
      return false;
    }
    final key = _key(card, date, rule);
    if (next == noStatementAdjustment) return _prefs.remove(key);
    return _prefs.setString(
        key,
        jsonEncode({
          'amount_minor': amount,
          'confirmed_paid': next.confirmedPaid,
        }));
  }

  /// Convert digits directly, without rounding through a floating point value.
  static int? parseMinor(String? text) {
    final value = (text ?? '').trim().replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) return null;
    final parts = value.split('.');
    final cents = parts.length == 2 ? parts.last.padRight(2, '0') : '00';
    final minor = int.tryParse('${parts.first}$cents');
    return minor == null || minor > maxMinor ? null : minor;
  }
}
