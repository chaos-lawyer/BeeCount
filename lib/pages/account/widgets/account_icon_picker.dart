import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../l10n/app_localizations.dart';
import '../../../utils/account_brands.dart';
import '../../../utils/account_icon_value.dart';
import '../../../utils/account_type_utils.dart';

/// Null cancels. An empty value explicitly restores the automatic icon.
Future<String?> showAccountIconPicker(
  BuildContext context, {
  String? selected,
  String? title,
  String? resetLabel,
  Widget? automaticIcon,
}) =>
    showBeeSheet<String>(
      context,
      title: title ?? AppLocalizations.of(context).iconPickerTitle,
      child: _AccountIconPicker(
          selected: selected,
          resetLabel: resetLabel,
          automaticIcon: automaticIcon),
    );

class _AccountIconPicker extends StatefulWidget {
  const _AccountIconPicker(
      {this.selected, this.resetLabel, this.automaticIcon});
  final String? resetLabel;
  final String? selected;
  final Widget? automaticIcon;

  @override
  State<_AccountIconPicker> createState() => _AccountIconPickerState();
}

class _AccountIconPickerState extends State<_AccountIconPicker> {
  late final _emoji =
      TextEditingController(text: AccountIconValue.emoji(widget.selected));
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emoji.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final l = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ImagePicker()
          .pickImage(source: ImageSource.gallery, requestFullMetadata: false);
      if (file == null || !mounted) return;
      if (await file.length() > AccountIconValue.maxFileSize) {
        _error = l.customIconFileTooLarge;
        return;
      }
      final bytes = await file.readAsBytes();
      if (!AccountIconValue.isSupportedImage(bytes)) {
        _error = l.customIconUnsupportedFormat;
        return;
      }
      final value = await AccountIconValue.fromImage(bytes);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, value);
      }
    } catch (_) {
      _error = l.categoryCustomIconError;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final selected = widget.selected;
    final hasImage = AccountIconValue.imageBytes(selected) != null;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .64,
      child: AbsorbPointer(
        absorbing: _busy,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                BeeMenuRow(
                  key: const ValueKey('account-icon-auto'),
                  title: widget.resetLabel ?? l.importAutoDetect,
                  leading: widget.automaticIcon ??
                      const Icon(Icons.auto_awesome_outlined),
                  selected: selected == null || selected.isEmpty,
                  onTap: () => Navigator.pop(context, ''),
                ),
                BeeMenuRow(
                  key: const ValueKey('account-icon-gallery'),
                  title: hasImage
                      ? l.categoryCustomIconTapToChange
                      : l.mineAvatarFromGallery,
                  subtitle: 'PNG / JPEG / WebP · ≤ 5 MB',
                  leading: hasImage
                      ? AccountTypeIcon(
                          type: 'other', brandIcon: selected, size: 28)
                      : const Icon(Icons.photo_outlined),
                  trailing: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : null,
                  onTap: _pickImage,
                ),
                if (_error != null)
                  Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: ValueListenableBuilder(
                    valueListenable: _emoji,
                    builder: (context, value, _) {
                      final valid = AccountIconValue.isEmoji(value.text);
                      void submit() {
                        if (valid) {
                          Navigator.pop(context,
                              AccountIconValue.emojiPrefix + value.text);
                        }
                      }

                      return TextField(
                          key: const ValueKey('account-icon-emoji'),
                          controller: _emoji,
                          maxLength: 1,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => submit(),
                          onTap: () => _emoji.selection = TextSelection(
                              baseOffset: 0, extentOffset: _emoji.text.length),
                          decoration: InputDecoration(
                            labelText: 'Emoji',
                            hintText: '🍜',
                            counterText: '',
                            icon: const Icon(Icons.emoji_emotions_outlined),
                            suffixIcon: IconButton(
                              key: const ValueKey('account-icon-emoji-confirm'),
                              tooltip: l.commonConfirm,
                              onPressed: valid ? submit : null,
                              icon: const Icon(Icons.check),
                            ),
                          ));
                    },
                  ),
                ),
                Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                    child: Text(l.v4CategoryPresetIcons,
                        style: Theme.of(context).textTheme.titleSmall)),
              ])),
          SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 110, mainAxisExtent: 80),
            itemCount: accountBrands.length,
            itemBuilder: (context, index) {
              final brand = accountBrands[index];
              final active = brand.key == selected;
              final label = brand.label(locale);
              return Semantics(
                  button: true,
                  selected: active,
                  child: InkWell(
                    key: ValueKey('account-icon-${brand.key}'),
                    onTap: () => Navigator.pop(context, brand.key),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(clipBehavior: Clip.none, children: [
                            AccountTypeIcon(
                                type: 'other', brandIcon: brand.key, size: 32),
                            if (active)
                              const Positioned(
                                  right: -17,
                                  top: -4,
                                  child: Icon(Icons.check, size: 16)),
                          ]),
                          const SizedBox(height: 6),
                          Flexible(
                              child: Text(label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                          fontWeight: active
                                              ? FontWeight.bold
                                              : null))),
                        ]),
                  ));
            },
          ),
        ]),
      ),
    );
  }
}
