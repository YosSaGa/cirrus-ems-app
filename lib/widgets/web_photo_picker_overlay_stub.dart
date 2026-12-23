import 'package:flutter/widgets.dart';

import '../models/captured_photo.dart';

/// Native/test stub: renders [child] directly without any DOM overlay.
class WebPhotoPickerOverlay extends StatelessWidget {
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
  Widget build(BuildContext context) => child;
}
