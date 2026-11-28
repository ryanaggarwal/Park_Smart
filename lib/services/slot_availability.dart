/// Keeps physical occupancy independent from booking state.
class SlotAvailability {
  static const sensorTimeout = Duration(seconds: 90);

  static Map<String, dynamic> decode(String id, dynamic raw, DateTime now) {
    final slot = <String, dynamic>{
      'id': id,
      'reservationAvailable': raw is bool
          ? raw
          : raw is Map && raw['available'] == true,
    };
    if (raw is Map) {
      if (raw['bookedUntil'] != null) {
        slot['bookedUntil'] = raw['bookedUntil'].toString();
      }
      if (raw.containsKey('sensor')) {
        slot['sensor'] = raw['sensor'];
      }
    }
    slot['available'] = isAvailable(slot, now);
    return slot;
  }

  /// A slot with no sensor entry retains the original booking-only behavior.
  /// A configured sensor that stops reporting is treated as unavailable.
  static String? sensorBlockReason(Map<String, dynamic> slot, DateTime now) {
    if (!slot.containsKey('sensor')) return null;
    final sensor = slot['sensor'];
    if (sensor is! Map || sensor['updatedAt'] is! num ||
        sensor['occupied'] is! bool) return 'Sensor offline';
    final age = now.millisecondsSinceEpoch - (sensor['updatedAt'] as num);
    if (age > sensorTimeout.inMilliseconds || age < -30000) {
      return 'Sensor offline';
    }
    return sensor['occupied'] == true ? 'Occupied' : null;
  }

  static bool isAvailable(Map<String, dynamic> slot, DateTime now) {
    if (sensorBlockReason(slot, now) != null) return false;
    final expiry = slot['bookedUntil'];
    if (expiry != null) {
      final end = DateTime.tryParse(expiry.toString());
      return end != null && !now.isBefore(end);
    }
    return slot['reservationAvailable'] == true;
  }
}
