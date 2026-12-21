import 'package:dart_mavlink/dialects/common.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lars_frontend/core/layout/lars_layout.dart';
import 'package:lars_frontend/core/theme/lars_colors.dart';
import 'package:lars_frontend/features/connect/fuselage_chrome.dart';
import 'package:lars_frontend/features/link/lars_link.dart';
import 'package:lars_frontend/features/link/received_text_message.dart';
import 'package:lars_frontend/features/link/vehicle_snapshot.dart';

/// Ground page shown after the operator heartbeat. Empty slots stay blank.
class VehiclePage extends StatefulWidget {
  const VehiclePage({
    required this.link,
    required this.busy,
    required this.onDisconnect,
    super.key,
  });

  static const int batterySlots = 6;
  static const int thrusterSlots = 4;

  final LarsLink link;
  final bool busy;
  final VoidCallback onDisconnect;

  @override
  State<VehiclePage> createState() => _VehiclePageState();
}

class _VehiclePageState extends State<VehiclePage> {
  bool _showBatteryDetails = false;
  bool _commandBusy = false;

  LarsLink get _link => widget.link;

  Future<void> _runCommand(Future<bool> Function() command) async {
    if (_commandBusy || widget.busy) return;
    setState(() => _commandBusy = true);
    await command();
    if (!mounted) return;
    setState(() => _commandBusy = false);
  }

  Future<void> _changeMode(LarsOperatingMode mode) async {
    final current = operatingModeFromBaseMode(_link.snapshot.baseMode);
    if (current == mode || _link.isEmergencyShutdown) return;
    final label = mode == LarsOperatingMode.automatic
        ? 'AUTOMATIC MODE'
        : 'MANUAL MODE';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm mode change'),
        content: Text('Switch the operator to $label?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Change mode'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runCommand(() => _link.setOperatingMode(mode));
  }

  Future<void> _confirmShutdown() async {
    if (_link.isEmergencyShutdown) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Emergency Shutdown'),
        content: const Text(
          'This asks the operator to stop the thrusters and disable the controller.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Shutdown Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runCommand(_link.emergencyShutdown);
  }

  Future<void> _confirmRestart() async {
    if (!_link.isEmergencyShutdown) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const _RestartDialog(),
    );
    if (confirmed != true || !mounted) return;
    await _runCommand(_link.restartSystem);
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _link.snapshot;
    final locked = widget.busy || _commandBusy;
    final compact = larsIsCompact(context);
    final gap = larsIsShort(context) ? 2.0 : (compact ? 4.0 : 6.0);

    return Padding(
      key: const Key('vehicle-page'),
      padding: EdgeInsets.only(top: compact ? 0 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            link: _link,
            busy: locked,
            onDisconnect: widget.onDisconnect,
          ),
          if (_link.isPreview) ...[
            SizedBox(height: gap),
            const _PreviewBanner(),
          ],
          if (_link.error != null) ...[
            SizedBox(height: gap),
            Text(
              _link.error!,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFFD0D6),
              ),
            ),
          ],
          SizedBox(height: gap),
          Expanded(
            child: _showBatteryDetails
                ? _BatteryDetails(
                    snapshot: snapshot,
                    onBack: () => setState(() => _showBatteryDetails = false),
                  )
                : _GroundLayout(
                    link: _link,
                    locked: locked,
                    onModeChanged: _changeMode,
                    onMoreBatteryDetails: () {
                      setState(() => _showBatteryDetails = true);
                    },
                    onEmergencyShutdown: _confirmShutdown,
                    onSystemRestart: _confirmRestart,
                  ),
          ),
        ],
      ),
    );
  }
}

class _GroundLayout extends StatelessWidget {
  const _GroundLayout({
    required this.link,
    required this.locked,
    required this.onModeChanged,
    required this.onMoreBatteryDetails,
    required this.onEmergencyShutdown,
    required this.onSystemRestart,
  });

  final LarsLink link;
  final bool locked;
  final ValueChanged<LarsOperatingMode> onModeChanged;
  final VoidCallback onMoreBatteryDetails;
  final VoidCallback onEmergencyShutdown;
  final VoidCallback onSystemRestart;

