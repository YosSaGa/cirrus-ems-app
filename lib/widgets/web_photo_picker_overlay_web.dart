import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../l10n/app_strings.dart';
import '../models/captured_photo.dart';

const String _sheetElementId = 'cirrus-dom-photo-sheet';

/// On Flutter Web, tapping [child] opens a lightweight pure-DOM bottom sheet
/// mounted directly on `document.body` (outside `<flutter-view>` /
/// `<flt-glass-pane>`). The user then taps a real HTML `<label>` wrapping an
/// `<input type="file" accept="image/*">`, so iOS Safari and iOS Home-Screen
/// PWAs receive a 100% native DOM gesture with zero Flutter touch interception.
class WebPhotoPickerOverlay extends StatefulWidget {
  const WebPhotoPickerOverlay({
    super.key,
    required this.child,
    required this.enabled,
    required this.multiple,
    required this.maxCount,
    required this.onPhotosPicked,
    this.onError,
  });

  final Widget child;
  final bool enabled;
  final bool multiple;
  final int maxCount;
  final ValueChanged<List<CapturedPhoto>> onPhotosPicked;
  final ValueChanged<Object>? onError;

  @override
  State<WebPhotoPickerOverlay> createState() => _WebPhotoPickerOverlayState();
}

class _WebPhotoPickerOverlayState extends State<WebPhotoPickerOverlay> {
  web.HTMLDivElement? _backdrop;

  @override
  void dispose() {
    _closeSheet();
    super.dispose();
  }

  void _closeSheet() {
    _backdrop?.remove();
    _backdrop = null;
    web.document.getElementById(_sheetElementId)?.remove();
  }

