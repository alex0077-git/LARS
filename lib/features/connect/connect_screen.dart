import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lars_frontend/core/layout/lars_layout.dart';
import 'package:lars_frontend/core/theme/lars_colors.dart';
import 'package:lars_frontend/features/connect/fuselage_chrome.dart';
import 'package:lars_frontend/features/connect/page_curl.dart';
import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/preview_lars_link.dart';
import 'package:lars_frontend/features/vehicle/vehicle_page.dart';

/// Connect is the first page. A successful heartbeat folds it onto the vehicle page.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({required this.link, super.key});

  final LarsLink link;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _foldDuration = Duration(milliseconds: 900);

  bool _busy = false;
  late final AnimationController _fold;
  PreviewLarsLink? _preview;

  LarsLink get _link => _preview ?? widget.link;

  @override
  void initState() {
    super.initState();
    _fold = AnimationController(vsync: this, duration: _foldDuration);
    widget.link.addListener(_onLinkChanged);
    widget.link.refreshPorts();
  }

  @override
  void dispose() {
    widget.link.removeListener(_onLinkChanged);
    _preview?.removeListener(_onLinkChanged);
    _preview?.dispose();
    _fold.dispose();
    super.dispose();
  }

  void _onLinkChanged() {
    if (!mounted) return;
    if (_link.isVehicleLinked && _fold.isDismissed) {
      _fold.forward();
    }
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
    await _fold.reverse();
    if (!mounted) return;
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
                      if (!larsFillsPhoneHeight(context)) ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: FuselageLogo(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Expanded(
                        child: AnimatedBuilder(
                          animation: _fold,
                          builder: (context, _) {
                            return _FoldStage(
                              link: _link,
                              busy: _busy,
                              fold: _fold.value,
                              onToggle: _toggleConnect,
                              onMockConnect: _mockConnect,
                              onDisconnect: _disconnect,
                            );
                          },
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

class _FoldStage extends StatelessWidget {
  const _FoldStage({
    required this.link,
    required this.busy,
    required this.fold,
    required this.onToggle,
    required this.onMockConnect,
    required this.onDisconnect,
  });

  final LarsLink link;
  final bool busy;
  final double fold;
  final VoidCallback onToggle;
  final VoidCallback onMockConnect;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final turned = Curves.easeInOutCubic.transform(fold);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (fold > 0)
          VehiclePage(link: link, busy: busy, onDisconnect: onDisconnect),
        if (fold < 1)
          PageCurl(
            progress: turned,
            child: _ConnectSheet(
              link: link,
              busy: busy,
              onToggle: onToggle,
              onMockConnect: onMockConnect,
            ),
          ),
      ],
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
        final width = constraints.maxWidth < 500 ? constraints.maxWidth : 500.0;
        if (larsFillsPhoneHeight(context)) {
          return _PhoneConnectBody(
            link: link,
            busy: busy,
            onToggle: onToggle,
            onMockConnect: onMockConnect,
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 78),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: _ConnectBody(
                link: link,
                busy: busy,
                onToggle: onToggle,
                onMockConnect: onMockConnect,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PhoneConnectBody extends StatelessWidget {
  const _PhoneConnectBody({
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(alignment: Alignment.centerLeft, child: FuselageLogo()),
        const SizedBox(height: 2),
        const _LarsFullName(),
        const SizedBox(height: 2),
        Text(
          'Connect to the vehicle',
          style: GoogleFonts.dmSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            height: 1.1,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: _ConnectCard(
                link: link,
                busy: busy,
                onToggle: onToggle,
                onMockConnect: onMockConnect,
                compact: true,
              ),
            ),
          ),
        ),
      ],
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _LarsFullName(),
        const SizedBox(height: 6),
        Text(
          'Connect to the vehicle',
          style: GoogleFonts.dmSans(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bluetooth COM → transmitter → receiver → operator. '
          'Connect finishes only after the operator HEARTBEAT arrives.',
          style: GoogleFonts.dmSans(
            fontSize: 13,
            height: 1.3,
            color: const Color(0xFFE8EEE8),
          ),
        ),
        const SizedBox(height: 8),
        _ConnectCard(
          link: link,
          busy: busy,
          onToggle: onToggle,
          onMockConnect: onMockConnect,
        ),
        const SizedBox(height: 8),
        _LinkFacts(link: link),
      ],
    );
  }
}

class _LarsFullName extends StatelessWidget {
  const _LarsFullName();

  @override
  Widget build(BuildContext context) {
    final compact = larsIsCompact(context);
    final base = GoogleFonts.dmSans(
      fontSize: compact ? 15 : 20,
      fontWeight: FontWeight.w700,
      height: 1.2,
      color: Colors.white,
    );
    final mark = base.copyWith(
      color: LarsColors.brand,
      fontWeight: FontWeight.w800,
      fontSize: compact ? 17 : 24,
    );

    return Text.rich(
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
      semanticsLabel: 'Load Assisted Rotary Stabilising System',
    );
  }
}

class _ConnectCard extends StatelessWidget {
  const _ConnectCard({
    required this.link,
    required this.busy,
    required this.onToggle,
    required this.onMockConnect,
    this.compact = false,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onMockConnect;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final linked = link.isVehicleLinked;
    final canPress = !busy && (linked || link.selectedPort != null);

    return LayoutBuilder(
      builder: (context, constraints) {
        final tight = compact && constraints.maxHeight < 280;
        final buttonHeight = compact ? 30.0 : 40.0;
        final gap = tight ? 2.0 : (compact ? 4.0 : 8.0);
        return _connectForm(
          linked: linked,
          canPress: canPress,
          buttonHeight: buttonHeight,
          gap: gap,
          tight: tight,
        );
      },
    );
  }

  Widget _connectForm({
    required bool linked,
    required bool canPress,
    required double buttonHeight,
    required double gap,
    required bool tight,
  }) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!tight) ...[
            Text(
              'Pair the transmitter over Bluetooth, then pick its outgoing COM port.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: compact ? 12 : 13,
                color: LarsColors.muted,
              ),
            ),
            SizedBox(height: gap),
          ],
          _PortAndBaud(link: link, locked: busy || linked),
          if (link.ports.isEmpty) ...[
            SizedBox(height: compact ? 2 : 6),
            Text(
              'No COM ports found. Pair Bluetooth, then Refresh ports.',
              maxLines: compact ? 1 : null,
              overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
              style: GoogleFonts.dmSans(
                fontSize: compact ? 11 : 13,
                fontWeight: FontWeight.w600,
                color: LarsColors.stale,
              ),
            ),
          ],
          SizedBox(height: gap),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: busy || linked ? null : link.refreshPorts,
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: compact
                      ? VisualDensity.compact
                      : VisualDensity.standard,
                  foregroundColor: LarsColors.ink,
                  side: const BorderSide(color: LarsColors.line),
                ),
                icon: Icon(Icons.refresh, size: compact ? 15 : 18),
                label: Text(
                  'Refresh ports',
                  style: GoogleFonts.dmSans(
                    fontSize: compact ? 12 : 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: compact ? 0 : 12),
              if (compact) const Spacer(),
              if (compact)
                FilledButton(
                  onPressed: canPress ? onToggle : null,
                  style: FilledButton.styleFrom(
                    minimumSize: Size(96, buttonHeight),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    backgroundColor: linked
                        ? LarsColors.danger
                        : LarsColors.accent,
                    disabledBackgroundColor: const Color(0xFFD5DDD8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _connectLabel(linked: linked, compact: true),
                )
              else
                Expanded(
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
                    child: _connectLabel(linked: linked, compact: false),
                  ),
                ),
            ],
          ),
          SizedBox(height: gap),
          if (compact)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: busy || linked ? null : onMockConnect,
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  foregroundColor: LarsColors.ink,
                  side: const BorderSide(color: LarsColors.line),
                ),
                child: Text(
                  'Mock connect',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
          else
            OutlinedButton(
              onPressed: busy || linked ? null : onMockConnect,
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, buttonHeight),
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
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(
              'Shows the page fold and ground page without the operator. '
              'Preview readings are not from the vehicle.',
              style: GoogleFonts.dmSans(fontSize: 12, color: LarsColors.muted),
            ),
          ],
          if (link.error != null) ...[
            SizedBox(height: compact ? 2 : 8),
            Text(
              link.error!,
              maxLines: compact ? 1 : null,
              overflow: compact ? TextOverflow.ellipsis : TextOverflow.visible,
              style: GoogleFonts.dmSans(
                fontSize: compact ? 11 : 13,
                fontWeight: FontWeight.w600,
                color: LarsColors.danger,
              ),
            ),
          ],
          if (compact) ...[
            SizedBox(height: tight ? 4 : 6),
            const Divider(height: 1, color: LarsColors.line),
            SizedBox(height: tight ? 4 : 6),
            _LinkFacts(link: link, embedded: true),
          ],
        ],
      ),
    );
  }

  Widget _connectLabel({required bool linked, required bool compact}) {
    if (busy) {
      return SizedBox(
        height: compact ? 16 : 20,
        width: compact ? 16 : 20,
        child: CircularProgressIndicator(
          strokeWidth: compact ? 2.2 : 2.4,
          color: Colors.white,
        ),
      );
    }
    return Text(
      linked ? 'Disconnect' : 'Connect',
      style: GoogleFonts.dmSans(
        fontSize: compact ? 12 : 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _PortAndBaud extends StatelessWidget {
  const _PortAndBaud({required this.link, required this.locked});

  final LarsLink link;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final portField = _DropdownField<String>(
          label: 'COM port (Bluetooth outgoing)',
          value: link.selectedPort,
          hint: 'Select port',
          items: [
            for (final port in link.ports)
              DropdownMenuItem(value: port, child: Text(port)),
          ],
          onChanged: locked ? null : link.selectPort,
        );
        final baudField = _DropdownField<int>(
          label: 'Baud',
          value: link.baudRate,
          items: [
            for (final baud in LarsLink.commonBaudRates)
              DropdownMenuItem(value: baud, child: Text('$baud')),
          ],
          onChanged: locked
              ? null
              : (value) {
                  if (value != null) link.setBaudRate(value);
                },
        );
        if (constraints.maxWidth < 420 && !larsIsCompact(context)) {
          return Column(
            children: [portField, const SizedBox(height: 10), baudField],
          );
        }
        return Row(
          children: [
            Expanded(flex: 3, child: portField),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: baudField),
          ],
        );
      },
    );
  }
}

