import 'package:flutter/widgets.dart';

import 'layout.dart';
import 'scope.dart';

/// Places an app-owned bar below or beside [body]. [barBuilder] receives the
/// bar's long axis.
class FoldBarLayout extends StatelessWidget {
  const FoldBarLayout({
    super.key,
    required this.body,
    required this.barBuilder,
  });

  final Widget body;
  final Widget Function(BuildContext context, Axis axis) barBuilder;

  @override
  Widget build(BuildContext context) {
    final edge = FoldLayoutScope.of(context).barEdge;
    final bottom = edge == FoldBarEdge.bottom;
    return Flex(
      direction: bottom ? Axis.vertical : Axis.horizontal,
      textDirection: edge == FoldBarEdge.left
          ? TextDirection.rtl
          : TextDirection.ltr,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: body),
        barBuilder(context, bottom ? Axis.horizontal : Axis.vertical),
      ],
    );
  }
}
