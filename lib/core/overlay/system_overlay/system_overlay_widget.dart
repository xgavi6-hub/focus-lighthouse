import 'dart:async';
import 'dart:io' show Platform;

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/services/countdown_clock.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

class SystemOverlayApp extends StatefulWidget {
  /// Called when the countdown timer reaches zero (natural expiration).
  /// Should only dismiss the overlay — do NOT end the fortress session.
  final VoidCallback? onTap;

  /// Called when the user enters the correct exit password.
  /// Should end the fortress session AND dismiss the overlay.
  final VoidCallback? onPasswordExit;
  final Future<bool> Function(String input) verifyExitPassword;

  final int? durationMinutes;
  final Widget? sessionTimer;
  final DateTime? deadline;
  final int? frozenSeconds;

  const SystemOverlayApp({
    super.key,
    this.onTap,
    this.onPasswordExit,
    required this.verifyExitPassword,
    this.durationMinutes,
    this.sessionTimer,
    this.deadline,
    this.frozenSeconds,
  });

  @override
  State<SystemOverlayApp> createState() => _SystemOverlayAppState();
}

class _SystemOverlayAppState extends State<SystemOverlayApp> {
  late final _timer = CountdownClock(_tick);
  Timer? _exitTimer;
  int _remaining = 0;
  int _exitCountdown = 3;
  bool _exitButtonActive = false;

  // Windows exit state machine: LOCKED | EXIT_1 | EXIT_2 | EXIT_3
  String _exState = 'LOCKED';