  void _openNativeDomSheet() {
    if (!mounted || !widget.enabled || widget.maxCount <= 0) return;
    _closeSheet();

    final body = web.document.body;
    if (body == null) return;

    final backdrop = web.HTMLDivElement()..id = _sheetElementId;
    backdrop.style
      ..position = 'fixed'
      ..inset = '0'
      ..zIndex = '2147483647'
      ..background = 'rgba(6, 23, 33, 0.58)'
      ..display = 'flex'
      ..alignItems = 'flex-end'
      ..justifyContent = 'center'
      ..padding = '16px'
      ..setProperty('padding-bottom', 'max(20px, env(safe-area-inset-bottom))')
      ..boxSizing = 'border-box'
      ..setProperty('-webkit-tap-highlight-color', 'transparent');

    final card = web.HTMLDivElement();
    card.style
      ..width = '100%'
      ..maxWidth = '420px'
      ..borderRadius = '24px'
      ..padding = '20px'
      ..background = '#FAFCFC'
      ..boxShadow = '0 20px 50px rgba(0, 0, 0, 0.28)'
      ..boxSizing = 'border-box'
      ..fontFamily =
          '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif';

    card.addEventListener(
      'click',
      ((web.Event e) {
        e.stopPropagation();
      }).toJS,
    );

    final handle = web.HTMLDivElement();
    handle.style
      ..width = '38px'
      ..height = '4px'
      ..borderRadius = '999px'
      ..background = '#DFE8EC'
      ..margin = '0 auto 14px auto';

    final title = web.HTMLDivElement()
      ..textContent = AppStrings.t(
        'Choose Photo(s)',
        'เลือกรูปภาพจากเครื่อง',
        'Pilih Foto',
      );
    title.style
      ..fontSize = '18px'
      ..fontWeight = '800'
      ..color = '#102D40'
      ..textAlign = 'center'
      ..marginBottom = '6px';

    final subtitle = web.HTMLDivElement()
      ..textContent = AppStrings.t(
        'Tap below to open your photo library',
        'แตะปุ่มด้านล่างเพื่อเปิดคลังรูปภาพ',
        'Ketik di bawah untuk membuka galeri',
      );
    subtitle.style
      ..fontSize = '13.5px'
      ..color = '#536575'
      ..textAlign = 'center'
      ..marginBottom = '18px';

    final allowMultiple = widget.multiple && widget.maxCount > 1;
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/*'
      ..multiple = allowMultiple;
    input.style.display = 'none';

    final pickLabel = web.HTMLLabelElement();
    pickLabel.textContent = allowMultiple
        ? AppStrings.t(
            'Select Photo(s) from Device',
            'เลือกรูปภาพจากเครื่อง',
            'Pilih Foto dari Peranti',
          )
        : AppStrings.t(
            'Select Photo from Device',
            'เลือกรูปภาพจากเครื่อง',
            'Pilih Foto dari Peranti',
          );
    pickLabel.style
      ..display = 'flex'
      ..alignItems = 'center'
      ..justifyContent = 'center'
      ..width = '100%'
      ..height = '52px'
      ..borderRadius = '999px'
      ..background = '#32D5C0'
      ..color = '#102D40'
      ..fontSize = '15.5px'
      ..fontWeight = '800'
      ..cursor = 'pointer'
      ..userSelect = 'none'
      ..boxSizing = 'border-box'
      ..marginBottom = '10px';
    pickLabel.append(input);

    input.addEventListener(
      'change',
      ((web.Event _) {
        _handleFiles(input);
      }).toJS,
    );

    final cancelButton = web.HTMLButtonElement()
      ..type = 'button'
      ..textContent = AppStrings.t('Cancel', 'ยกเลิก', 'Batal');
    cancelButton.style
      ..display = 'block'
      ..width = '100%'
      ..height = '46px'
      ..borderRadius = '999px'
      ..background = '#F3F6F7'
      ..border = '1px solid #DFE8EC'
      ..color = '#102D40'
      ..fontSize = '14.5px'
      ..fontWeight = '700'
      ..cursor = 'pointer'
      ..boxSizing = 'border-box';

    cancelButton.addEventListener(
      'click',
      ((web.Event _) {
        _closeSheet();
      }).toJS,
    );

    backdrop.addEventListener(
      'click',
      ((web.Event _) {
        _closeSheet();
      }).toJS,
    );

    card.append(handle);
    card.append(title);
    card.append(subtitle);
    card.append(pickLabel);
    card.append(cancelButton);
    backdrop.append(card);
    body.append(backdrop);
    _backdrop = backdrop;
  }

  Future<void> _handleFiles(web.HTMLInputElement input) async {
    final fileList = input.files;
    _closeSheet();

    if (!mounted || !widget.enabled || widget.maxCount <= 0) return;
    if (fileList == null || fileList.length == 0) return;

    try {
      final limit = fileList.length < widget.maxCount
          ? fileList.length
          : widget.maxCount;
      final picked = <CapturedPhoto>[];
      for (var i = 0; i < limit; i++) {
        final file = fileList.item(i);
        if (file == null) continue;
        final jsBuffer = await file.arrayBuffer().toDart;
        final bytes = jsBuffer.toDart.asUint8List();
        if (bytes.isEmpty) continue;

        final rawMime = file.type.trim().toLowerCase();
        final lowerName = file.name.toLowerCase();
        final mimeType = rawMime.startsWith('image/')
            ? rawMime
            : lowerName.endsWith('.png')
                ? 'image/png'
                : lowerName.endsWith('.webp')
                    ? 'image/webp'
                    : 'image/jpeg';
        final fileName = file.name.trim().isNotEmpty
            ? file.name.trim()
            : 'gallery_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
        picked.add(
          CapturedPhoto(
            bytes: bytes,
            fileName: fileName,
            mimeType: mimeType,
          ),
        );
      }

      if (mounted && picked.isNotEmpty) {
        widget.onPhotosPicked(picked);
      }
    } catch (e) {
      if (mounted) {
        widget.onError?.call(e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.maxCount <= 0) {
      return widget.child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openNativeDomSheet,
      child: IgnorePointer(child: widget.child),
    );
  }
}
