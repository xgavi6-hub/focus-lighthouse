import 'dart:async';
import 'package:flutter/material.dart';
import 'package:focus_lighthouse/core/services/app_lifecycle_handler.dart';

class AppLifecycleHandlerImpl extends WidgetsBindingObserver
    implements AppLifecycleHandler {
  final StreamController<AppLifecycleState> _controller =
      StreamController<AppLifecycleState>.broadcast();

  AppLifecycleState _currentState = AppLifecycleState.resumed;

  @override
  Stream<AppLifecycleState> get stateStream => _controller.stream;

  @override
  AppLifecycleState get currentState => _currentState;

  @override
  void initialize() {
    _currentState = AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _currentState = state;
    _controller.add(state);
  }
}
