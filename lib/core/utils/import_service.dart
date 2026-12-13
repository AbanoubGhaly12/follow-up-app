import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';
import '../../../features/zones/data/models/zone_model.dart';
import '../../../features/zones/data/repositories/zone_repository.dart';
import '../../../features/streets/data/models/street_model.dart';
import '../../../features/streets/data/repositories/street_repository.dart';
import '../../../features/families/data/models/family_model.dart';
import '../../../features/families/data/repositories/family_repository.dart';
import '../../../features/members/data/models/member_model.dart';
import '../../../features/members/data/repositories/member_repository.dart';

class ImportResult {
  final int successCount;
  final int skipCount;
  final List<String> errors;

  ImportResult(this.successCount, this.skipCount, this.errors);
}

class ImportService {
  final ZoneRepository _zoneRepository;
  final StreetRepository _streetRepository;
  final FamilyRepository _familyRepository;
  final MemberRepository _memberRepository;
  final _uuid = const Uuid();

  ImportService(
    this._zoneRepository,
    this._streetRepository,
    this._familyRepository,
    this._memberRepository,
  );

  /// Parses CSV and returns a list of maps (headers as keys)
  List<Map<String, dynamic>> _parseCsv(String csvContent) {
    // Strip Byte Order Mark (BOM) if present
    if (csvContent.startsWith('\uFEFF')) {
      csvContent = csvContent.substring(1);
    }

    final eol = csvContent.contains('\r\n') ? '\r\n' : '\n';
    List<List<dynamic>> rows = CsvToListConverter(
      eol: eol,
      shouldParseNumbers: false,
    ).convert(csvContent);
    
    if (rows.isEmpty) return [];

    // Normalize headers: trim and lowercase for case-insensitivity
    final headers = rows.first.map((e) => e.toString().trim().toLowerCase()).toList();
    final dataRows = rows.skip(1);

    // Filter out rows that are entirely empty/whitespace
    final nonQueryRows = dataRows.where(
      (row) => row.any((cell) => cell != null && cell.toString().trim().isNotEmpty),
    );

    return nonQueryRows.map((row) {
      final map = <String, dynamic>{};
      for (var i = 0; i < headers.length; i++) {
        if (i < row.length) {
          final val = row[i];
          map[headers[i]] = val is String ? val.trim() : val;
        } else {
          map[headers[i]] = null;
        }
      }
      return map;
    }).toList();
  }

  Future<ImportResult> importZones(String csvContent) async {
    final data = _parseCsv(csvContent);
    int success = 0;
    int skipped = 0;
    final errors = <String>[];

    for (var row in data) {
      try {
        final name = row['name']?.toString().trim();
        final tag = row['tag']?.toString().trim();
        if (name == null || name.isEmpty || tag == null || tag.isEmpty) {
          errors.add("Missing name or tag in row: $row");
          continue;
        }

        final id = (row['id']?.toString().trim().isNotEmpty == true)
            ? row['id'].toString().trim()
            : _uuid.v4();

        final now = DateTime.now();
        final zone = ZoneModel(
          id: id,
          name: name,
          tag: tag,
          description: row['description']?.toString(),
          zoneAdmins: [],
          createdAt: now,
          updatedAt: now,
        );

        await _zoneRepository.addZone(zone);
        success++;
      } catch (e) {
        errors.add("Error importing zone: $e");
      }
    }

    return ImportResult(success, skipped, errors);
  }

