/// Estimates remaining cloud sync time using an exponential moving average (EMA)
/// over wall-clock image transfer batches (which account for parallel 3-slot watch batches).
class SyncEtaEstimator {
  static const double _alpha = 0.35;
  static const double _minSecondsPerImage = 0.05;
  static const double _maxSecondsPerImage = 60.0;
  static const double _secondsPerRecordOverhead = 0.015;
  static const int _maxEstimateSeconds = 36000;

  double? _smoothedSecondsPerImage;
  int _completedBatches = 0;

  double? get smoothedSecondsPerImage => _smoothedSecondsPerImage;
  int get completedBatches => _completedBatches;

  void reset() {
    _smoothedSecondsPerImage = null;
    _completedBatches = 0;
  }

  void recordBatch({
    required int itemCount,
    required Duration elapsed,
  }) {
    if (itemCount <= 0) return;

    final double elapsedSeconds = elapsed.inMilliseconds / 1000.0;
    final double effectivePerItem =
        (elapsedSeconds / itemCount).clamp(_minSecondsPerImage, _maxSecondsPerImage);

    if (_smoothedSecondsPerImage == null) {
      _smoothedSecondsPerImage = effectivePerItem;
    } else {
      _smoothedSecondsPerImage =
          (_alpha * effectivePerItem) + ((1.0 - _alpha) * _smoothedSecondsPerImage!);
    }
    _completedBatches++;
  }

  /// Returns an estimated remaining duration, or `null` when throughput has not
  /// yet been sampled for pending image transfers.
  Duration? estimateRemaining({
    required int remainingImages,
    required int remainingRecords,
  }) {
    final int safeImages = remainingImages < 0 ? 0 : remainingImages;
    final int safeRecords = remainingRecords < 0 ? 0 : remainingRecords;

    if (safeImages == 0 && safeRecords == 0) {
      return Duration.zero;
    }

    if (safeImages > 0) {
      if (_smoothedSecondsPerImage == null) {
        return null;
      }
      final double totalSeconds =
          (safeImages * _smoothedSecondsPerImage!) + (safeRecords * _secondsPerRecordOverhead);
      final int roundedSeconds = totalSeconds.ceil().clamp(1, _maxEstimateSeconds);
      return Duration(seconds: roundedSeconds);
    }

    // Only JSON records remain (fast batch queries/upserts)
    final int recordSeconds = (safeRecords * _secondsPerRecordOverhead).ceil().clamp(1, 30);
    return Duration(seconds: recordSeconds);
  }

  /// Quantizes a [Duration] into clean display buckets to avoid jittery countdowns.
  static ({int value, String unit})? quantizeRemaining(Duration? eta) {
    if (eta == null) return null;
    final int totalSeconds = eta.inSeconds;
    if (totalSeconds <= 0) {
      return (value: 0, unit: 'almost_done');
    }
    if (totalSeconds < 15) {
      return (value: 15, unit: 'less_than_15s');
    }
    if (totalSeconds < 60) {
      final int bucketed = ((totalSeconds + 4) ~/ 5) * 5;
      if (bucketed >= 60) {
        return (value: 1, unit: 'minutes');
      }
      return (value: bucketed, unit: 'seconds');
    }
    final int totalMinutes = (totalSeconds / 60.0).ceil();
    if (totalMinutes < 60) {
      return (value: totalMinutes, unit: 'minutes');
    }
    return (value: totalMinutes, unit: 'hours_minutes');
  }
}
