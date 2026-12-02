import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/services/zugang.dart';

void main() {
  test('eigene KI nur mit Schlüssel zum gewählten Anbieter', () {
    expect(Zugang().eigeneKi, isFalse);
    expect(Zugang({'groq': 'x'}).eigeneKi, isTrue);
    expect(Zugang({'ki_anbieter': 'anthropic', 'groq': 'x'}).eigeneKi, isFalse);
    expect(Zugang({'ki_anbieter': 'anthropic', 'ki_schluessel_anthropic': 'y'}).eigeneKi, isTrue);
    expect(Zugang({'ki_anbieter': 'eigen', 'ki_adresse': 'https://ki.example'}).eigeneKi, isTrue);
  });
}