  Future<ImportResult> importStreets(String csvContent) async {
    final data = _parseCsv(csvContent);
    int success = 0;
    final errors = <String>[];

    // Cache zones for tag or ID lookup
    final zones = await _zoneRepository.getZones(isSuperAdmin: true);
    final tagToId = {for (var z in zones) z.tag: z.id};
    final zoneIdsSet = {for (var z in zones) z.id};

    for (var row in data) {
      try {
        final name = row['name']?.toString().trim();
        final zoneIdCol = row['zone_id']?.toString().trim();
        final zoneTagCol = row['zone_tag']?.toString().trim();

        if (name == null || name.isEmpty) {
          errors.add("Missing street name in row: $row");
          continue;
        }

        String? zoneId;
        if (zoneIdCol != null && zoneIdCol.isNotEmpty) {
          if (zoneIdsSet.contains(zoneIdCol)) {
            zoneId = zoneIdCol;
          } else {
            errors.add("Zone ID '$zoneIdCol' not found in database for street '$name'");
            continue;
          }
        } else if (zoneTagCol != null && zoneTagCol.isNotEmpty) {
          zoneId = tagToId[zoneTagCol];
          if (zoneId == null) {
            errors.add("Zone tag '$zoneTagCol' not found for street '$name'");
            continue;
          }
        } else {
          errors.add("Missing zone_id or zone_tag in row for street '$name'");
          continue;
        }

        final id = (row['id']?.toString().trim().isNotEmpty == true)
            ? row['id'].toString().trim()
            : _uuid.v4();

        final now = DateTime.now();
        final street = StreetModel(
          id: id,
          zoneId: zoneId,
          name: name,
          tag: row['tag']?.toString().trim() ?? '',
          createdAt: now,
          updatedAt: now,
        );

        await _streetRepository.insertStreet(street);
        success++;
      } catch (e) {
        errors.add("Error importing street: $e");
      }
    }

    return ImportResult(success, 0, errors);
  }

  Future<ImportResult> importFamilies(String csvContent) async {
    final data = _parseCsv(csvContent);
    int success = 0;
    final errors = <String>[];

    // Cache streets for ID or name lookup
    final streets = await _streetRepository.getAllStreets();
    final streetToId = {for (var s in streets) s.name: s.id};
    final streetIdsSet = {for (var s in streets) s.id};
    final streetTagsSet = {for (var s in streets) s.tag};

    for (var row in data) {
      try {
        final head = row['family_head']?.toString().trim();
        final streetIdCol = row['street_id']?.toString().trim();
        final streetNameCol = row['street_name']?.toString().trim();

        if (head == null || head.isEmpty) {
          errors.add("Missing family_head in row: $row");
          continue;
        }

        String? streetId;
        if (streetIdCol != null && streetIdCol.isNotEmpty) {
          if (streetIdsSet.contains(streetIdCol)) {
            streetId = streetIdCol;
          } else if (streetTagsSet.contains(streetIdCol)) {
            streetId = streetIdCol;
          }else{
            errors.add("Street ID '$streetIdCol' not found in database for family '$head'");
            continue;
          }
        } else if (streetNameCol != null && streetNameCol.isNotEmpty) {
          streetId = streetToId[streetNameCol];
          if (streetId == null) {
            errors.add("Street '$streetNameCol' not found for family '$head'");
            continue;
          }
        } else {
          errors.add("Missing street_id or street_name in row for family '$head'");
          continue;
        }

        final id = (row['id']?.toString().trim().isNotEmpty == true)
            ? row['id'].toString().trim()
            : _uuid.v4();

        final now = DateTime.now();
        final family = FamilyModel(
          id: id,
          streetId: streetId,
          familyHead: head,
          tag: row['tag']?.toString().trim() ?? '',
          mobileNumber: row['mobile_number']?.toString().trim() ?? '',
          landline: row['landline']?.toString() ?? '',
          marriageDate: _parseDate(row['marriage_date']),
          addressInfo: AddressInfo(
            street: streetNameCol ?? '',
            buildingNumber: row['building_number']?.toString() ?? '',
            floorNumber: row['floor_number']?.toString() ?? '',
            flatNumber: row['flat_number']?.toString() ?? '',
            streetFrom: row['street_from']?.toString() ?? '',
          ),
          createdAt: now,
          updatedAt: now,
        );

        await _familyRepository.addFamily(family);
        success++;
      } catch (e) {
        errors.add("Error importing family: $e");
      }
    }

    return ImportResult(success, 0, errors);
  }