class _DropdownField<T> extends StatelessWidget {
  const _DropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final T? value;
  final String? hint;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final selectedInList = items.any((item) => item.value == value);

    return DropdownButtonFormField<T>(
      key: ValueKey<String>('$label-$value-${items.length}'),
      isExpanded: true,
      initialValue: selectedInList ? value : null,
      hint: hint == null ? null : Text(hint!),
      items: items,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: larsFillsPhoneHeight(context)
            ? const EdgeInsets.fromLTRB(8, 4, 6, 4)
            : const EdgeInsets.fromLTRB(10, 8, 8, 8),
      ),
    );
  }
}

class _LinkFacts extends StatelessWidget {
  const _LinkFacts({required this.link, this.embedded = false});

  final LarsLink link;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final snapshot = link.snapshot;
    final linked = link.isVehicleLinked;
    final vehicle = snapshot.systemId == null
        ? '—'
        : 'sys ${snapshot.systemId} / comp ${snapshot.componentId ?? '—'}';

    final factColumns = LayoutBuilder(
      builder: (context, constraints) {
        final spread =
            embedded &&
            constraints.maxHeight.isFinite &&
            constraints.maxHeight <= 96;
        return Row(
          crossAxisAlignment: spread
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _factColumn(
                spread: spread,
                facts: [
                  _fact('Port', link.selectedPort ?? '—'),
                  _fact('Baud', '${link.baudRate}'),
                  _fact(
                    'Bytes received',
                    linked || link.isPortOpen ? '${link.rxByteCount}' : '—',
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _factColumn(
                spread: spread,
                facts: [
                  _fact('Heartbeats', linked ? '${link.heartbeatCount}' : '—'),
                  _fact('Vehicle', vehicle),
                  _fact('System', linked ? snapshot.systemStateLabel : '—'),
                ],
              ),
            ),
          ],
        );
      },
    );

    final facts = Column(
      children: [
        _StatusRow(label: link.linkStatusLabel, live: linked),
        SizedBox(height: embedded ? 4 : 8),
        factColumns,
      ],
    );
    if (embedded) return facts;
    return _Panel(child: facts);
  }

  Widget _factColumn({required bool spread, required List<Widget> facts}) {
    return Column(
      mainAxisAlignment: spread
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: [
        for (var index = 0; index < facts.length; index++) ...[
          if (!spread && index > 0) const SizedBox(height: 4),
          facts[index],
        ],
      ],
    );
  }

  Widget _fact(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: embedded ? 0 : 2),
      child: Row(
        children: [
          SizedBox(
            width: embedded ? 100 : 108,
            child: Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: embedded ? 12 : 13,
                height: embedded ? 1.0 : null,
                color: LarsColors.muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: embedded ? 12 : 13,
                fontWeight: FontWeight.w600,
                height: embedded ? 1.0 : null,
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
      padding: compact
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
      body: Center(
        child: Text(
          'Rotate the phone to landscape.',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
    );
  }
}
