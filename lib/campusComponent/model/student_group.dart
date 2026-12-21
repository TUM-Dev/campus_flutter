import 'package:campus_flutter/base/networking/apis/tumdev/campus_backend.pb.dart';
import 'package:fixnum/fixnum.dart';
import 'package:html/parser.dart';

enum StudentGroupKind { club, council }

class StudentGroup {
  const StudentGroup({
    required this.kind,
    required this.name,
    this.description = '',
    this.linkUrl = '',
    this.coverUrl = '',
    this.clubId,
    this.linkedSourceIds = const [],
    this.collectionTitles = const [],
  });

  factory StudentGroup.fromClub(
    StudentClub club, {
    String collectionTitle = '',
  }) => StudentGroup(
    kind: StudentGroupKind.club,
    name: club.name,
    description: club.description,
    linkUrl: club.linkUrl,
    coverUrl: club.coverUrl,
    clubId: club.hasClubId() && club.clubId != Int64.ZERO ? club.clubId : null,
    linkedSourceIds: List.unmodifiable(club.linkedSourceIds),
    collectionTitles: collectionTitle.trim().isEmpty
        ? const []
        : List.unmodifiable([collectionTitle.trim()]),
  );

  factory StudentGroup.fromCouncil(
    StudentCouncil council, {
    String collectionTitle = '',
  }) => StudentGroup(
    kind: StudentGroupKind.council,
    name: council.name,
    description: council.description,
    linkUrl: council.linkUrl,
    coverUrl: council.coverUrl,
    clubId: council.hasClubId() && council.clubId != Int64.ZERO
        ? council.clubId
        : null,
    linkedSourceIds: List.unmodifiable(council.linkedSourceIds),
    collectionTitles: collectionTitle.trim().isEmpty
        ? const []
        : List.unmodifiable([collectionTitle.trim()]),
  );

  final StudentGroupKind kind;
  final String name;
  final String description;
  final String linkUrl;
  final String coverUrl;
  final Int64? clubId;
  final List<String> linkedSourceIds;
  final List<String> collectionTitles;

  String get parsedName => (parseFragment(name).text ?? name).trim();

  String get parsedDescription => (parseFragment(description).text ?? description).trim();

  bool get hasClubId => clubId != null && clubId != Int64.ZERO;

  StudentGroup mergeWith(StudentGroup other) {
    final titles = <String>{
      ...collectionTitles,
      ...other.collectionTitles,
    }.toList(growable: false);
    final sources = <String>{
      ...linkedSourceIds,
      ...other.linkedSourceIds,
    }.toList(growable: false);
    return StudentGroup(
      kind: kind,
      name: name.trim().isNotEmpty ? name : other.name,
      description: description.trim().isNotEmpty
          ? description
          : other.description,
      linkUrl: linkUrl.trim().isNotEmpty ? linkUrl : other.linkUrl,
      coverUrl: coverUrl.trim().isNotEmpty ? coverUrl : other.coverUrl,
      clubId: clubId ?? other.clubId,
      linkedSourceIds: List.unmodifiable(sources),
      collectionTitles: List.unmodifiable(titles),
    );
  }
}

class StudentGroupCollection {
  const StudentGroupCollection({
    required this.kind,
    required this.title,
    required this.description,
    required this.groups,
    required this.unstableCollectionId,
  });

  factory StudentGroupCollection.fromClubCollection(
    StudentClubCollection collection,
  ) {
    final parsedTitle = (parseFragment(collection.title).text ?? collection.title)
        .trim();
    return StudentGroupCollection(
      kind: StudentGroupKind.club,
      title: collection.title,
      description: collection.description,
      groups: collection.clubs
          .map(
            (club) =>
                StudentGroup.fromClub(club, collectionTitle: parsedTitle),
          )
          .toList(growable: false),
      unstableCollectionId: collection.unstableCollectionId,
    );
  }

  factory StudentGroupCollection.fromCouncilCollection(
    StudentCouncilCollection collection,
  ) {
    final parsedTitle = (parseFragment(collection.title).text ?? collection.title)
        .trim();
    return StudentGroupCollection(
      kind: StudentGroupKind.council,
      title: collection.title,
      description: collection.description,
      groups: collection.councils
          .map(
            (council) =>
                StudentGroup.fromCouncil(council, collectionTitle: parsedTitle),
          )
          .toList(growable: false),
      unstableCollectionId: collection.unstableCollectionId,
    );
  }

  final StudentGroupKind kind;
  final String title;
  final String description;
  final List<StudentGroup> groups;
  final Int64 unstableCollectionId;

  String get parsedTitle => (parseFragment(title).text ?? title).trim();
}
