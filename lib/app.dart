import 'package:flutter/material.dart';
import 'package:lars_frontend/core/theme/lars_colors.dart';
import 'package:lars_frontend/features/connect/connect_screen.dart';
import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/mavlink_link_service.dart';

class LarsApp extends StatefulWidget {
  const LarsApp({super.key, this.link});

  /// Injected in tests. The running app creates a real MAVLink COM link.
  final LarsLink? link;

  @override
  State<LarsApp> createState() => _LarsAppState();
}

class _LarsAppState extends State<LarsApp> {
  late final LarsLink _link;
  late final bool _ownsLink;

  @override
  void initState() {
    super.initState();
    _ownsLink = widget.link == null;
    _link = widget.link ?? MavlinkLinkService();
  }

  @override
  void dispose() {
    if (_ownsLink) _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'lars',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.black,
        colorScheme: ColorScheme.fromSeed(
          seedColor: LarsColors.brand,
          brightness: Brightness.light,
        ),
      ),
      home: ConnectScreen(link: _link),
    );
  }
}
