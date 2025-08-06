import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

class PerformanceMonitor {
  static final PerformanceMonitor _instance = PerformanceMonitor._internal();
  factory PerformanceMonitor() => _instance;
  PerformanceMonitor._internal();

  final Map<String, DateTime> _startTimes = {};
  final Map<String, List<Duration>> _measurements = {};

  /// Start measuring performance for a given operation
  void startMeasuring(String operationName) {
    if (kDebugMode) {
      _startTimes[operationName] = DateTime.now();
      developer.log('🚀 Starting: $operationName');
    }
  }

  /// Stop measuring and log the performance
  void stopMeasuring(String operationName) {
    if (kDebugMode && _startTimes.containsKey(operationName)) {
      final duration = DateTime.now().difference(_startTimes[operationName]!);
      
      // Store measurement
      _measurements[operationName] ??= [];
      _measurements[operationName]!.add(duration);
      
      // Log performance
      developer.log('⏱️ Completed: $operationName in ${duration.inMilliseconds}ms');
      
      // Warn about slow operations
      if (duration.inMilliseconds > 100) {
        developer.log('⚠️ Slow operation detected: $operationName took ${duration.inMilliseconds}ms');
      }
      
      _startTimes.remove(operationName);
    }
  }

  /// Measure frame rendering performance
  void measureFramePerformance() {
    if (kDebugMode) {
      SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
        for (final timing in timings) {
          final buildDuration = timing.buildDuration;
          final rasterDuration = timing.rasterDuration;
          
          if (buildDuration.inMilliseconds > 16 || rasterDuration.inMilliseconds > 16) {
            developer.log('🖼️ Frame performance issue - Build: ${buildDuration.inMilliseconds}ms, Raster: ${rasterDuration.inMilliseconds}ms');
          }
        }
      });
    }
  }

  /// Get performance statistics for an operation
  Map<String, dynamic> getStats(String operationName) {
    if (!_measurements.containsKey(operationName)) {
      return {'error': 'No measurements found for $operationName'};
    }

    final measurements = _measurements[operationName]!;
    final totalMs = measurements.fold<int>(0, (sum, duration) => sum + duration.inMilliseconds);
    final avgMs = totalMs / measurements.length;
    final maxMs = measurements.map((d) => d.inMilliseconds).reduce((a, b) => a > b ? a : b);
    final minMs = measurements.map((d) => d.inMilliseconds).reduce((a, b) => a < b ? a : b);

    return {
      'operation': operationName,
      'count': measurements.length,
      'averageMs': avgMs.round(),
      'maxMs': maxMs,
      'minMs': minMs,
      'totalMs': totalMs,
    };
  }

  /// Log memory usage (Android specific)
  void logMemoryUsage(String context) {
    if (kDebugMode) {
      developer.log('💾 Memory check at $context');
      // Note: More detailed memory profiling would require platform-specific implementation
    }
  }

  /// Clear all measurements
  void clearMeasurements() {
    _measurements.clear();
    _startTimes.clear();
  }
}

/// Extension to make performance monitoring easier to use
extension PerformanceExtension on Object {
  T measurePerformance<T>(String operationName, T Function() operation) {
    final monitor = PerformanceMonitor();
    monitor.startMeasuring(operationName);
    try {
      return operation();
    } finally {
      monitor.stopMeasuring(operationName);
    }
  }

  Future<T> measureAsyncPerformance<T>(String operationName, Future<T> Function() operation) async {
    final monitor = PerformanceMonitor();
    monitor.startMeasuring(operationName);
    try {
      return await operation();
    } finally {
      monitor.stopMeasuring(operationName);
    }
  }
}