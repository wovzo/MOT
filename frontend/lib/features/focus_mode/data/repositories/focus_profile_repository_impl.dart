import '../../domain/entities/focus_profile.dart';
import '../../domain/entities/focus_restriction_state.dart';
import '../../domain/repositories/focus_profile_repository.dart';
import '../datasources/focus_profile_local_datasource.dart';

class FocusProfileRepositoryImpl implements FocusProfileRepository {
  final FocusProfileLocalDataSource _localDataSource;

  FocusProfileRepositoryImpl(this._localDataSource);

  @override
  Future<List<FocusProfile>> getProfiles() {
    return _localDataSource.getProfiles();
  }

  @override
  Future<FocusProfile> saveProfile(FocusProfile profile) async {
    final error = profile.validate();
    if (error != null) {
      throw ArgumentError(error);
    }
    final profiles = List<FocusProfile>.from(await _localDataSource.getProfiles());
    final idx = profiles.indexWhere((p) => p.id == profile.id);
    final updated = profile.copyWith(updatedAt: DateTime.now().toUtc());
    if (idx >= 0) {
      profiles[idx] = updated;
    } else {
      profiles.add(updated);
    }
    await _localDataSource.saveProfiles(profiles);
    return updated;
  }

  @override
  Future<void> deleteProfile(String profileId) async {
    final profiles = List<FocusProfile>.from(await _localDataSource.getProfiles());
    profiles.removeWhere((p) => p.id == profileId);
    await _localDataSource.saveProfiles(profiles);
  }

  @override
  Future<FocusProfile> toggleProfileEnabled(
      String profileId, bool isEnabled) async {
    final profiles = List<FocusProfile>.from(await _localDataSource.getProfiles());
    final idx = profiles.indexWhere((p) => p.id == profileId);
    if (idx < 0) {
      throw StateError('Focus profile not found.');
    }
    final updated = profiles[idx].copyWith(
      isEnabled: isEnabled,
      updatedAt: DateTime.now().toUtc(),
    );
    profiles[idx] = updated;
    await _localDataSource.saveProfiles(profiles);
    return updated;
  }

  @override
  Future<ActiveRestrictionState?> getActiveRestrictionState() {
    return _localDataSource.getActiveRestrictionState();
  }

  @override
  Future<void> saveActiveRestrictionState(ActiveRestrictionState? state) {
    return _localDataSource.saveActiveRestrictionState(state);
  }
}
