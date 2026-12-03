import '../entities/focus_profile.dart';
import '../entities/focus_restriction_state.dart';

abstract class FocusProfileRepository {
  Future<List<FocusProfile>> getProfiles();
  Future<FocusProfile> saveProfile(FocusProfile profile);
  Future<void> deleteProfile(String profileId);
  Future<FocusProfile> toggleProfileEnabled(String profileId, bool isEnabled);
  Future<ActiveRestrictionState?> getActiveRestrictionState();
  Future<void> saveActiveRestrictionState(ActiveRestrictionState? state);
}
