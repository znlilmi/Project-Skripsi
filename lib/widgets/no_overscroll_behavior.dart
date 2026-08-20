import 'package:flutter/material.dart';

/// ScrollBehavior kustom untuk menonaktifkan efek glow/overscroll berlebih
class NoOverscrollBehavior extends ScrollBehavior {
  const NoOverscrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
