import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/services/slot_availability.dart';

void main() {
  final now = DateTime.utc(2026, 11, 29, 12);
  Map<String, dynamic> sensor(bool occupied, {int secondsAgo = 0}) => {
    'occupied': occupied,
    'updatedAt': now.subtract(Duration(seconds: secondsAgo)).millisecondsSinceEpoch,
  };

  test('supports legacy boolean slots', () {
    expect(SlotAvailability.decode('a', true, now)['available'], isTrue);
    expect(SlotAvailability.decode('b', false, now)['available'], isFalse);
  });

  test('physical occupancy blocks an otherwise available slot', () {
    final raw = {'available': true, 'sensor': sensor(true)};
    expect(SlotAvailability.decode('a', raw, now)['available'], isFalse);
    raw['sensor'] = sensor(false);
    expect(SlotAvailability.decode('a', raw, now)['available'], isTrue);
  });

  test('empty sensor does not cancel active reservation', () {
    final raw = {
      'available': false,
      'bookedUntil': now.add(const Duration(minutes: 30)).toIso8601String(),
      'sensor': sensor(false),
    };
    expect(SlotAvailability.decode('a', raw, now)['available'], isFalse);
  });

  test('expired reservation cannot override physical occupancy', () {
    final raw = {
      'available': false,
      'bookedUntil': now.subtract(const Duration(minutes: 1)).toIso8601String(),
      'sensor': sensor(true),
    };
    expect(SlotAvailability.decode('a', raw, now)['available'], isFalse);
    raw['sensor'] = sensor(false);
    expect(SlotAvailability.decode('a', raw, now)['available'], isTrue);
  });

  test('stale and malformed sensor readings fail closed', () {
    for (final reading in [sensor(false, secondsAgo: 91), {'occupied': false}]) {
      final raw = {'available': true, 'sensor': reading};
      expect(SlotAvailability.decode('a', raw, now)['available'], isFalse);
    }
  });
}
