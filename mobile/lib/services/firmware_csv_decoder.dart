/// Current Phase 1 firmware emits raw 12-bit ADC CSV. No conversion to pressure
/// or mobile normalized loads is performed at this boundary.
class RawSensorPacket {
  const RawSensorPacket({
    required this.timestampMs,
    required this.sequence,
    required this.adc,
    required this.nearRailMask,
    required this.staticMask,
  });
  final int timestampMs;
  final int sequence;
  final List<int> adc;
  final int nearRailMask;
  final int staticMask;
}

class FirmwareCsvDecoder {
  static const zoneNames = [
    'heel_medial',
    'heel_lateral',
    'midfoot_lateral',
    'mth1',
    'mth2_3',
    'mth5',
    'big_toe',
    'toes_2_4',
  ];
  String _pending = '';
  bool _discarding = false;
  RawSensorPacket? _previous;
  int rejectedLines = 0;
  int missingPackets = 0;
  int acceptedPackets = 0;

  List<RawSensorPacket> addChunk(String chunk) {
    final packets = <RawSensorPacket>[];
    for (final code in chunk.codeUnits) {
      if (code == 10) {
        if (!_discarding) {
          final packet = _parse(_pending.trim());
          if (packet != null) packets.add(packet);
        }
        _pending = '';
        _discarding = false;
      } else if (!_discarding) {
        _pending += String.fromCharCode(code);
        if (_pending.length > 512) {
          _pending = '';
          _discarding = true;
          rejectedLines++;
        }
      }
    }
    return packets;
  }

  RawSensorPacket? _parse(String line) {
    if (line.isEmpty || line.startsWith('#')) return null;
    if (line ==
        'timestamp_ms,sequence,${zoneNames.join(',')},near_rail_mask,static_mask') {
      return null;
    }
    final fields = line.split(',');
    if (fields.length != 12) {
      rejectedLines++;
      return null;
    }
    final numbers = fields.map(int.tryParse).toList();
    if (numbers.any((v) => v == null)) {
      rejectedLines++;
      return null;
    }
    final values = numbers.cast<int>();
    if (values.take(2).any((v) => v < 0 || v > 0xffffffff) ||
        values.sublist(2, 10).any((v) => v < 0 || v > 4095) ||
        values.skip(10).any((v) => v < 0 || v > 255)) {
      rejectedLines++;
      return null;
    }
    final previous = _previous;
    if (previous != null) {
      final ds = (values[1] - previous.sequence) & 0xffffffff;
      final dt = (values[0] - previous.timestampMs) & 0xffffffff;
      if (ds == 0 || ds >= 0x80000000 || dt == 0 || dt >= 0x80000000) {
        rejectedLines++;
        return null;
      }
      missingPackets += ds - 1;
    }
    final packet = RawSensorPacket(
      timestampMs: values[0],
      sequence: values[1],
      adc: List.unmodifiable(values.sublist(2, 10)),
      nearRailMask: values[10],
      staticMask: values[11],
    );
    _previous = packet;
    acceptedPackets++;
    return packet;
  }
}
