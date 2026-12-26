import 'package:flutter_test/flutter_test.dart';
import 'package:tuki_mas_juegos/core/picto.dart';
import 'package:tuki_mas_juegos/core/settings.dart';
import 'package:tuki_mas_juegos/core/voice.dart';
import 'fakes.dart';

void main() {
  late FakeVoice speech;
  late Voice voice;
  setUp(() => voice = Voice(speech = FakeVoice()));
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('dice las palabras en orden, con su grabación si la tienen', () async {
    await voice.say(const [Picto('Abrir', recording: 'a/1.m4a'), Picto('Pez')]);
    await settle();
    expect(speech.spoken, ['▶ 1.m4a', 'Pez']);
  });
  test('una petición nueva corta la anterior y lo que faltaba', () async {
    speech.manual = true;
    await voice.say(const [Picto('Abrir'), Picto('Pez')]);
    await voice.say(const [Picto('Parar')]);
    speech.pending.first.complete();
    await settle();
    expect(speech.spoken, ['Abrir', 'Parar']);
  });
  test('muchos toques seguidos solo dicen el último', () async {
    await Future.wait([
      for (var i = 0; i < 5; i++) voice.say([Picto('$i')]),
    ]);
    await settle();
    expect(speech.spoken, ['4']);
  });
  test('una grabación dañada se dice con la voz del dispositivo', () async {
    speech.brokenFiles = true;
    await voice.say(const [Picto('Más', recording: 'x.m4a')]);
    await settle();
    expect(speech.spoken, ['Más']);
  });
  test('sin voz en español lo indica, y las grabaciones suenan', () async {
    speech.noSpanish = true;
    await voice.configure(const VoiceSettings(), 1);
    expect(voice.available.value, isFalse);
    await voice.say(const [Picto('Más', recording: 'x.m4a'), Picto('Pez')]);
    await settle();
    expect(speech.spoken, ['▶ x.m4a']);
  });
  test('la voz instalada más tarde se usa sin reiniciar', () async {
    speech.noSpanish = true;
    await voice.configure(const VoiceSettings(rate: .3), .5);
    await voice.say(const [Picto('Pez')]);
    await settle();
    speech.noSpanish = false;
    await voice.say(const [Picto('Pan')]);
    await settle();
    expect(speech.spoken, ['Pan']);
    expect(speech.configured.single.$1.rate, .3);
    expect(speech.configured.single.$2, .5);
    expect(voice.available.value, isTrue);
  });
  test('si Android reinicia la voz, no se pierde ninguna palabra', () async {
    await voice.configure(const VoiceSettings(rate: .3), .5);
    speech.disconnected = true;
    await voice.say(const [Picto('Cosechar'), Picto('Maíz')]);
    await settle();
    expect(speech.spoken, ['Cosechar', 'Maíz']);
    // Vuelve con los ajustes del niño y sin avisar de que falta la voz.
    expect(speech.configured, hasLength(2));
    expect(speech.configured.last.$1.rate, .3);
    expect(speech.configured.last.$2, .5);
    expect(voice.available.value, isTrue);
  });
  test('un fallo pasajero de la voz no deja el aviso para siempre', () async {
    speech.brokenSpeech = true;
    await voice.say(const [Picto('Pez')]);
    await settle();
    expect(voice.available.value, isFalse);
    speech.brokenSpeech = false;
    await voice.say(const [Picto('Pez')]);
    await settle();
    expect(voice.available.value, isTrue);
  });
}
