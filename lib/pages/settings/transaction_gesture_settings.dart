import 'package:beecount_ui/beecount_ui.dart';
import 'package:beecount_business_ui/beecount_business_ui.dart';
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

    final compact = ref.watch(compactJournalProvider);
    final legacy = Directionality.of(context) == TextDirection.ltr
        ? TransactionGesture.swipeLeft
        : TransactionGesture.swipeRight;
    TransactionGestureAction action(TransactionGesture gesture) {
      final configured = preferences.valueOrNull?[gesture] ??
          TransactionGestureAction.pageDefault;
      if (configured != TransactionGestureAction.pageDefault) return configured;
      if (gesture == TransactionGesture.tap) {
        return TransactionGestureAction.edit;
      }
      return gesture == legacy
          ? TransactionGestureAction.delete
          : TransactionGestureAction.none;
    }

    void demonstrate(TransactionGesture gesture) {
      showBeeToast(context, '${labels[gesture]} · ${action(gesture).label(l)}');
    }

    BeeTransactionSwipeAction preview(TransactionGesture gesture) => (
          icon: action(gesture).icon,
          label: action(gesture).label(l),
          destructive: action(gesture) == TransactionGestureAction.delete,
          onPressed: () async => demonstrate(gesture),
        );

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
      const SizedBox(height: 12),
      BeeTransactionRow(
        key: const ValueKey('journal-gesture-sample'),
        compact: compact.valueOrNull ?? false,
        amount: '−12.00',
        title: l.gestureTry,
        subtitle: l.gestureSample,
        icon: const Icon(Icons.receipt_long_outlined),
        onCategoryTap: null,
        onTap: () => demonstrate(TransactionGesture.tap),
        shortSwipeLeft: preview(TransactionGesture.shortSwipeLeft),
        swipeLeft: preview(TransactionGesture.swipeLeft),
        shortSwipeRight: preview(TransactionGesture.shortSwipeRight),
        swipeRight: preview(TransactionGesture.swipeRight),
      ),
      SwitchListTile.adaptive(
        title: Text(l.journalCompactList),
        value: compact.valueOrNull ?? false,
        onChanged: !compact.hasValue
            ? null
            : (value) async {
                try {
                  await ref
                      .read(compactJournalProvider.notifier)
                      .updateDensity(value);
                } catch (_) {
                  if (context.mounted) {
                    showBeeToast(context, l.commonError, tone: BeeTone.error);
                  }
                }
              },
      ),
    ]);
  }
}
