// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'employee_card.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EmployeeCard _$EmployeeCardFromJson(Map<String, dynamic> json) => EmployeeCard(
  status: $enumDecode(
    _$EmployeeCardStatusEnumMap,
    json['status'],
    unknownValue: EmployeeCardStatus.unknown,
  ),
  name: json['name'] as String?,
  tumId: json['tum_kennung'] as String?,
  organisations:
      (json['einrichtung'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  validUntil: EmployeeCard._parseEnd(json['gueltig_bis'] as String?),
  libraryCode: json['bibliothekskennung'] as String?,
  image: json['foto'] as String?,
);

Map<String, dynamic> _$EmployeeCardToJson(EmployeeCard instance) =>
    <String, dynamic>{
      'status': _$EmployeeCardStatusEnumMap[instance.status]!,
      'name': instance.name,
      'tum_kennung': instance.tumId,
      'einrichtung': instance.organisations,
      'gueltig_bis': instance.validUntil?.toIso8601String(),
      'bibliothekskennung': instance.libraryCode,
      'foto': instance.image,
    };

const _$EmployeeCardStatusEnumMap = {
  EmployeeCardStatus.ok: 'ok',
  EmployeeCardStatus.noPhoto: 'no_photo',
  EmployeeCardStatus.unknown: 'unknown',
};

EmployeeCards _$EmployeeCardsFromJson(Map<String, dynamic> json) =>
    EmployeeCards(
      cards:
          (json['card'] as List<dynamic>?)
              ?.map((e) => EmployeeCard.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$EmployeeCardsToJson(EmployeeCards instance) =>
    <String, dynamic>{'card': instance.cards};
