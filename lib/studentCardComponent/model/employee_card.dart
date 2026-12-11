import 'package:campus_flutter/studentCardComponent/model/student_card.dart';
import 'package:json_annotation/json_annotation.dart';

part 'employee_card.g.dart';

enum EmployeeCardStatus {
  ok,
  @JsonValue("no_photo")
  noPhoto,

  /// A status added to TUMonline after this app version. No card is shown.
  unknown,
}

/// The digital staff ID. All fields except [status] are only sent for
/// [EmployeeCardStatus.ok].
@JsonSerializable()
class EmployeeCard {
  @JsonKey(unknownEnumValue: EmployeeCardStatus.unknown)
  final EmployeeCardStatus status;

  final String? name;

  @JsonKey(name: "tum_kennung")
  final String? tumId;

  @JsonKey(name: "einrichtung", defaultValue: [])
  final List<String> organisations;

  /// End of the last day of employment, `null` if it is open-ended.
  @JsonKey(name: "gueltig_bis", fromJson: _parseEnd)
  final DateTime? validUntil;

  @JsonKey(name: "bibliothekskennung")
  final String? libraryCode;

  @JsonKey(name: "foto")
  final String? image;

  EmployeeCard({
    required this.status,
    this.name,
    this.tumId,
    this.organisations = const [],
    this.validUntil,
    this.libraryCode,
    this.image,
  });

  static DateTime? _parseEnd(String? value) =>
      value == null ? null : parseLastValidDay(value);

  StudentCardValidity validityAt(DateTime now) {
    final end = validUntil;
    if (end != null && now.isAfter(end)) return StudentCardValidity.expired;
    return StudentCardValidity.current;
  }

  factory EmployeeCard.fromJson(Map<String, dynamic> json) {
    final card = _$EmployeeCardFromJson(json);
    if (card.status == EmployeeCardStatus.ok &&
        (card.name == null || card.image == null)) {
      throw const FormatException("Staff card without name or photo");
    }
    return card;
  }

  Map<String, dynamic> toJson() => _$EmployeeCardToJson(this);
}

@JsonSerializable()
class EmployeeCards {
  /// Empty if the user is not entitled to a staff card.
  @JsonKey(name: "card", defaultValue: [])
  final List<EmployeeCard> cards;

  EmployeeCards({required this.cards});

  factory EmployeeCards.fromJson(Map<String, dynamic> json) =>
      _$EmployeeCardsFromJson(json);

  Map<String, dynamic> toJson() => _$EmployeeCardsToJson(this);
}
