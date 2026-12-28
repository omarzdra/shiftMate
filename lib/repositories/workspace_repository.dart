import '../models/domain.dart';

abstract class WorkspaceRepository {
  String? get userId;
  String? get email;
  Stream<String?> get sessions;
  Future<void> signIn(String email, String password);
  Future<void> signUp(String email, String password);
  Future<void> signOut();
  Future<Workspace?> load();
  Future<void> createBusiness(String name, String fullName);
  Future<void> join(String token, String fullName);
  Future<String> invite(
    String email,
    String position,
    double rate,
    double maxHours,
  );
  Future<void> save(String table, Json row);
  Future<void> delete(String table, String id);
  Future<void> confirm(List<Shift> shifts);
  Future<void> revise(
    WorkLog log,
    DateTime start,
    DateTime end,
    int pause,
    String note,
  );
  Future<List<Json>> history(String logId);
  Future<bool> syncAvailability(String id, Json before, Json after);
  Future<void> setNotifications(bool enabled);
  Future<void> review(String id, bool approve, String reason);
}
