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
    final distances = ref.watch(swipeDistancesProvider).valueOrNull;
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

    BeeTransactionSwipeAction? preview(TransactionGesture gesture) {
      final choice = action(gesture);
      if (choice == TransactionGestureAction.none) return null;
      return (
        icon: choice.icon,
        label: choice.label(l),
        destructive: choice == TransactionGestureAction.delete,
        onPressed: () async => demonstrate(gesture),
      );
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
      const SizedBox(height: 12),
      if (distances != null) _DistanceControls(saved: distances),
      BeeTransactionRow(
        key: const ValueKey('journal-gesture-sample'),
        shortSwipeDistance: distances?.horizontal?.short,
        longSwipeDistance: distances?.horizontal?.long,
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

class _DistanceControls extends ConsumerStatefulWidget {
  const _DistanceControls({required this.saved});
  final SwipeDistances saved;

  @override
  ConsumerState<_DistanceControls> createState() => _DistanceControlsState();
}

class _DistanceControlsState extends ConsumerState<_DistanceControls> {
  SwipeDistances? _draft;

  Future<void> _save(SwipeDistances value) async {
    setState(() => _draft = value);
    try {
      await ref.read(swipeDistancesProvider.notifier).save(value);
    } catch (_) {
      if (mounted) {
        showBeeToast(context, AppLocalizations.of(context).commonError,
            tone: BeeTone.error);
      }
    } finally {
      // A later drag can start before the previous save completes.
      if (mounted && identical(_draft, value)) setState(() => _draft = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final values = _draft ?? widget.saved;
    return LayoutBuilder(builder: (context, constraints) {
      // The sample directly below uses the same width. Leave automatic
      // distances adaptive until the user adjusts a horizontal slider.
      final adaptive =
          BeeTransactionRow.defaultSwipeDistances(constraints.maxWidth);
      double tick(double value) => (value / 4).round() * 4.0;
      final short = values.horizontal?.short ?? tick(adaptive.short);
      final long = values.horizontal?.long ??
          tick(adaptive.long)
              .clamp(SwipeDistances.minLong, SwipeDistances.maxLong);
      SwipeDistances horizontal(double short, double long) => SwipeDistances(
          horizontal: (short: short, long: long), vertical: values.vertical);

      Widget slider(String id, String label, double value, double min,
          double max, SwipeDistances Function(double) update) {
        final automatic = id != 'vertical' && values.horizontal == null;
        String format(double v) => '${v.round()} dp';
        return MergeSemantics(
          key: ValueKey('swipe-distance-$id'),
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: Text(label,
                      style: Theme.of(context).textTheme.bodyMedium)),
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: Text('${automatic ? "≈ " : ""}${format(value)}',
                    style: Theme.of(context).textTheme.labelLarge),
              ),
            ]),
            Slider(
              value: value,
              min: min,
              max: max,
              divisions: ((max - min) / 4).round(),
              semanticFormatterCallback: format,
              onChanged: (v) => setState(() => _draft = update(tick(v))),
              onChangeEnd: (v) => _save(update(tick(v))),
            ),
          ]),
        );
      }

      return Column(children: [
        Row(children: [
          Expanded(
              child: Text(l.swipeDistancesTitle,
                  style: Theme.of(context).textTheme.titleSmall)),
          TextButton(
            onPressed:
                values.automatic ? null : () => _save(const SwipeDistances()),
            child: Text(l.swipeDistancesReset),
          ),
        ]),
        slider(
            'short',
            l.swipeDistanceShort,
            short,
            SwipeDistances.minShort,
            (long - SwipeDistances.gap)
                .clamp(SwipeDistances.minShort, SwipeDistances.maxShort),
            (v) => horizontal(v, long)),
        slider(
            'long',
            l.swipeDistanceLong,
            long,
            (short + SwipeDistances.gap)
                .clamp(SwipeDistances.minLong, SwipeDistances.maxLong),
            SwipeDistances.maxLong,
            (v) => horizontal(short, v)),
        slider(
            'vertical',
            l.swipeDistanceVertical,
            values.vertical,
            SwipeDistances.minVertical,
            SwipeDistances.maxVertical,
            (v) => SwipeDistances(horizontal: values.horizontal, vertical: v)),
      ]);
    });
  }
}
