// main.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:screen_protector/screen_protector.dart';
import 'package:flutter/services.dart';
final FlutterSecureStorage secureStorage = const FlutterSecureStorage();
final LocalAuthentication localAuth = LocalAuthentication();
