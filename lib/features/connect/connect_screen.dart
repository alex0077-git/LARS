import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lars_frontend/core/layout/lars_layout.dart';
import 'package:lars_frontend/core/theme/lars_colors.dart';
import 'package:lars_frontend/features/connect/fuselage_chrome.dart';
import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/preview_lars_link.dart';
import 'package:lars_frontend/features/vehicle/vehicle_page.dart';

/// Connect is the first page. A successful heartbeat opens the vehicle page.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({required this.link, super.key});

  final LarsLink link;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  bool _busy = false;
  PreviewLarsLink? _preview;

  LarsLink get _link => _preview ?? widget.link;

  @override
  void initState() {
    super.initState();
    widget.link.addListener(_onLinkChanged);
    widget.link.refreshPorts();
  }

  @override
  void dispose() {
    widget.link.removeListener(_onLinkChanged);
    _preview?.removeListener(_onLinkChanged);
    _preview?.dispose();
    super.dispose();
  }

  void _onLinkChanged() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _toggleConnect() async {
    if (_busy) return;

    if (_link.isVehicleLinked) {
      await _disconnect();
      return;
    }

    await _connect();
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    await _link.connectAndWaitForHeartbeat();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  Future<void> _mockConnect() async {
    if (_busy || _link.isVehicleLinked) return;

    final preview = PreviewLarsLink();
    preview.addListener(_onLinkChanged);
    setState(() {
      _busy = true;
      _preview = preview;
    });
    await preview.connectAndWaitForHeartbeat();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  Future<void> _disconnect() async {
    setState(() => _busy = true);
    await _link.disconnect();
    if (!mounted) return;
    setState(() => _busy = false);
    _closePreview();
  }

  void _closePreview() {
    final preview = _preview;
    if (preview == null) return;
    preview.removeListener(_onLinkChanged);
    preview.dispose();
    _preview = null;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _link,
      builder: (context, _) {
        if (larsIsPortrait(context)) {
          return const _RotateForLandscape();
        }
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const FuselageBackground(),
              SafeArea(
                child: Padding(
                  padding: larsIsCompact(context)
                      ? const EdgeInsets.fromLTRB(12, 6, 12, 6)
                      : const EdgeInsets.fromLTRB(20, 14, 24, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: FuselageLogo(),
                      ),
                      if (!_link.isVehicleLinked) ...[
                        SizedBox(height: larsFillsPhoneHeight(context) ? 2 : 6),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: _LarsFullName(),
                        ),
                      ],
                      SizedBox(height: larsFillsPhoneHeight(context) ? 2 : 10),
                      Expanded(
                        child: _link.isVehicleLinked
                            ? VehiclePage(
                                link: _link,
                                busy: _busy,
                                onDisconnect: _disconnect,
                              )
                            : _ConnectSheet(
                                link: _link,
                                busy: _busy,
                                onToggle: _toggleConnect,
                                onMockConnect: _mockConnect,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ConnectSheet extends StatelessWidget {
  const _ConnectSheet({
    required this.link,
    required this.busy,
    required this.onToggle,
    required this.onMockConnect,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onMockConnect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = larsFillsPhoneHeight(context) ? 280.0 : 500.0;
        final width = constraints.maxWidth < maxWidth
            ? constraints.maxWidth
            : maxWidth;
        final body = SizedBox(
          width: width,
          child: _ConnectBody(
            link: link,
            busy: busy,
            onToggle: onToggle,
            onMockConnect: onMockConnect,
          ),
        );
        if (larsFillsPhoneHeight(context)) {
          return LayoutBuilder(
            builder: (context, viewport) {
              return SingleChildScrollView(
                key: const Key('phone-connect-scroll'),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: viewport.maxHeight),
                  child: Align(
                    alignment: const Alignment(0, 0.75),
                    child: body,
                  ),
                ),
              );
            },
          );
        }
        return Align(
          alignment: const Alignment(0, 0.55),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: body,
          ),
        );
      },
    );
  }
}

class _ConnectBody extends StatelessWidget {
  const _ConnectBody({
    required this.link,
    required this.busy,
    required this.onToggle,
    required this.onMockConnect,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onMockConnect;

  @override
  Widget build(BuildContext context) {
    final phone = larsFillsPhoneHeight(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Connect to the vehicle',
          style: GoogleFonts.dmSans(
            fontSize: phone ? 20 : 24,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        SizedBox(height: phone ? 2 : 4),
        _SingleLineText(
          'Connect finishes only after the operator HEARTBEAT arrives.',
          style: GoogleFonts.dmSans(
            fontSize: 13,
            height: 1.3,
            color: const Color(0xFFE8EEE8),
          ),
          singleLine: phone,
        ),
        SizedBox(height: phone ? 4 : 8),
        _ConnectCard(
          link: link,
          busy: busy,
          onToggle: onToggle,
          onMockConnect: onMockConnect,
        ),
        SizedBox(height: phone ? 4 : 8),
        _LinkFacts(link: link),
      ],
    );
  }
}

class _LarsFullName extends StatelessWidget {
  const _LarsFullName();

  @override
  Widget build(BuildContext context) {
    final base = GoogleFonts.dmSans(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.2,
      color: Colors.white,
    );
    final mark = base.copyWith(
      color: LarsColors.brand,
      fontWeight: FontWeight.w800,
      fontSize: 24,
    );

    final name = Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: 'L', style: mark),
          const TextSpan(text: 'oad '),
          TextSpan(text: 'A', style: mark),
          const TextSpan(text: 'ssisted '),
          TextSpan(text: 'R', style: mark),
          const TextSpan(text: 'otary '),
          TextSpan(text: 'S', style: mark),
          const TextSpan(text: 'tabilising System'),
        ],
      ),
      maxLines: larsFillsPhoneHeight(context) ? 1 : null,
      semanticsLabel: 'Load Assisted Rotary Stabilising System',
    );
    if (!larsFillsPhoneHeight(context)) return name;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: name,
    );
  }
}

