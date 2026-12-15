import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../helpers/network_traffic_helper.dart';
import '../../network/network_debug_bus.dart';
import '../../style/inspector_colors.dart';
import '../../style/inspector_text_styles.dart';

/// Copies [request] to the clipboard as a cURL command.
class CurlButton extends StatelessWidget {
  final NetworkRequest request;

  const CurlButton({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: InspectorColors.cardColor,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: InspectorColors.border),
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Clipboard.setData(
          ClipboardData(text: NetworkTrafficHelper.toCurl(request)),
        ),
        child: const Padding(
          padding: EdgeInsets.fromLTRB(9, 5, 11, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(Icons.code, size: 14, color: InspectorColors.iconColor),
              Text('cURL', style: InspectorTextStyles.body2),
            ],
          ),
        ),
      ),
    );
  }
}
