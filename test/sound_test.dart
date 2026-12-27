import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/sound.dart';
import 'package:tuki_mas_juegos/core/voice.dart';
import 'fakes.dart';

void main() {
  late FakeVoice speech;
  late Voice voice;
  late FakeSound player;
  late Sound sound;
  late List<double?> heard;
  final wav = Uint8List(4);
  setUp(() {
    voice = Voice(speech = FakeVoice());
    sound = Sound(player = FakeSound(), voice);
    heard = [];
  });
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('espera a que la voz termine, aunque se pida antes', () async {
    speech.manual = true;
    // Así llega desde un juego: primero la música y después la palabra.
    unawaited(sound.play(wav, 1, heard.add));
    unawaited(voice.say(const [Picto('Otro'), Picto('Flauta')]));
    await settle();
    speech.pending.last.complete();
    await settle();
    expect(speech.spoken, ['Otro', 'Flauta']);
    expect(player.log, ['calla']);
    expect(heard, isEmpty);
    speech.pending.last.complete();
    await settle();
    expect(player.log, ['calla', 'listo', 'suena']);
    expect(heard, [0]);
    player.at!(1.5);
    expect(heard, [0, 1.5]);
  });

  test('una voz que no avisa no la deja esperando para siempre', () {
    // Seis segundos como mucho.
    return TestAsyncUtils.guard(() async {
      speech.manual = true;
      unawaited(voice.say(const [Picto('Música')]));
      final watch = Stopwatch()..start();
      await voice.quiet;
      expect(watch.elapsed.inSeconds, inInclusiveRange(5, 7));
    });
  });

  test('callarla corta al momento y avisa una vez', () async {
    await sound.play(wav, 1, heard.add);
    unawaited(sound.stop());
    expect(heard, [0, null]);
    await settle();
    expect(player.log.last, 'calla');
    player.at?.call(2);
    unawaited(sound.stop());
    expect(heard, [0, null]);
  });

  test('si se calla mientras se prepara, no llega a sonar', () async {
    player.wait = Completer();
    unawaited(sound.play(wav, 1, heard.add));
    await settle();
    expect(player.log, ['calla', 'listo']);
    unawaited(sound.stop());
    player.wait!.complete();
    await settle();
    expect(player.log, ['calla', 'listo', 'calla']);
    expect(heard, [null]);
  });

  test('una música nueva sustituye a la anterior', () async {
    final before = <double?>[];
    unawaited(sound.play(wav, 1, before.add));
    unawaited(sound.play(wav, 1, heard.add));
    await settle();
    expect(before, isEmpty);
    expect(heard, [0]);
    expect(player.log.where((l) => l == 'suena'), hasLength(1));
  });

  test('sin volumen o si falla, avisa igual y no suena', () async {
    await sound.play(wav, 0, heard.add);
    expect(heard, [0]);
    expect(player.log, ['calla']);
    player.broken = true;
    await sound.play(wav, 1, heard.add);
    expect(heard, [0, 0]);
    expect(player.log, isNot(contains('suena')));
  });

  test('los ajustes de antes no tenían música: suena', () {
    final old = Settings.fromJson({'motion': 'soft', 'volume': .5});
    expect((old.music, old.motion), (true, Motion.soft));
    final off = Settings.fromJson(old.copyWith(music: false).toJson());
    expect((off.music, off.volume), (false, .5));
  });
}
