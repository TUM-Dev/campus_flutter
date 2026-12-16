import 'dart:io';

import 'package:campus_flutter/base/extensions/base_64_decode_image_data.dart';
import 'package:campus_flutter/studentCardComponent/model/employee_card.dart';
import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/xml_decoder.dart';

/// The fixtures are tumCardEmployee responses with made-up people, recorded by
/// the tests of the webservice.
EmployeeCards decode(String scenario) => EmployeeCards.fromJson(
  tumXmlToJson(
    File('test/fixtures/employee_card_$scenario.xml').readAsStringSync(),
  ),
);

void main() {
  test('decodes an open-ended card with two organisations', () {
    final card = decode('two_orgs').cards.single;

    expect(card.status, EmployeeCardStatus.ok);
    expect(card.name, 'Erika Musterfrau');
    expect(card.tumId, 'ab12cde');
    expect(card.organisations, ['Lehrstuhl für A & B', 'TUM School']);
    expect(card.validUntil, isNull);
    expect(card.libraryCode, 'ab12cde@mytum.de');
    expect(base64DecodeImageData(card.image!).take(3), [0xFF, 0xD8, 0xFF]);
    expect(base64DecodeImageData(card.image!), hasLength(1200));
  });

  test('a fixed-term card with one organisation is valid on its last day', () {
    final card = decode('fixed').cards.single;

    expect(card.organisations, ['Lehrstuhl für A & B']);
    expect(
      card.validityAt(DateTime(2099, 8, 31, 18)),
      StudentCardValidity.current,
    );
    expect(card.validityAt(DateTime(2099, 9, 1)), StudentCardValidity.expired);
  });

  test('a missing photo comes without any personal data', () {
    final card = decode('no_photo').cards.single;

    expect(card.status, EmployeeCardStatus.noPhoto);
    expect(card.name, isNull);
    expect(card.image, isNull);
    expect(card.organisations, isEmpty);
  });

  test('no entitlement is an empty list', () {
    expect(decode('none').cards, isEmpty);
  });

  test('an unknown status is not an error', () {
    final card = EmployeeCard.fromJson({'status': 'suspended'});
    expect(card.status, EmployeeCardStatus.unknown);
  });

  test('a card without a photo cannot claim to be ok', () {
    expect(
      () => EmployeeCard.fromJson({'status': 'ok', 'name': 'Erika'}),
      throwsFormatException,
    );
  });

  test('survives serialisation', () {
    final card = decode('fixed').cards.single;
    final copy = EmployeeCard.fromJson(card.toJson());
    expect(copy.validUntil, card.validUntil);
    expect(copy.organisations, card.organisations);
  });
}
