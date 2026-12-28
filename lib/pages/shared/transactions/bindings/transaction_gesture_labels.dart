import '../../../../l10n/app_localizations.dart';
import '../../../../providers/transaction_gesture_preferences.dart';

extension TransactionGesturePresentation on TransactionGestureAction {
  String label(AppLocalizations l) => switch (this) {
        TransactionGestureAction.pageDefault => l.transactionGestureDefault,
        TransactionGestureAction.none => l.transactionGestureNone,
        TransactionGestureAction.details => l.v4TransactionDetailTitle,
        TransactionGestureAction.edit => l.commonEdit,
        TransactionGestureAction.copy => l.transactionCopyAction,
        TransactionGestureAction.refund => l.recordingRefund,
        TransactionGestureAction.delete => l.commonDelete,
      };

  String get icon => switch (this) {
        TransactionGestureAction.pageDefault => 'RotateCcw',
        TransactionGestureAction.none => 'Minus',
        TransactionGestureAction.details => 'FileText',
        TransactionGestureAction.edit => 'PencilLine',
        TransactionGestureAction.copy => 'Copy',
        TransactionGestureAction.refund => 'Undo2',
        TransactionGestureAction.delete => 'Trash2',
      };
}
