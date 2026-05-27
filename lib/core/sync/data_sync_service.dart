import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import 'firestore_sync_service.dart';
import '../../features/zones/data/models/zone_model.dart';
import '../../features/streets/data/models/street_model.dart';
import '../../features/families/data/models/family_model.dart';
import '../../features/members/data/models/member_model.dart';
import '../../features/followups/data/models/followup_model.dart';
import '../../features/auth/data/models/user_model.dart';

class DataSyncService {
  final SharedPreferences _prefs;
  final DatabaseHelper _dbHelper;
  final FirestoreSyncService _firestoreSyncService;

  DataSyncService({
    required SharedPreferences prefs,
    required DatabaseHelper dbHelper,
    required FirestoreSyncService firestoreSyncService,
  })  : _prefs = prefs,
        _dbHelper = dbHelper,
        _firestoreSyncService = firestoreSyncService;

  Future<bool> isSynced(String userId) async {
    return _prefs.getBool('isSynced_$userId') ?? false;
  }

  Future<void> setSynced(String userId, bool value) async {
    await _prefs.setBool('isSynced_$userId', value);
  }

  Future<void> syncAllData(String userId, {required bool isSuperAdmin}) async {
    final db = await _dbHelper.database;

    // Fetch all user-accessible Zones from Firestore
    final remoteZones = await _firestoreSyncService.fetchZones(
      isAdmin: isSuperAdmin,
      fetchOther: isSuperAdmin,
    );

    // Sync within a single transaction to guarantee atomicity and maximize SQLite write performance
    await db.transaction((txn) async {
      // Sync Users if Super Admin
      if (isSuperAdmin) {
        final remoteUsers = await _firestoreSyncService.getManagedUsers();
        for (var userData in remoteUsers) {
          final user = AppUserModel.fromFirestore(userData['uid'], userData);
          await txn.insert(
            'users',
            user.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      // Sync Zones, Streets, Families, and Members
      for (var zoneData in remoteZones) {
        final zoneId = zoneData['id'] as String;
        final zone = ZoneModel.fromFirestore(zoneId, zoneData);
        await txn.insert(
          'zones',
          zone.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        // Fetch & Sync Streets for this Zone
        final remoteStreets = await _firestoreSyncService.fetchStreets(zoneId);
        for (var streetData in remoteStreets) {
          final streetId = streetData['id'] as String;
          final street = StreetModel.fromFirestore(streetId, streetData);
          await txn.insert(
            'streets',
            street.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );

          // Fetch & Sync Families for this Street
          final remoteFamilies = await _firestoreSyncService.fetchFamilies(zoneId, streetId);
          for (var familyData in remoteFamilies) {
            final familyId = familyData['id'] as String;
            final family = FamilyModel.fromFirestore(familyId, familyData);
            await txn.insert(
              'families',
              family.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            // Fetch & Sync Members for this Family
            final remoteMembers = await _firestoreSyncService.fetchMembers(zoneId, streetId, familyId);
            for (var memberData in remoteMembers) {
              final memberId = memberData['id'] as String;
              final member = MemberModel.fromFirestore(memberId, memberData);
              await txn.insert(
                'members',
                member.toMap(),
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        }
      }

      // Fetch & Sync Followups for the current user
      final remoteFollowups = await _firestoreSyncService.fetchFollowups();
      for (var followupData in remoteFollowups) {
        final followupId = followupData['id'] as String;
        final followup = FollowupModel.fromFirestore(followupId, followupData);
        await txn.insert(
          'followups',
          followup.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
