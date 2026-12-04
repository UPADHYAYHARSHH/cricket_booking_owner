abstract class SlotRepository {
  Future<Map<String, dynamic>?> getOwnerDetails(String userId);

  Future<List<Map<String, dynamic>>> getOwnerGrounds(String ownerId);

  Stream<List<Map<String, dynamic>>> watchBookingsForGround(String groundId);

  Future<List<Map<String, dynamic>>> searchRegisteredUsers(String query);

  Future<Map<String, dynamic>> insertOwnerBooking({
    required String groundId,
    required String slotTime,
    required DateTime localStartTime,
    required int price,
    required String sportName,
    required String period,
    String? note,
    String? userId,
    String? playerName,
    String? playerPhone,
    String? playerEmail,
  });

  Future<void> deleteOwnerBooking({
    required String bookingId,
    required String groundId,
    required DateTime localStartTime,
    required int defaultPrice,
  });
}