  @override
  Widget build(BuildContext context) {
    final snapshot = link.snapshot;
    final compact = larsIsCompact(context);
    final short = larsIsShort(context);
    final gap = short ? 2.0 : (compact ? 3.0 : 6.0);
    final phone = larsFillsPhoneHeight(context);
    final desktop = !compact && !phone;
    final batteryRow = Row(
      crossAxisAlignment:
          desktop ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 7,
          child: _BatteryStatus(
            snapshot: snapshot,
            onMoreDetails: onMoreBatteryDetails,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 4,
          child: _SystemStatus(link: link),
        ),
      ],
    );
    final batteries = desktop ? IntrinsicHeight(child: batteryRow) : batteryRow;

    final bottom = _BottomRow(
      link: link,
      locked: locked,
      onEmergencyShutdown: onEmergencyShutdown,
      onSystemRestart: onSystemRestart,
    );
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact)
          _CompactCommandBar(
            mode: operatingModeFromBaseMode(snapshot.baseMode),
            modeEnabled: !locked && !link.isEmergencyShutdown,
            onModeChanged: onModeChanged,
          )
        else
          _CommandBar(
            mode: operatingModeFromBaseMode(snapshot.baseMode),
            modeEnabled: !locked && !link.isEmergencyShutdown,
            onModeChanged: onModeChanged,
          ),
        SizedBox(height: gap),
        batteries,
        SizedBox(height: gap),
        _ThrusterControl(snapshot: snapshot),
        SizedBox(height: gap),
        if (phone)
          SizedBox(height: 168, child: bottom)
        else
          Expanded(child: bottom),
      ],
    );
    if (!phone) return page;
    return SingleChildScrollView(
      key: const Key('phone-ground-scroll'),
      child: page,
    );
  }
}

class _BottomRow extends StatelessWidget {
  const _BottomRow({
    required this.link,
    required this.locked,
    required this.onEmergencyShutdown,
    required this.onSystemRestart,
  });

  final LarsLink link;
  final bool locked;
  final VoidCallback onEmergencyShutdown;
  final VoidCallback onSystemRestart;

  @override
  Widget build(BuildContext context) {
    final compact = larsIsCompact(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _ErrorLog(messages: link.snapshot.texts)),
        const SizedBox(width: 6),
        SizedBox(
          width: compact ? 220 : 280,
          child: _SafetyPanel(
            shutdown: link.isEmergencyShutdown,
            enabled: !locked,
            onEmergencyShutdown: onEmergencyShutdown,
            onSystemRestart: onSystemRestart,
          ),
        ),
      ],
    );
  }
}

