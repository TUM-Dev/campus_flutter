import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/xml_decoder.dart';

void main() {
  // TUMonline sends the last day as a plain date.
  StudentCard card() => StudentCards.fromJson(
    tumXmlToJson('''
<cards>
  <card>
    <obfuscated_id>S*1</obfuscated_id>
    <name>Max Mustermann</name>
    <geburtsdatum>2000-01-15</geburtsdatum>
    <matrikelnummer>00000000</matrikelnummer>
    <chip_id_prime>0000</chip_id_prime>
    <semester>26W</semester>
    <gueltig_ab>2026-10-01</gueltig_ab>
    <gueltig_bis>2027-03-31</gueltig_bis>
    <foto>AA==</foto>
  </card>
</cards>
'''),
  ).studentCards.single;

  test('a card is still valid during its last day', () {
    expect(
      card().validityAt(DateTime(2027, 3, 31, 18)),
      StudentCardValidity.current,
    );
    expect(
      card().validityAt(DateTime(2027, 4, 1)),
      StudentCardValidity.expired,
    );
  });

  test('re-reading a serialised card keeps the same end', () {
    expect(
      StudentCard.fromJson({
        ...card().toJson(),
        'studium': <Map<String, dynamic>>[],
      }).validUntil,
      card().validUntil,
    );
  });
}
