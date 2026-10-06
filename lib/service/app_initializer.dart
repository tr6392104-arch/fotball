import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../ads/multi_ads.dart';
import '../const.dart';

class StartupException implements Exception {
  final String message;
  const StartupException(this.message);
}

/// Fetch configuration before starting the app. Dependencies are injectable so
/// startup failures and ad initialization can be tested without native SDKs.
Future<void> initializeApp({
  http.Client? client,
  Future<void> Function(String configuration)? initializeAds,
}) async {
  final connection = client ?? http.Client();
  try {
    final response = await connection
        .get(Uri.parse(Constants.jsonConfigUrl))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw const StartupException('You are offline. Please try again.');
    }
    final configuration = utf8.decode(response.bodyBytes);
    final data = jsonDecode(configuration);
    if (data is! Map<String, dynamic> || data['ads'] is! Map) {
      throw const FormatException('Missing ads configuration');
    }
    if (initializeAds != null) {
      await initializeAds(configuration).timeout(const Duration(seconds: 35));
    } else {
      final ads = MultiAds(configuration);
      // Native ad SDKs support Android and iOS only.
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        await (() async {
          await ads.init();
          await ads.loadAds();
        })().timeout(const Duration(seconds: 35));
      }
      gAds = ads;
      adsInitialized = true;
    }
    isInterShowed = false;
  } on StartupException {
    rethrow;
  } catch (error) {
    debugPrint('Error initializing app: ${error.runtimeType}');
    throw const StartupException(
      'Failed to load configuration. Please check your internet connection.',
    );
  } finally {
    if (client == null) connection.close();
  }
}
