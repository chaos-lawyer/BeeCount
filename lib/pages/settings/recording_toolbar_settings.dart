import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/recording_toolbar.dart';

Future<void> showRecordingToolbarSettings(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final l = AppLocalizations.of(context);
  try {
    final current = await container.read(recordingToolbarProvider.future);
    if (!context.mounted) return;
    final draft = await showBeeSheet<RecordingToolbar>(
      context,
      title: l.recordingToolbarTitle,
      child: _ToolbarEditor(current),
    );
    if (draft == null || !context.mounted) return;
    await container.read(recordingToolbarProvider.notifier).save(draft);
  } catch (_) {
    if (context.mounted) {
      showBeeToast(context, l.v4RecordingSaveFailed, tone: BeeTone.error);
    }
  }
}

class _ToolbarEditor extends StatefulWidget {
  const _ToolbarEditor(this.initial);
  final RecordingToolbar initial;

  @override
  State<_ToolbarEditor> createState() => _ToolbarEditorState();
}

class _ToolbarEditorState extends State<_ToolbarEditor> {
  late final _order = widget.initial.order.toList();
  late final _visible = widget.initial.visible.toSet();

  void _reorder(int from, int to) {
    if (to > from) to--;
    if (from == to) return;
    setState(() => _order.insert(to, _order.removeAt(from)));
  }

  void _restoreDefaults() {
    const defaults = RecordingToolbar();
    setState(() {
      _order
        ..clear()
        ..addAll(defaults.order);
      _visible
        ..clear()
        ..addAll(defaults.visible);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final scaler = MediaQuery.textScalerOf(context);
    final compact = width <= 360 || scaler.scale(14) > 16;
    // Leave room for the longest translated action, including button padding.
    int buttonFlex(String label) =>
        32 +
        TextPainter.computeWidth(
                text: TextSpan(
                    text: label,
                    style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: compact ? 12 : 14,
                        fontWeight: FontWeight.w500)),
                textScaler: scaler,
                textDirection: Directionality.of(context))
            .ceil();
    final showIcons = width >= 200 + scaler.scale(14) * 8;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: ReorderableListView.builder(
          key: const ValueKey('recording-toolbar-list'),
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          buildDefaultDragHandles: false,
          itemCount: _order.length,
          onReorder: _reorder,
          header: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Text(l.recordingToolbarHint,
                style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant, height: 1.5)),
          ),
          proxyDecorator: (child, index, animation) => Material(
            color: BeeCardTheme.of(context).overlay,
            borderRadius: BorderRadius.circular(12),
            elevation: 3,
            child: child,
          ),
          itemBuilder: (context, index) {
            final tool = _order[index];
            return Row(
              key: ValueKey('recording-toolbar-item-${tool.name}'),
              children: [
                ReorderableDragStartListener(
                  key: ValueKey('recording-toolbar-drag-${tool.name}'),
                  index: index,
                  child: Container(
                    alignment: Alignment.center,
                    color: Colors.transparent,
                    width: 44,
                    height: 48,
                    child: BeeLineIcon('GripVertical',
                        size: 20, color: theme.hintColor),
                  ),
                ),
                Expanded(
                  child: BeeToggleRow(
                    key: ValueKey('recording-toolbar-toggle-${tool.name}'),
                    title: tool.label(l),
                    leading: showIcons ? BeeLineIcon(tool.icon) : null,
                    value: _visible.contains(tool),
                    onChanged: (show) => setState(() {
                      if (show) {
                        _visible.add(tool);
                      } else {
                        _visible.remove(tool);
                      }
                    }),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          flex: buttonFlex(l.commonCancel),
          child: BeeButton(
            key: const ValueKey('recording-toolbar-cancel'),
            kind: BeeButtonKind.quiet,
            compact: compact,
            label: l.commonCancel,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        Expanded(
          flex: buttonFlex(l.recordingKeypadHeightReset),
          child: BeeButton(
            key: const ValueKey('recording-toolbar-reset'),
            kind: BeeButtonKind.secondary,
            compact: compact,
            label: l.recordingKeypadHeightReset,
            onPressed: _restoreDefaults,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: buttonFlex(l.commonConfirm),
          child: BeeButton(
            key: const ValueKey('recording-toolbar-confirm'),
            compact: compact,
            label: l.commonConfirm,
            onPressed: () => Navigator.pop(
                context,
                RecordingToolbar(
                  order: _order,
                  visible: _visible,
                )),
          ),
        ),
      ]),
    ]);
  }
}
