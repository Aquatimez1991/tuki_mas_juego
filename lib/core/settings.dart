/// Cuánto se mueven los juegos. En [still] los cambios son instantáneos.
enum Motion { normal, soft, still }

/// Voz del dispositivo, con los mismos valores que usa Tuki Tuki.
class VoiceSettings {
  final String? name, locale;
  final double rate, pitch;
  const VoiceSettings({this.name, this.locale, this.rate = .5, this.pitch = 1});
  Map<String, dynamic> toJson() => {
    'name': name,
    'locale': locale,
    'rate': rate,
    'pitch': pitch,
  };
  factory VoiceSettings.fromJson(Map json) => VoiceSettings(
    name: json['name'] as String?,
    locale: json['locale'] as String?,
    rate: (json['rate'] as num).toDouble(),
    pitch: (json['pitch'] as num).toDouble(),
  );
}

class Settings {
  final Motion motion;
  final double volume;
  const Settings({this.motion = Motion.normal, this.volume = 1});
  Settings copyWith({Motion? motion, double? volume}) =>
      Settings(motion: motion ?? this.motion, volume: volume ?? this.volume);
  Map<String, dynamic> toJson() => {'motion': motion.name, 'volume': volume};
  factory Settings.fromJson(Map json) => Settings(
    motion: Motion.values.byName(json['motion'] as String),
    volume: (json['volume'] as num).toDouble().clamp(0, 1),
  );
}
