import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lars_frontend/core/theme/lars_colors.dart';
import 'package:lars_frontend/features/link/lars_link.dart';

/// The only screen in this build. Connection is done only after the operator HEARTBEAT.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({required this.link, super.key});

  final LarsLink link;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  bool _busy = false;

  LarsLink get _link => widget.link;

  @override
  void initState() {
    super.initState();
    _link.refreshPorts();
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

  Future<void> _disconnect() async {
    setState(() => _busy = true);
    await _link.disconnect();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _link,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const _FuselageBackground(),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 24, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: _FuselageLogo(),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth < 640
                                ? constraints.maxWidth
                                : 640.0;
                            return Padding(
                              padding: const EdgeInsets.only(top: 78),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.topCenter,
                                child: SizedBox(
                                  width: width,
                                  child: _ConnectBody(
                                    link: _link,
                                    busy: _busy,
                                    onToggle: _toggleConnect,
                                  ),
                                ),
                              ),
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

class _ConnectBody extends StatelessWidget {
  const _ConnectBody({
    required this.link,
    required this.busy,
    required this.onToggle,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onToggle;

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
    final base = GoogleFonts.dmSans(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: Colors.white,
    );
    final mark = base.copyWith(
      color: LarsColors.brand,
      fontWeight: FontWeight.w800,
      fontSize: 24,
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

class _FuselageBackground extends StatelessWidget {
  const _FuselageBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/fuselage_hero.jpeg',
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xB3061210),
                Color(0x73061210),
                Color(0x99061210),
              ],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x66061210),
                Color(0x33061210),
                Color(0xB3061210),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FuselageLogo extends StatelessWidget {
  const _FuselageLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/fuselage_logo.png',
      key: const Key('fuselage-logo'),
      height: 42,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Fuselage Innovations',
    );
  }
}

class _ConnectCard extends StatelessWidget {
  const _ConnectCard({
    required this.link,
    required this.busy,
    required this.onToggle,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final linked = link.isVehicleLinked;
    final canPress = !busy && (linked || link.selectedPort != null);

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pair the transmitter over Bluetooth, then pick its outgoing COM port.',
            style: GoogleFonts.dmSans(fontSize: 13, color: LarsColors.muted),
          ),
          const SizedBox(height: 10),
          _PortAndBaud(link: link, locked: busy || linked),
          if (link.ports.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'No COM ports found. Pair Bluetooth, then Refresh ports.',
              style: GoogleFonts.dmSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: LarsColors.stale,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: busy || linked ? null : link.refreshPorts,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: LarsColors.ink,
                  side: const BorderSide(color: LarsColors.line),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh ports'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: canPress ? onToggle : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    backgroundColor:
                        linked ? LarsColors.danger : LarsColors.accent,
                    disabledBackgroundColor: const Color(0xFFD5DDD8),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          linked ? 'Disconnect' : 'Connect',
                          style: GoogleFonts.dmSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (link.error != null) ...[
            const SizedBox(height: 8),
            Text(
              link.error!,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: LarsColors.danger,
              ),
            ),
          ],
        ],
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
        if (constraints.maxWidth < 420) {
          return Column(
            children: [
              portField,
              const SizedBox(height: 10),
              baudField,
            ],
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
      ),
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

    return _Panel(
      child: Column(
        children: [
          _StatusRow(label: link.linkStatusLabel, live: linked),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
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
                child: Column(
                  children: [
                    _fact('Heartbeats', linked ? '${link.heartbeatCount}' : '—'),
                    _fact('Vehicle', vehicle),
                    _fact('System', linked ? snapshot.systemStateLabel : '—'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fact(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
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
    return Row(
      children: [
        Text(
          'Status',
          style: GoogleFonts.dmSans(fontSize: 13, color: LarsColors.muted),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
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
