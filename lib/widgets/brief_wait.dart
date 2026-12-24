import 'dart:async';

import 'package:flutter/widgets.dart';

/// Lets a page open once, complete, when a smaller answer is still on its way:
/// `hold` is true for up to [limit] after the page itself is ready. The web's
/// `hooks/useBriefWait.js` holds the same rule.
class BriefWait extends StatefulWidget {
  const BriefWait({
    super.key,
    required this.waiting,
    required this.builder,
    this.limit = const Duration(seconds: 1),
  });

  /// The page is ready and the smaller answer is not.
  final bool waiting;
  final Widget Function(BuildContext context, bool hold) builder;
  final Duration limit;

  @override
  State<BriefWait> createState() => _BriefWaitState();
}

class _BriefWaitState extends State<BriefWait> {
  Timer? _timer;
  bool _late = false;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(BriefWait old) {
    super.didUpdateWidget(old);
    _follow();
  }

  void _follow() {
    if (!widget.waiting) {
      _timer?.cancel();
      _timer = null;
    } else if (!_late) {
      _timer ??= Timer(widget.limit, () => setState(() => _late = true));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.waiting && !_late);
}
