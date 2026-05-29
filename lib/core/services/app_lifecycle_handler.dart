import 'dart:async';
import 'package:flutter/material.dart';

abstract class AppLifecycleHandler {
  Stream<AppLifecycleState> get stateStream;

  AppLifecycleState get currentState;

  void initialize();
  void dispose();
}