  final _passwordController = TextEditingController();
  String _passwordError = '';
  bool _checking = false;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    if (widget.sessionTimer != null) return;
    if (widget.frozenSeconds != null) {
      _remaining = widget.frozenSeconds!;
      return;
    }
    final left = widget.deadline?.difference(clock.now()) ??
        Duration(minutes: widget.durationMinutes ?? 25);
    if (left <= Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tick(0);
      });
      return;
    }
    _timer.start(left);
    _remaining = _timer.remainingSeconds;
  }

  void _tick(int seconds) {
    if (!mounted) return;
    setState(() => _remaining = seconds);
    if (seconds != 0) return;
    if (Platform.isAndroid) {
      FlutterOverlayWindow.closeOverlay();
    } else {
      widget.onTap?.call();
    }
  }

  void _handleTap() {
    if (Platform.isAndroid) {
      FlutterOverlayWindow.shareData('return_to_app');
    } else {
      widget.onTap?.call();
    }
  }

  // ═══════════════════════ Windows exit state machine ═══════════════════════

  void _enterExitFlow() {
    _exState = 'EXIT_1';
    _startExitStep();
  }

  void _startExitStep() {
    _exitTimer?.cancel();
    _exitCountdown = 3;
    _exitButtonActive = false;
    if (mounted) setState(() {});

    _exitTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_exitCountdown <= 0) {
        if (!_exitButtonActive) {
          // Phase 2: button active, 3s grace
          _exitButtonActive = true;
          _exitCountdown = 3;
          if (mounted) setState(() {});
          return;
        } else {
          // Phase 2 expired → back to locked
          t.cancel();
          _resetToLocked();
          return;
        }
      }
      _exitCountdown--;
      if (mounted) setState(() {});
    });
  }

  void _advanceExit() {
    _exitTimer?.cancel();
    switch (_exState) {
      case 'EXIT_1': _exState = 'EXIT_2'; _startExitStep();
      case 'EXIT_2': _exState = 'EXIT_3'; _passwordError = ''; _passwordController.clear(); if (mounted) setState(() {});
      default: break;
    }
  }

  void _resetToLocked() {
    _attempt++;
    _checking = false;
    _exitTimer?.cancel();
    _exState = 'LOCKED';
    _passwordError = '';
    _passwordController.clear();
    if (mounted) setState(() {});
  }

  Future<void> _verifyPassword() async {
    if (_checking || _exState != 'EXIT_3') return;
    final attempt = ++_attempt;
    final input = _passwordController.text;
    _passwordController.clear();
    setState(() => _checking = true);
    try {
      final ok = await widget.verifyExitPassword(input);
      if (!mounted || attempt != _attempt) return;
      if (ok) {
        widget.onPasswordExit?.call();
      } else {
        _passwordError = '密码错误';
      }
    } catch (_) {
      _passwordError = '无法验证密码，请重试';
    } finally {
      if (mounted && attempt == _attempt) setState(() => _checking = false);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _exitTimer?.cancel();
    _passwordController.dispose();
    super.dispose();
  }

  // ═══════════════════════ Android overlay ═══════════════════════

  Widget _buildAndroidOverlay() {
    final min = _remaining ~/ 60;
    final sec = _remaining % 60;
    return Material(color: Colors.transparent, child: GestureDetector(onTap: _handleTap, child: Container(
      margin: const EdgeInsets.only(top: 80),
      decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white12)),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.light_mode, color: Colors.amber.shade300, size: 28), const SizedBox(height: 8),
        Text('${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}',
          style: const TextStyle(fontFamily: 'monospace', fontSize: 36, fontWeight: FontWeight.w200, color: Colors.white, letterSpacing: 3)),
        const SizedBox(height: 4), const Text('Focus Session', style: TextStyle(fontSize: 13, color: Colors.white70)),
        const SizedBox(height: 8), const Text('Tap to return', style: TextStyle(fontSize: 10, color: Colors.white30)),
      ]),
    )));
  }

  // ═══════════════════════ Windows full-screen lock ═══════════════════════

  Widget _buildWindowsLock() {
    final min = _remaining ~/ 60;
    final sec = _remaining % 60;

    return Material(
      child: Container(
        decoration: const BoxDecoration(image: DecorationImage(image: AssetImage('focus.png'), fit: BoxFit.cover)),
        child: Container(color: const Color(0x4D0A0E14), child: SafeArea(child: Center(child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // ── Countdown ──
            if (widget.sessionTimer != null)
              IgnorePointer(ignoring: _exState != 'LOCKED', child: widget.sessionTimer)
            else ...[
              Text('${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 64, fontWeight: FontWeight.w100, color: Colors.white, letterSpacing: 6)),
              const SizedBox(height: 8),
              Text(widget.frozenSeconds == null ? '专注中' : '已暂停', style: const TextStyle(fontSize: 16, color: Colors.white60, letterSpacing: 2)),
            ],

            const SizedBox(height: 48),

            // ══════════ LOCKED ══════════
            if (_exState == 'LOCKED')
              SizedBox(width: 200, child: ElevatedButton.icon(
                onPressed: _enterExitFlow,
                icon: const Icon(Icons.exit_to_app),
                label: const Text('结束专注'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent.withValues(alpha: 0.8), foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              )),

            // ══════════ EXIT_1 ══════════
            if (_exState == 'EXIT_1') ...[
              const Text('你确定要退出专注吗？', style: TextStyle(fontSize: 20, color: Colors.white)),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(width: 120, child: OutlinedButton(
                  onPressed: _resetToLocked,
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white30)),
                  child: const Text('继续专注'),
                )),
                const SizedBox(width: 16),
                SizedBox(width: 120, child: ElevatedButton(
                  onPressed: _exitButtonActive ? _advanceExit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _exitButtonActive ? Colors.redAccent.withValues(alpha: 0.8) : Colors.grey.shade800,
                    foregroundColor: _exitButtonActive ? Colors.white : Colors.white30,
                  ),
                  child: Text(_exitButtonActive ? '确认退出' : '确认退出 ($_exitCountdown)'),
                )),
              ]),
            ],

            // ══════════ EXIT_2 ══════════
            if (_exState == 'EXIT_2') ...[
              const Text('退出后，本次专注时间不会计入统计', style: TextStyle(fontSize: 18, color: Colors.white70)),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(width: 120, child: OutlinedButton(
                  onPressed: _resetToLocked,
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white30)),
                  child: const Text('返回专注'),
                )),
                const SizedBox(width: 16),
                SizedBox(width: 120, child: ElevatedButton(
                  onPressed: _exitButtonActive ? _advanceExit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _exitButtonActive ? Colors.redAccent.withValues(alpha: 0.8) : Colors.grey.shade800,
                    foregroundColor: _exitButtonActive ? Colors.white : Colors.white30,
                  ),
                  child: Text(_exitButtonActive ? '仍然退出' : '仍然退出 ($_exitCountdown)'),
                )),
              ]),
            ],

            // ══════════ EXIT_3 password ══════════
            if (_exState == 'EXIT_3') ...[
              const Text('请输入退出密码', style: TextStyle(fontSize: 18, color: Colors.white)),
              const SizedBox(height: 16),
              SizedBox(width: 200, child: TextField(
                controller: _passwordController, enabled: !_checking, obscureText: true, maxLength: 4,
                textAlign: TextAlign.center, keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white, fontSize: 28, letterSpacing: 12),
                decoration: InputDecoration(
                  hintText: '密码', hintStyle: const TextStyle(color: Colors.white30), counterText: '',
                  errorText: _passwordError.isNotEmpty ? _passwordError : null,
                  errorStyle: const TextStyle(color: Colors.redAccent),
                  filled: true, fillColor: Colors.white10,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white54)),
                ),
                onSubmitted: (_) => _verifyPassword(),
              )),
              const SizedBox(height: 12),
              SizedBox(width: 200, child: ElevatedButton(
                onPressed: _checking ? null : _verifyPassword,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent.withValues(alpha: 0.8), foregroundColor: Colors.white),
                child: const Text('确认'),
              )),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _resetToLocked,
                child: const Text('返回专注', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ]),
        )))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.windows) {
      return PopScope(canPop: false, child: _buildWindowsLock());
    }
    return _buildAndroidOverlay();
  }
}