class _PreviewBanner extends StatelessWidget {
  const _PreviewBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('preview-banner'),
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: larsIsShort(context) ? 2 : (larsIsCompact(context) ? 3 : 6),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'Preview only. These readings are not from the operator.',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.dmSans(
          fontSize: larsIsCompact(context) ? 11 : 13,
          fontWeight: FontWeight.w700,
          color: LarsColors.stale,
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.link,
    required this.busy,
    required this.onDisconnect,
  });

  final LarsLink link;
  final bool busy;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (larsFillsPhoneHeight(context)) ...[
          const FuselageLogo(),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            'Operator link',
            style: GoogleFonts.dmSans(
              fontSize: larsIsCompact(context) ? 16 : 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        _StatusChip(
          label: link.linkStatusLabel,
          live: link.isVehicleLinked && !link.isPreview,
        ),
        const SizedBox(width: 10),
        FilledButton(
          onPressed: busy ? null : onDisconnect,
          style: FilledButton.styleFrom(
            minimumSize: Size(120, larsIsShort(context) ? 30 : (larsIsCompact(context) ? 36 : 36)),
            tapTargetSize: larsIsShort(context)
                ? MaterialTapTargetSize.shrinkWrap
                : MaterialTapTargetSize.padded,
            backgroundColor: LarsColors.danger,
            foregroundColor: Colors.white,
          ),
          child: Text(
            'Disconnect',
            style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _CompactCommandBar extends StatelessWidget {
  const _CompactCommandBar({
    required this.mode,
    required this.modeEnabled,
    required this.onModeChanged,
  });

  final LarsOperatingMode? mode;
  final bool modeEnabled;
  final ValueChanged<LarsOperatingMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: larsIsShort(context) ? 36 : 54,
      child: Row(
        children: [
          Text(
            'MODE SELECTION',
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ModeButton(
              label: 'AUTOMATIC MODE',
              selected: mode == LarsOperatingMode.automatic,
              onPressed: modeEnabled
                  ? () => onModeChanged(LarsOperatingMode.automatic)
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ModeButton(
              label: 'MANUAL MODE',
              selected: mode == LarsOperatingMode.manual,
              onPressed: modeEnabled
                  ? () => onModeChanged(LarsOperatingMode.manual)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommandBar extends StatelessWidget {
  const _CommandBar({
    required this.mode,
    required this.modeEnabled,
    required this.onModeChanged,
  });

  final LarsOperatingMode? mode;
  final bool modeEnabled;
  final ValueChanged<LarsOperatingMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'MODE SELECTION',
      child: Row(
        children: [
          Expanded(
            child: _ModeButton(
              label: 'AUTOMATIC MODE',
              selected: mode == LarsOperatingMode.automatic,
              onPressed: modeEnabled
                  ? () => onModeChanged(LarsOperatingMode.automatic)
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ModeButton(
              label: 'MANUAL MODE',
              selected: mode == LarsOperatingMode.manual,
              onPressed: modeEnabled
                  ? () => onModeChanged(LarsOperatingMode.manual)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyPanel extends StatelessWidget {
  const _SafetyPanel({
    required this.shutdown,
    required this.enabled,
    required this.onEmergencyShutdown,
    required this.onSystemRestart,
  });

  final bool shutdown;
  final bool enabled;
  final VoidCallback onEmergencyShutdown;
  final VoidCallback onSystemRestart;

  @override
  Widget build(BuildContext context) {
    final tone = shutdown ? LarsColors.accent : LarsColors.danger;
    final compact = larsIsCompact(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        10,
        larsIsShort(context) ? 3 : (compact ? 4 : 8),
        10,
        larsIsShort(context) ? 3 : (compact ? 4 : 8),
      ),
      decoration: BoxDecoration(
        color: shutdown ? const Color(0xFFE7F6EE) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            shutdown ? 'SYSTEM RESTART' : 'EMERGENCY SHUTDOWN',
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: tone,
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(
              shutdown
                  ? 'System shutdown is active'
                  : 'Stops the thrusters and the controller.',
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: LarsColors.ink,
              ),
            ),
          ],
          SizedBox(height: compact ? 2 : 8),
          Expanded(
            child: shutdown
                ? FilledButton(
                    onPressed: enabled ? onSystemRestart : null,
                    style: FilledButton.styleFrom(
                      minimumSize: compact ? const Size(0, 28) : null,
                      tapTargetSize: compact
                          ? MaterialTapTargetSize.shrinkWrap
                          : MaterialTapTargetSize.padded,
                      backgroundColor: LarsColors.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'RESTART SYSTEM',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: GoogleFonts.dmSans(
                        fontSize: compact ? 12 : 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                : FilledButton(
                    key: const Key('emergency_shutdown_button'),
                    onPressed: enabled ? onEmergencyShutdown : null,
                    style: FilledButton.styleFrom(
                      minimumSize: compact ? const Size(0, 28) : null,
                      tapTargetSize: compact
                          ? MaterialTapTargetSize.shrinkWrap
                          : MaterialTapTargetSize.padded,
                      backgroundColor: LarsColors.danger,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'EMERGENCY SHUTDOWN',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: GoogleFonts.dmSans(
                        fontSize: compact ? 12 : 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: Size(0, larsIsShort(context) ? 34 : 50),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        backgroundColor: selected ? LarsColors.accent : const Color(0xFFE7E4DE),
        foregroundColor: selected ? Colors.white : LarsColors.ink,
        disabledBackgroundColor: const Color(0xFFE7E4DE),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: GoogleFonts.dmSans(
            fontSize: larsIsShort(context) ? 12 : 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _BatteryStatus extends StatelessWidget {
  const _BatteryStatus({
    required this.snapshot,
    required this.onMoreDetails,
  });

  final VehicleSnapshot snapshot;
  final VoidCallback onMoreDetails;

  @override
  Widget build(BuildContext context) {
    final compact = larsIsCompact(context);
    return _Panel(
      title: 'BATTERY STATUS',
      expand: !larsIsCompact(context) && !larsFillsPhoneHeight(context),
      trailing: TextButton(
        onPressed: onMoreDetails,
        style: TextButton.styleFrom(
          minimumSize: Size(0, larsIsCompact(context) ? 16 : 22),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        child: Text(compact ? 'Details' : 'More Battery Details'),
      ),
      child: Column(
        children: [
          _batteryRow(context, snapshot, 0),
          SizedBox(height: larsFillsPhoneHeight(context) ? 4 : (compact ? 2 : 6)),
          _batteryRow(context, snapshot, 3),
        ],
      ),
    );
  }

  Widget _batteryRow(
    BuildContext context,
    VehicleSnapshot snapshot,
    int firstSlot,
  ) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var id = firstSlot; id < firstSlot + 3; id++) ...[
          if (id > firstSlot) const SizedBox(width: 6),
          Expanded(
            child: _BatteryCard(
              slot: id,
              reading: snapshot.batteries[id],
            ),
          ),
        ],
      ],
    );
    return row;
  }
}

class _BatteryCard extends StatelessWidget {
  const _BatteryCard({required this.slot, required this.reading});

  final int slot;
  final BatteryReading? reading;

  @override
  Widget build(BuildContext context) {
    final compact = larsIsCompact(context);
    return _card(
      context,
      spread: false,
      gap: larsFillsPhoneHeight(context)
          ? 2
          : (larsIsShort(context) ? 1 : (compact ? 1 : 4)),
    );
  }

  Widget _card(
    BuildContext context, {
    required bool spread,
    required double gap,
  }) {
    final pack = reading;
    final charging = _isCharging(pack?.currentA);
    final compact = larsIsCompact(context);
    return Container(
          padding: EdgeInsets.fromLTRB(
            8,
            larsFillsPhoneHeight(context)
                ? 3
                : (larsIsShort(context) || compact ? 1 : 4),
            8,
            larsFillsPhoneHeight(context)
                ? 3
                : (larsIsShort(context) || compact ? 1 : 4),
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: charging ? LarsColors.accent : LarsColors.line,
            ),
            boxShadow: charging ? _chargingShadow : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment:
                spread ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'B${slot + 1}',
                    style: GoogleFonts.dmSans(
                      fontSize: larsIsShort(context) ? 11 : (compact ? 12 : 13),
                      fontWeight: FontWeight.w800,
                      height: compact ? 1.0 : null,
                      color: LarsColors.ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _percent(pack?.remainingPercent),
                    style: GoogleFonts.dmSans(
                      fontSize: larsIsShort(context) ? 11 : (compact ? 12 : 13),
                      fontWeight: FontWeight.w800,
                      height: compact ? 1.0 : null,
                      color: LarsColors.ink,
                    ),
                  ),
                ],
              ),
              if (!spread) SizedBox(height: gap),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _volts(pack?.voltageV),
                      maxLines: 1,
                      softWrap: false,
                      style: GoogleFonts.dmSans(
                        fontSize: larsIsShort(context) ? 11 : (compact ? 12 : 13),
                        fontWeight: FontWeight.w700,
                        height: compact ? 1.0 : null,
                        color: LarsColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    _amps(pack?.currentA),
                    maxLines: 1,
                    softWrap: false,
                    style: GoogleFonts.dmSans(
                      fontSize: larsIsShort(context) ? 11 : (compact ? 12 : 13),
                      fontWeight: FontWeight.w700,
                      height: compact ? 1.0 : null,
                      color: charging ? LarsColors.live : LarsColors.ink,
                    ),
                  ),
                ],
              ),
              if (!spread) SizedBox(height: gap > 2 ? 2 : gap),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _temp(pack?.temperatureC),
                      maxLines: 1,
                      style: GoogleFonts.dmSans(
                        fontSize: larsIsShort(context) ? 10 : (compact ? 11 : 12),
                        height: compact ? 1.0 : null,
                        color: LarsColors.muted,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _chargeMode(pack?.currentA),
                          maxLines: 1,
                          style: GoogleFonts.dmSans(
                            fontSize:
                                larsIsShort(context) ? 10 : (compact ? 11 : 12),
                            fontWeight:
                                charging ? FontWeight.w800 : FontWeight.w500,
                            height: compact ? 1.0 : null,
                            color:
                                charging ? LarsColors.live : LarsColors.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
  }
}

class _ThrusterControl extends StatelessWidget {
  const _ThrusterControl({required this.snapshot});

  final VehicleSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final cards = Row(
      children: [
        for (var index = 0; index < VehiclePage.thrusterSlots; index++) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: _ThrusterCard(
              slot: index,
              reading: snapshot.thrusters[index],
            ),
          ),
        ],
      ],
    );
    if (larsIsCompact(context)) return cards;
    return _Panel(
      title: 'THRUSTER CONTROL',
      child: cards,
    );
  }
}

class _ThrusterCard extends StatelessWidget {
  const _ThrusterCard({required this.slot, required this.reading});

  final int slot;
  final ThrusterReading? reading;

  @override
  Widget build(BuildContext context) {
    final thruster = reading;
    final stopped = thruster != null && thruster.rpm == 0;
    final status = thruster == null
        ? '—'
        : stopped
            ? 'OFF'
            : 'ON';
    final tone = stopped ? LarsColors.danger : LarsColors.ink;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: larsIsShort(context) ? 2 : (larsIsCompact(context) ? 3 : 6),
      ),
      decoration: BoxDecoration(
        color: stopped ? const Color(0xFFFFF1F2) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: stopped ? LarsColors.danger : LarsColors.line,
          width: stopped ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Text(
            'T${slot + 1}',
            style: GoogleFonts.dmSans(
              fontSize: larsIsCompact(context) ? 13 : 16,
              fontWeight: FontWeight.w800,
              color: tone,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              thruster == null ? '—' : '${thruster.rpm} rpm',
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: larsIsCompact(context) ? 13 : 16,
                fontWeight: FontWeight.w700,
                color: tone,
              ),
            ),
          ),
          Text(
            status,
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w800,
              color: status == 'ON'
                  ? LarsColors.live
                  : stopped
                      ? LarsColors.danger
                      : LarsColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SystemStatus extends StatelessWidget {
  const _SystemStatus({required this.link});

  final LarsLink link;

  @override
  Widget build(BuildContext context) {
    final snapshot = link.snapshot;
    final named = snapshot.namedValues.entries.toList();
    final faults = snapshot.healthFaults;
    final compact = larsIsCompact(context);
    return _Panel(
      title: 'SYSTEM STATUS',
      expand: !compact && !larsFillsPhoneHeight(context),
      trailing: compact
          ? null
          : Text(
              'CONTROLLER STATUS',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: LarsColors.muted,
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            link.isVehicleLinked ? snapshot.systemStateLabel : '—',
            style: GoogleFonts.dmSans(
              fontSize: larsIsShort(context) ? 13 : (compact ? 15 : 18),
              fontWeight: FontWeight.w800,
              height: compact ? 1.0 : null,
              color: _systemStateColor(
                link.isVehicleLinked ? snapshot.systemStatus : null,
              ),
            ),
          ),
          SizedBox(height: compact ? 1 : 4),
          if (compact)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _factStack(
                    spread: false,
                    facts: [
                      _MiniFact(
                        'Calibration',
                        _calibration(snapshot),
                        labelWidth: 62,
                      ),
                      _MiniFact(
                        'Mode',
                        link.isVehicleLinked ? snapshot.modeLabel : '—',
                        labelWidth: 62,
                      ),
                      _MiniFact(
                        'Port',
                        link.selectedPort ?? '—',
                        labelWidth: 62,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _factStack(
                    spread: false,
                    facts: [
                      _MiniFact(
                        'Heartbeats',
                        '${link.heartbeatCount}',
                        labelWidth: 62,
                      ),
                      _MiniFact(
                        'Controller',
                        _controllerLabel(snapshot.baseMode),
                        labelWidth: 62,
                      ),
                      _MiniFact(
                        'Health',
                        faults.isEmpty ? '—' : faults.join(', '),
                        labelWidth: 62,
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _MiniFact('Calibration', _calibration(snapshot)),
                      _MiniFact(
                        'Mode',
                        link.isVehicleLinked ? snapshot.modeLabel : '—',
                      ),
                      _MiniFact('Port', link.selectedPort ?? '—'),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    children: [
                      _MiniFact('Heartbeats', '${link.heartbeatCount}'),
                      _MiniFact(
                        'Controller',
                        _controllerLabel(snapshot.baseMode),
                      ),
                      _MiniFact(
                        'Health',
                        faults.isEmpty ? '—' : faults.join(', '),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 2),
          if (named.isEmpty)
            Text(
              'Named values  —',
              style: GoogleFonts.dmSans(fontSize: 11, color: LarsColors.muted),
            )
          else
            Text(
              named
                  .map((entry) => '${entry.key}  ${entry.value}')
                  .join('   '),
              maxLines: larsIsCompact(context) ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: 11,
                height: larsIsCompact(context) ? 1.0 : null,
                color: LarsColors.ink,
              ),
            ),
        ],
      ),
    );
  }
}

class _ErrorLog extends StatelessWidget {
  const _ErrorLog({required this.messages});

  final List<ReceivedTextMessage> messages;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'SYSTEM ERROR LOG',
      expand: true,
      child: messages.isEmpty
          ? Text('—', style: GoogleFonts.dmSans(color: LarsColors.muted))
          : ListView.builder(
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final message = messages[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: larsIsCompact(context) ? 1 : 4,
                  ),
                  child: Text(
                    message.text,
                    style: GoogleFonts.dmSans(
                      fontSize: larsIsCompact(context) ? 11 : 12,
                      height: larsIsCompact(context) ? 1.05 : null,
                      fontWeight:
                          message.isFault ? FontWeight.w700 : FontWeight.w500,
                      color:
                          message.isFault ? LarsColors.danger : LarsColors.ink,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _BatteryDetails extends StatelessWidget {
  const _BatteryDetails({required this.snapshot, required this.onBack});

  final VehicleSnapshot snapshot;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Battery Diagnostics',
      expand: true,
      trailing: TextButton(onPressed: onBack, child: const Text('Back')),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fitted = (constraints.maxHeight - 6) / 2;
          final extent = fitted > 140 ? 140.0 : fitted;
          return GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
              mainAxisExtent: extent,
            ),
            itemCount: VehiclePage.batterySlots,
            itemBuilder: (context, id) {
              return _BatteryDetailCard(
                slot: id,
                reading: snapshot.batteries[id],
              );
            },
          );
        },
      ),
    );
  }
}

class _BatteryDetailCard extends StatelessWidget {
  const _BatteryDetailCard({required this.slot, required this.reading});

  final int slot;
  final BatteryReading? reading;

  @override
  Widget build(BuildContext context) {
    final pack = reading;
    final charging = _isCharging(pack?.currentA);
    final compact = larsIsCompact(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = compact || constraints.maxWidth >= 240;
        final labelWidth = twoColumns ? 68.0 : 78.0;
        final facts = [
          _MiniFact('Voltage', _volts(pack?.voltageV), labelWidth: labelWidth),
          _MiniFact('Current', _amps(pack?.currentA), labelWidth: labelWidth),
          _MiniFact(
            'Temperature',
            _temp(pack?.temperatureC),
            labelWidth: labelWidth,
          ),
          _MiniFact(
            'Charge',
            _percent(pack?.remainingPercent),
            labelWidth: labelWidth,
          ),
          _MiniFact('Mode', _chargeMode(pack?.currentA), labelWidth: labelWidth),
          _MiniFact('Cells', _cells(pack?.cellVolts), labelWidth: labelWidth),
          _MiniFact('Cycles', '—', labelWidth: labelWidth),
          _MiniFact('Health', '—', labelWidth: labelWidth),
          _MiniFact('Resistance', '—', labelWidth: labelWidth),
          _MiniFact('Time left', '—', labelWidth: labelWidth),
        ];
        return Container(
          padding: EdgeInsets.all(compact ? 6 : 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: charging ? Border.all(color: LarsColors.accent) : null,
            boxShadow: charging ? _chargingShadow : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Battery ${slot + 1}',
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w800,
                  color: LarsColors.ink,
                ),
              ),
              if (twoColumns)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, factConstraints) {
                      final spread = factConstraints.maxHeight <= 132;
                      return Row(
                        crossAxisAlignment: spread
                            ? CrossAxisAlignment.stretch
                            : CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _factStack(
                              spread: spread,
                              facts: facts.sublist(0, 5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _factStack(
                              spread: spread,
                              facts: facts.sublist(5),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                )
              else
                ...facts,
            ],
          ),
        );
      },
    );
  }
}

class _RestartDialog extends StatefulWidget {
  const _RestartDialog();

  @override
  State<_RestartDialog> createState() => _RestartDialogState();
}

class _RestartDialogState extends State<_RestartDialog> {
  final List<bool> _checks = [false, false, false, false];

  bool get _complete => _checks.every((checked) => checked);

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Operational area is clear of personnel and obstacles',
      'All personnel are at a safe distance',
      'Thrusters and hardware have been inspected',
      'I acknowledge active fault alerts may persist after restart',
    ];
    return AlertDialog(
      title: const Text('Confirm System Restart'),
      content: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Restarting asks the operator to reboot. Do not restart unless it is safe.',
          ),
          for (var i = 0; i < labels.length; i++)
            CheckboxListTile(
              value: _checks[i],
              onChanged: (value) {
                setState(() => _checks[i] = value ?? false);
              },
              title: Text(labels[i], style: const TextStyle(fontSize: 13)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
        ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _complete ? () => Navigator.pop(context, true) : null,
          child: const Text('Restart System'),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.child,
    this.trailing,
    this.expand = false,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  color: LarsColors.muted,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        SizedBox(height: larsIsShort(context) ? 1 : (larsIsCompact(context) ? 2 : 4)),
        if (expand) Expanded(child: child) else child,
      ],
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        8,
        larsIsShort(context) ? 2 : (larsIsCompact(context) ? 4 : 6),
        8,
        larsIsShort(context) ? 2 : (larsIsCompact(context) ? 4 : 6),
      ),
      decoration: BoxDecoration(
        color: LarsColors.card.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x66FFFFFF)),
      ),
      child: body,
    );
  }
}

Widget _factStack({required bool spread, required List<Widget> facts}) {
  return Column(
    mainAxisAlignment:
        spread ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
    children: [
      for (var index = 0; index < facts.length; index++) ...[
        if (!spread && index > 0) const SizedBox(height: 2),
        facts[index],
      ],
    ],
  );
}

class _MiniFact extends StatelessWidget {
  const _MiniFact(this.label, this.value, {this.labelWidth = 78});

  final String label;
  final String value;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: larsIsCompact(context) ? 0 : 1),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: 10,
                height: larsIsCompact(context) ? 1.0 : null,
                color: LarsColors.muted,
              ),
            ),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: GoogleFonts.dmSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: larsIsCompact(context) ? 1.0 : null,
                  color: LarsColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.live});

  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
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
    );
  }
}

String _volts(double? value) =>
    value == null ? '—' : '${value.toStringAsFixed(1)} V';

String _amps(double? value) =>
    value == null ? '—' : '${value.toStringAsFixed(1)} A';

String _percent(int? value) => value == null ? '—' : '$value%';

String _temp(double? value) =>
    value == null ? '—' : '${value.toStringAsFixed(0)} °C';

String _cells(List<double>? cells) {
  if (cells == null || cells.isEmpty) return '—';
  return cells.map((cell) => cell.toStringAsFixed(2)).join(' ');
}

bool _isCharging(double? currentA) => currentA != null && currentA < 0;

const _chargingShadow = [
  BoxShadow(
    color: Color(0xF24EFFAE),
    blurRadius: 18,
    spreadRadius: 3,
  ),
  BoxShadow(
    color: Color(0x994EFFAE),
    blurRadius: 6,
    spreadRadius: 1,
  ),
];

String _chargeMode(double? currentA) {
  if (currentA == null || currentA == 0) return '—';
  return _isCharging(currentA) ? 'CHARGING' : 'DISCHARGING';
}

String _calibration(VehicleSnapshot snapshot) {
  final named = snapshot.namedValues['calibration'];
  if (named != null) return named.toString();
  if (snapshot.systemStatus == null) return '—';
  if (snapshot.systemStatus == mavStateCalibrating) return 'CALIBRATION';
  return '—';
}

Color _systemStateColor(int? status) {
  if (status == mavStateActive) return LarsColors.live;
  if (status == mavStateCritical ||
      status == mavStateEmergency ||
      status == mavStateFlightTermination) {
    return LarsColors.danger;
  }
  return LarsColors.ink;
}

String _controllerLabel(int? baseMode) {
  if (baseMode == null) return '—';
  final armed = (baseMode & mavModeFlagSafetyArmed) != 0;
  return armed ? 'Controller Active' : 'Controller Inactive';
}
