import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../backup_providers.dart';

/// Full-screen Liquid Glass App Lock gate displayed whenever App Lock is active.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  final TextEditingController _pinCtrl = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _attemptUnlock() async {
    if (_pinCtrl.text.trim().isEmpty) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final ok =
          await ref.read(appLockServiceProvider).verifyUnlock(_pinCtrl.text);
      if (!mounted) return;
      if (ok) {
        _pinCtrl.clear();
        ref.read(appLockEngagedProvider.notifier).unlock();
      } else {
        setState(() => _error = 'Incorrect PIN or password.');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockEngagedProvider);
    if (!locked) return widget.child;

    final theme = context.lifeOs;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => Material(
                  color: theme.background,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: LiquidGlassSurface(
                          variant: LiquidGlassVariant.overlay,
                          borderRadius: LifeOsRadii.mainCardRadius,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Center(child: LifeOsLogoMark(size: 48)),
                              const SizedBox(height: 16),
                              Text(
                                'Life OS Locked',
                                textAlign: TextAlign.center,
                                style: LifeOsTypography.sectionTitle
                                    .copyWith(color: theme.textPrimary),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Enter your App Lock PIN or password to resume.',
                                textAlign: TextAlign.center,
                                style: LifeOsTypography.secondary
                                    .copyWith(color: theme.textSecondary),
                              ),
                              const SizedBox(height: 16),
                              TextField(
                                controller: _pinCtrl,
                                obscureText: true,
                                autofocus: true,
                                onSubmitted: (_) => _attemptUnlock(),
                                decoration: const InputDecoration(
                                  hintText: 'PIN or password',
                                ),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _error!,
                                  style: LifeOsTypography.caption
                                      .copyWith(color: theme.red),
                                ),
                              ],
                              const SizedBox(height: 16),
                              LifeOsPrimaryButton(
                                label: _checking ? 'Verifying…' : 'Unlock',
                                icon: LucideIcons.unlock,
                                expanded: true,
                                onPressed: _checking ? null : _attemptUnlock,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
