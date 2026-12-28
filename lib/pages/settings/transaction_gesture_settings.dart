import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/transaction_gesture_preferences.dart';
import '../shared/transactions/bindings/transaction_gesture_labels.dart';
import 'appearance/bindings/appearance_dialogs.dart';

Future<void> showTransactionGestureSettings(BuildContext context) =>
    showBeeSheet<void>(context,
        title: AppLocalizations.of(context).transactionGesturesTitle,
        child: const _TransactionGestureSettings());

class _TransactionGestureSettings extends ConsumerWidget {
  const _TransactionGestureSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final preferences = ref.watch(transactionGesturePreferencesProvider);
    final labels = {
      TransactionGesture.tap: l.transactionGestureTap,
      TransactionGesture.shortSwipeLeft: l.transactionGestureShortSwipeLeft,
      TransactionGesture.swipeLeft: l.transactionGestureSwipeLeft,
      TransactionGesture.shortSwipeRight: l.transactionGestureShortSwipeRight,
      TransactionGesture.swipeRight: l.transactionGestureSwipeRight,
    };

    Future<void> choose(TransactionGesture gesture) async {
      final action = await showAppearanceChoice(
        context,
        title: labels[gesture]!,
        selected: preferences.valueOrNull?[gesture] ??
            TransactionGestureAction.pageDefault,
        options: [
          for (final option in TransactionGestureAction.values)
            if (gesture != TransactionGesture.tap ||
                option != TransactionGestureAction.delete)
              (
                value: option,
                title: option.label(l),
                subtitle: option == TransactionGestureAction.refund
                    ? l.transactionGestureExpenseOnly
                    : null,
                icon: option.icon
              ),
        ],
      );
      if (action == null || !context.mounted) return;
      try {
        await ref
            .read(transactionGesturePreferencesProvider.notifier)
            .setAction(gesture, action);
      } catch (_) {
        if (context.mounted) {
          showBeeToast(context, l.commonError, tone: BeeTone.error);
        }
      }
    }

    return ListView(shrinkWrap: true, children: [
      for (final gesture in TransactionGesture.values)
        BeeMenuRow(
          title: labels[gesture]!,
          subtitle: (preferences.valueOrNull?[gesture] ??
                  TransactionGestureAction.pageDefault)
              .label(l),
          onTap: preferences.hasValue ? () => choose(gesture) : null,
        ),
      const SizedBox(height: 8),
      Text(l.transactionGesturesHelp,
          style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}
