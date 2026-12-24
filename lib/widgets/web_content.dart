import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

const _contentWidth = 760.0;

double _margin(BuildContext context, double maxWidth) {
  final width = MediaQuery.sizeOf(context).width;
  return width >= 1024 && width > maxWidth ? (width - maxWidth) / 2 : 0;
}

extension WebContent on Widget {
  Widget centerOnWideWeb(BuildContext context, {double maxWidth = _contentWidth}) {
    if (!kIsWeb) return this;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _margin(context, maxWidth)),
      child: this,
    );
  }

  Widget alignWithWebContent(BuildContext context) {
    if (!kIsWeb) return this;
    return Padding(
      padding: EdgeInsets.only(right: _margin(context, _contentWidth)),
      child: this,
    );
  }
}