class _ConnectCard extends StatelessWidget {
  const _ConnectCard({
    required this.link,
    required this.busy,
    required this.onToggle,
    required this.onMockConnect,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onMockConnect;

  @override
  Widget build(BuildContext context) {
    final linked = link.isVehicleLinked;
    final canPress = !busy;

    final phone = larsFillsPhoneHeight(context);
    final buttonHeight = phone ? 36.0 : 40.0;
    final mockButtonHeight = phone ? 28.0 : 32.0;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: buttonHeight,
                  child: FilledButton(
                    onPressed: canPress ? onToggle : null,
                    style: FilledButton.styleFrom(
                      minimumSize: Size(0, buttonHeight),
                      backgroundColor: linked
                          ? LarsColors.danger
                          : LarsColors.accent,
                      disabledBackgroundColor: const Color(0xFFD5DDD8),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _connectLabel(linked: linked),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: phone ? 4 : 8),
          SizedBox(
            height: mockButtonHeight,
            child: OutlinedButton(
              onPressed: busy || linked ? null : onMockConnect,
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, mockButtonHeight),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                foregroundColor: LarsColors.ink,
                side: const BorderSide(color: LarsColors.line),
              ),
              child: Text(
                'Mock connect',
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(height: phone ? 2 : 4),
          _SingleLineText(
            'Shows the ground page without the operator. '
            'Preview readings are not from the vehicle.',
            style: GoogleFonts.dmSans(fontSize: 12, color: LarsColors.muted),
            singleLine: phone,
          ),
          if (link.error != null) ...[
            SizedBox(height: phone ? 2 : 8),
            _SingleLineText(
              link.error!,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: LarsColors.danger,
              ),
              singleLine: phone,
            ),
          ],
        ],
      ),
    );
  }

  Widget _connectLabel({required bool linked}) {
    if (busy) {
      return const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
      );
    }
    return Text(
      linked ? 'Disconnect' : 'Connect',
      style: GoogleFonts.dmSans(fontSize: 15, fontWeight: FontWeight.w700),
    );
  }
}

class _SingleLineText extends StatelessWidget {
  const _SingleLineText(
    this.text, {
    required this.style,
    required this.singleLine,
  });

  final String text;
  final TextStyle style;
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, maxLines: singleLine ? 1 : null, style: style);
    if (!singleLine) return label;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: label,
    );
  }
}

class _LinkFacts extends StatelessWidget {
  const _LinkFacts({required this.link});

  final LarsLink link;

  @override
  Widget build(BuildContext context) {
    final snapshot = link.snapshot;
    final linked = link.isVehicleLinked;
    final vehicle = snapshot.systemId == null
        ? '—'
        : 'sys ${snapshot.systemId} / comp ${snapshot.componentId ?? '—'}';

    final factColumns = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _factColumn(
            context: context,
            facts: [
              _fact(
                context,
                'Bytes received',
                linked || link.isPortOpen ? '${link.rxByteCount}' : '—',
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _factColumn(
            context: context,
            facts: [
              _fact(
                context,
                'Heartbeats',
                linked ? '${link.heartbeatCount}' : '—',
              ),
              _fact(context, 'Vehicle', vehicle),
              _fact(
                context,
                'System',
                linked ? snapshot.systemStateLabel : '—',
              ),
            ],
          ),
        ),
      ],
    );

    final facts = Column(
      children: [
        _StatusRow(label: link.linkStatusLabel, live: linked),
        SizedBox(height: larsFillsPhoneHeight(context) ? 2 : 8),
        factColumns,
      ],
    );
    return _Panel(child: facts);
  }

  Widget _factColumn({
    required BuildContext context,
    required List<Widget> facts,
  }) {
    return Column(
      children: [
        for (var index = 0; index < facts.length; index++) ...[
          if (index > 0)
            SizedBox(height: larsFillsPhoneHeight(context) ? 1 : 4),
          facts[index],
        ],
      ],
    );
  }

  Widget _fact(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: larsFillsPhoneHeight(context) ? 0 : 2,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: GoogleFonts.dmSans(fontSize: 13, color: LarsColors.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: LarsColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.live});

  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final compact = larsIsCompact(context);
    return Row(
      children: [
        Text(
          'Status',
          style: GoogleFonts.dmSans(
            fontSize: compact ? 12 : 13,
            color: LarsColors.muted,
          ),
        ),
        const Spacer(),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: compact ? 2 : 4,
          ),
          decoration: BoxDecoration(
            color: live ? LarsColors.liveSoft : const Color(0xFFE7E4DE),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: live ? LarsColors.live : LarsColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = larsIsCompact(context);
    return Container(
      padding: larsFillsPhoneHeight(context)
          ? const EdgeInsets.fromLTRB(8, 4, 8, 4)
          : compact
          ? const EdgeInsets.fromLTRB(8, 6, 8, 6)
          : const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: LarsColors.card.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x66FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _RotateForLandscape extends StatelessWidget {
  const _RotateForLandscape();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          FuselageBackground(),
          Center(
            child: Text(
              'Rotate the phone to landscape.',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
          ),
        ],
      ),
    );
  }
}