  Future<ImportResult> importMembers(String csvContent) async {
    final data = _parseCsv(csvContent);
    int success = 0;
    final errors = <String>[];

    // To link members, we search families by ID or head name
    final families = await _familyRepository.getAllFamilies();
    final headToFamilyId = {for (var f in families) f.familyHead: f.id};
    final familyIdsSet = {for (var f in families) f.id};
    final familyTagsSet = {for (var f in families) f.tag};

    for (var row in data) {
      try {
        final name = row['name']?.toString().trim();
        final familyIdCol = row['family_id']?.toString().trim();
        final headNameCol = row['family_head_name']?.toString().trim();

        if (name == null || name.isEmpty) {
          errors.add("Missing member name in row: $row");
          continue;
        }

        String? familyId;
        if (familyIdCol != null && familyIdCol.isNotEmpty) {
          if (familyIdsSet.contains(familyIdCol)) {
            familyId = familyIdCol;
          } else {
            errors.add("Family ID '$familyIdCol' not found in database for member '$name'");
            continue;
          }
        } else if (headNameCol != null && headNameCol.isNotEmpty) {
          familyId = headToFamilyId[headNameCol];
          if (familyId == null) {
            errors.add("Family with head '$headNameCol' not found for member '$name'");
            continue;
          }
        } else {
          errors.add("Missing family_id or family_head_name in row for member '$name'");
          continue;
        }

        final id = (row['id']?.toString().trim().isNotEmpty == true)
            ? row['id'].toString().trim()
            : _uuid.v4();

        final now = DateTime.now();
        final member = MemberModel(
          id: id,
          familyId: familyId,
          name: name,
          birthdate: _parseDate(row['birthdate']),
          mobileNumber: row['mobile_number']?.toString() ?? '',
          email: row['email']?.toString() ?? '',
          confessionFather: row['confession_father']?.toString() ?? '',
          confessionFatherChurchName: row['confession_father_church']?.toString() ?? '',
          nationalId: row['national_id']?.toString() ?? '',
          belongToChurchName: row['belong_to_church']?.toString() ?? '',
          isDead: _parseBool(row['is_dead']),
          maritalStatus: _parseMaritalStatus(row['marital_status']),
          collegeYear: _parseCollegeYear(row['college_year']),
          profession: row['profession']?.toString() ?? '',
          firstName: name.split(' ').first,
          weeklyOffDays: const [],
          role: _parseMemberRole(row['role']),
          createdAt: now,
          updatedAt: now,
        );

        await _memberRepository.addMember(member);
        success++;
      } catch (e) {
        errors.add("Error importing member: $e");
      }
    }

    return ImportResult(success, 0, errors);
  }


  DateTime? _parseDate(dynamic value, {DateTime? defaultDate}) {
    if (value == null || value.toString().isEmpty) return defaultDate ;
    try {
      return DateTime.tryParse((value??"").toString());
    } catch (_) {
      // Handle DD/MM/YYYY if needed, but for now stick to ISO
      return defaultDate ;
    }
  }

  bool _parseBool(dynamic value) {
    if (value == null) return false;
    final s = value.toString().toLowerCase();
    return s == 'true' || s == '1' || s == 'yes';
  }

  MaritalStatus _parseMaritalStatus(dynamic value) {
    final s = value?.toString().toLowerCase() ?? '';
    return MaritalStatus.values.firstWhere(
      (e) => e.name == s,
      orElse: () => MaritalStatus.single,
    );
  }

  CollegeYear _parseCollegeYear(dynamic value) {
    final s = value?.toString().toUpperCase() ?? '';
    return CollegeYear.values.firstWhere(
      (e) => e.name == s,
      orElse: () => CollegeYear.UNIV,
    );
  }

  MemberRole _parseMemberRole(dynamic value) {
    final s = value?.toString().toLowerCase() ?? '';
    return MemberRole.values.firstWhere(
      (e) => e.name == s,
      orElse: () => MemberRole.member,
    );
  }
}
