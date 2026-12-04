import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:turfpro_owner/owner_booking/domain/repositories/slot_repository.dart';

class SlotRepositoryImpl implements SlotRepository {
  final SupabaseClient _supabase;

  SlotRepositoryImpl(this._supabase);

  @override
  Future<Map<String, dynamic>?> getOwnerDetails(String userId) async {
    return await _supabase
        .from('owner_details')
        .select('venue_name')
        .eq('id', userId)
        .maybeSingle();
  }

  @override
  Future<List<Map<String, dynamic>>> getOwnerGrounds(String ownerId) async {
    final response = await _supabase
        .from('grounds')
        .select('*, locations(name)')
        .eq('owner_id', ownerId)
        .order('created_at', ascending: true);
    return List<Map<String, dynamic>>.from(response);
  }

  @override
  Stream<List<Map<String, dynamic>>> watchBookingsForGround(String groundId) {
    return _supabase
        .from('bookings')
        .stream(primaryKey: ['id'])
        .eq('ground_id', groundId)
        .map((list) => List<Map<String, dynamic>>.from(list));
  }

  @override
  Future<List<Map<String, dynamic>>> searchRegisteredUsers(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    try {
      final rpcRes = await _supabase.rpc('search_users', params: {
        'p_query': trimmed,
      });
      if (rpcRes is List) {
        return List<Map<String, dynamic>>.from(
          rpcRes.map((e) => Map<String, dynamic>.from(e as Map)),
        );
      }
    } catch (_) {}

    try {
      final safe = trimmed.replaceAll(',', ' ');
      final response = await _supabase
          .from('users')
          .select('id, name, email')
          .or('name.ilike.%$safe%,email.ilike.%$safe%')
          .limit(8);
      return List<Map<String, dynamic>>.from(response);
    } catch (_) {
      return [];
    }
  }

  @override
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
  }) async {
    final detailsParts = <String>[];
    if (playerName != null && playerName.trim().isNotEmpty) {
      detailsParts.add('Player: ${playerName.trim()}');
    }
    if (playerPhone != null && playerPhone.trim().isNotEmpty) {
      detailsParts.add('Phone: ${playerPhone.trim()}');
    }
    if (playerEmail != null && playerEmail.trim().isNotEmpty) {
      detailsParts.add('Email: ${playerEmail.trim()}');
    }
    if (note != null && note.trim().isNotEmpty) {
      detailsParts.add(note.trim());
    }
    final combinedNotes = detailsParts.isNotEmpty ? detailsParts.join(' | ') : null;

    final result = await _supabase.rpc('save_owner_booking', params: {
      'p_ground_id': groundId,
      'p_slot_time': slotTime,
      'p_amount': price,
      'p_sport_name': sportName,
      'p_period': period,
      'p_notes': combinedNotes,
    });

    final bookingMap = Map<String, dynamic>.from(result as Map);
    final bookingId = bookingMap['id']?.toString();
    final formattedDate =
        "${localStartTime.year}-${localStartTime.month.toString().padLeft(2, '0')}-${localStartTime.day.toString().padLeft(2, '0')}";

    // If a registered Slottix user was selected, link the booking and notify them
    if (userId != null && userId.trim().isNotEmpty && bookingId != null) {
      final uid = userId.trim();
      await _supabase
          .from('bookings')
          .update({'user_id': uid})
          .eq('id', bookingId);
      bookingMap['user_id'] = uid;

      try {
        await _supabase.from('notifications').insert({
          'user_id': uid,
          'title': 'Slot Booked for You!',
          'message':
              'Your $sportName slot ($period) on $formattedDate has been booked by the venue.',
          'type': 'booking_confirmed',
          'data': {
            'booking_id': bookingId,
            'ground_id': groundId,
            'slot_time': slotTime,
            'amount': price,
          },
          'is_read': false,
        });
      } catch (_) {}
    }

    // Sync to slots table for the Booking App
    final formattedStartTime =
        "${localStartTime.hour.toString().padLeft(2, '0')}:${localStartTime.minute.toString().padLeft(2, '0')}:00";

    await _supabase.rpc('upsert_slot', params: {
      'p_ground_id': groundId,
      'p_date': formattedDate,
      'p_start_time': formattedStartTime,
      'p_status': 'booked',
      'p_price': price,
    });

    return bookingMap;
  }

  @override
  Future<void> deleteOwnerBooking({
    required String bookingId,
    required String groundId,
    required DateTime localStartTime,
    required int defaultPrice,
  }) async {
    await _supabase.rpc('delete_owner_booking', params: {
      'p_booking_id': bookingId,
    });
    
    // Sync to slots table for the Booking App
    final formattedDate = "${localStartTime.year}-${localStartTime.month.toString().padLeft(2, '0')}-${localStartTime.day.toString().padLeft(2, '0')}";
    final formattedStartTime = "${localStartTime.hour.toString().padLeft(2, '0')}:${localStartTime.minute.toString().padLeft(2, '0')}:00";
    
    await _supabase.rpc('upsert_slot', params: {
      'p_ground_id': groundId,
      'p_date': formattedDate,
      'p_start_time': formattedStartTime,
      'p_status': 'available',
      'p_price': defaultPrice,
    });
  }
}
