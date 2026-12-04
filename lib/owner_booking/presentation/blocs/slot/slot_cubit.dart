import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:turfpro_owner/owner_booking/domain/repositories/slot_repository.dart';
import 'package:turfpro_owner/common/services/shared_prefs_service.dart';
import 'package:turfpro_owner/common/utils/booking_financial_util.dart';
import 'slot_state.dart';

class SlotCubit extends Cubit<SlotState> {
  final SlotRepository _slotRepository;

  StreamSubscription<List<Map<String, dynamic>>>? _bookingsSubscription;

  // Cached state for stream rebuilds and optimistic updates
  List<Map<String, dynamic>> _latestBookings = [];
  String _venueName = '';
  List<Map<String, dynamic>> _grounds = [];
  String _selectedGroundId = '';
  DateTime _selectedDate = DateTime.now();
  DateTime _slotStart = DateTime.now();
  DateTime _slotEnd = DateTime.now();
  int _defaultPrice = 800;
  int _weekendPrice = 800;
  int? _morningPrice;
  int? _afternoonPrice;
  int? _eveningPrice;
  int? _nightPrice;
  int? _weekendMorningPrice;
  int? _weekendAfternoonPrice;
  int? _weekendEveningPrice;
  int? _weekendNightPrice;
  int _slotDurationMins = 60;

  SlotCubit(this._slotRepository) : super(SlotInitial());

  @override
  Future<void> close() {
    _bookingsSubscription?.cancel();
    return super.close();
  }

  Future<void> fetchInitialData() async {
    emit(SlotLoading());
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        emit(SlotError('User not logged in'));
        return;
      }

      final ownerRes = await _slotRepository.getOwnerDetails(user.uid);
      final venueName = ownerRes?['venue_name'] ?? 'Your Venue';

      final allGroundsData = await _slotRepository.getOwnerGrounds(user.uid);
      final locationId = SharedPrefsService.instance.selectedLocationId;
      var groundsData = allGroundsData;
      if (locationId != null) {
        groundsData = groundsData
            .where((g) => g['location_id'] == locationId)
            .toList();
      }
      if (groundsData.isEmpty) {
        emit(
          SlotLoaded(
            venueName: venueName,
            grounds: [],
            selectedGroundId: '',
            selectedDate: DateTime.now(),
            slots: [],
            bookedCount: 0,
            totalSlots: 0,
            todayRevenue: 0,
            blockedCount: 0,
          ),
        );
        return;
      }

      final firstGroundId = groundsData.first['id'] as String;
      await fetchSlotsForDate(
        groundId: firstGroundId,
        date: DateTime.now(),
        venueName: venueName,
        grounds: groundsData,
      );
    } catch (e) {
      emit(SlotError(e.toString()));
    }
  }

  Future<void> selectDate(DateTime date) async {
    if (state is SlotLoaded) {
      final currentState = state as SlotLoaded;
      emit(currentState.copyWith(isLoadingSlots: true));
      await fetchSlotsForDate(
        groundId: currentState.selectedGroundId,
        date: date,
        venueName: currentState.venueName,
        grounds: currentState.grounds,
      );
    }
  }

  Future<void> selectGround(String groundId) async {
    if (state is SlotLoaded) {
      final currentState = state as SlotLoaded;
      emit(currentState.copyWith(isLoadingSlots: true));
      await fetchSlotsForDate(
        groundId: groundId,
        date: currentState.selectedDate,
        venueName: currentState.venueName,
        grounds: currentState.grounds,
      );
    }
  }

  Future<void> fetchSlotsForDate({
    required String groundId,
    required DateTime date,
    required String venueName,
    required List<Map<String, dynamic>> grounds,
  }) async {
    try {
      final ground = grounds.firstWhere((g) => g['id'] == groundId);
      final openingTimeStr = ground['opening_time'] ?? '06:00:00';
      final closingTimeStr = ground['closing_time'] ?? '23:00:00';
      final slotDurationMins = _parseSlotDuration(ground['slot_duration']);
      final int defaultPrice =
          (ground['price_per_hour'] as num?)?.toInt() ?? 800;
      final int weekendPrice =
          (ground['weekend_price'] as num?)?.toInt() ?? defaultPrice;
      final int? morningPrice = (ground['morning_price'] as num?)?.toInt();
      final int? afternoonPrice = (ground['afternoon_price'] as num?)?.toInt();
      final int? eveningPrice = (ground['evening_price'] as num?)?.toInt();
      final int? nightPrice = (ground['night_price'] as num?)?.toInt();
      final int? weekendMorningPrice = (ground['weekend_morning_price'] as num?)?.toInt();
      final int? weekendAfternoonPrice = (ground['weekend_afternoon_price'] as num?)?.toInt();
      final int? weekendEveningPrice = (ground['weekend_evening_price'] as num?)?.toInt();
      final int? weekendNightPrice = (ground['weekend_night_price'] as num?)?.toInt();

      final openParts = openingTimeStr.split(':');
      final closeParts = closingTimeStr.split(':');
      final slotStart = DateTime(
        date.year,
        date.month,
        date.day,
        int.parse(openParts[0]),
        int.parse(openParts[1]),
      );
      var slotEnd = DateTime(
        date.year,
        date.month,
        date.day,
        int.parse(closeParts[0]),
        int.parse(closeParts[1]),
      );

      if (slotEnd.isBefore(slotStart) || slotEnd.isAtSameMomentAs(slotStart)) {
        slotEnd = slotEnd.add(const Duration(days: 1));
      }

      _venueName = venueName;
      _grounds = grounds;
      _selectedGroundId = groundId;
      _selectedDate = date;
      _slotStart = slotStart;
      _slotEnd = slotEnd;
      _defaultPrice = defaultPrice;
      _weekendPrice = weekendPrice;
      _morningPrice = morningPrice;
      _afternoonPrice = afternoonPrice;
      _eveningPrice = eveningPrice;
      _nightPrice = nightPrice;
      _weekendMorningPrice = weekendMorningPrice;
      _weekendAfternoonPrice = weekendAfternoonPrice;
      _weekendEveningPrice = weekendEveningPrice;
      _weekendNightPrice = weekendNightPrice;
      _slotDurationMins = slotDurationMins;
      _latestBookings = [];

      await _bookingsSubscription?.cancel();

      // Watch bookings table for real-time sync
      _bookingsSubscription = _slotRepository
          .watchBookingsForGround(groundId)
          .listen((data) {
            _latestBookings = data;
            _rebuildSlots();
          });
    } catch (e) {
      emit(SlotError(e.toString()));
    }
  }

  int _parseSlotDuration(dynamic raw) {
    try {
      if (raw == null) return 60;
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      if (raw is String) {
        final s = raw.trim().toLowerCase();
        final numStr = RegExp(r'[0-9]+(?:\.[0-9]+)?').firstMatch(s)?.group(0);
        if (numStr == null) return 60;
        final value = double.tryParse(numStr) ?? 0.0;
        if (s.contains('hour')) {
          return (value * 60).round();
        }
        // assume minutes if 'min' present or no unit
        return value.round();
      }
    } catch (e) {
      // fallback
    }
    return 60;
  }

  void _rebuildSlots() {
    print('RAW BOOKINGS FROM DB: ${_latestBookings.length}');
    for (var b in _latestBookings) {
      print('Booking ID: ${b['id']} | Status: ${b['status']} | Time: ${b['slot_time']} | Ground: ${b['ground_id']}');
    }

    final bookingsForDate = _latestBookings.where((b) {
      final status = b['status']?.toString().toLowerCase();
      if (status != 'confirmed' && status != 'paid' && status != 'booked' && status != 'pending') return false;
      final slotTimeStr = b['slot_time'];
      if (slotTimeStr == null) return false;
      try {
        final slotDate = DateTime.parse(slotTimeStr).toLocal();
        return slotDate.year == _selectedDate.year &&
               slotDate.month == _selectedDate.month &&
               slotDate.day == _selectedDate.day;
      } catch (_) {
        return false;
      }
    }).toList();
    
    print('BOOKINGS FOR SELECTED DATE: ${bookingsForDate.length}');

    // Determine price based on weekday/weekend
    final isWeekend =
        _selectedDate.weekday == DateTime.saturday ||
        _selectedDate.weekday == DateTime.sunday;
    final basePrice = isWeekend ? _weekendPrice : _defaultPrice;

    final List<VirtualSlot> virtualSlots = [];
    DateTime currentSlotTime = _slotStart;

    while (currentSlotTime.isBefore(_slotEnd)) {
      final nextSlotTime = currentSlotTime.add(
        Duration(minutes: _slotDurationMins),
      );
      if (nextSlotTime.isAfter(_slotEnd)) break;

      final hour = currentSlotTime.hour;
      int slotPrice = basePrice;
      if (isWeekend) {
        if (hour >= 6 && hour < 12) {
          if (_weekendMorningPrice != null && _weekendMorningPrice! > 0) slotPrice = _weekendMorningPrice!;
        } else if (hour >= 12 && hour < 16) {
          if (_weekendAfternoonPrice != null && _weekendAfternoonPrice! > 0) slotPrice = _weekendAfternoonPrice!;
        } else if (hour >= 16 && hour < 20) {
          if (_weekendEveningPrice != null && _weekendEveningPrice! > 0) slotPrice = _weekendEveningPrice!;
        } else {
          if (_weekendNightPrice != null && _weekendNightPrice! > 0) slotPrice = _weekendNightPrice!;
        }
      } else {
        if (hour >= 6 && hour < 12) {
          if (_morningPrice != null && _morningPrice! > 0) slotPrice = _morningPrice!;
        } else if (hour >= 12 && hour < 16) {
          if (_afternoonPrice != null && _afternoonPrice! > 0) slotPrice = _afternoonPrice!;
        } else if (hour >= 16 && hour < 20) {
          if (_eveningPrice != null && _eveningPrice! > 0) slotPrice = _eveningPrice!;
        } else {
          if (_nightPrice != null && _nightPrice! > 0) slotPrice = _nightPrice!;
        }
      }

      virtualSlots.add(
        VirtualSlot(
          startTime: currentSlotTime,
          endTime: nextSlotTime,
          status: SlotStatus.open,
          price: slotPrice,
        ),
      );
      currentSlotTime = nextSlotTime;
    }

    int todayRevenue = 0;
    for (var b in bookingsForDate) {
      if (b['user_id'] != null) {
        todayRevenue += BookingFinancialUtil.getOwnerEarnings(b).toInt();
      }
    }

    for (int i = 0; i < virtualSlots.length; i++) {
      final vSlot = virtualSlots[i];

      final matchingBooking = bookingsForDate
          .cast<Map<String, dynamic>?>()
          .firstWhere((b) {
            if (b == null) return false;
            
            // Check standard single-slot booking time
            final bookingTime = DateTime.parse(b['slot_time']).toLocal();
            if (bookingTime.hour == vSlot.startTime.hour &&
                bookingTime.minute == vSlot.startTime.minute) {
              return true;
            }
            
            // Check multi-slot user app booking format in period (e.g. "...|7:00 AM,8:00 AM")
            final periodStr = b['period']?.toString() ?? '';
            if (periodStr.contains('|')) {
              final parts = periodStr.split('|');
              if (parts.length > 1) {
                final timesStr = parts[1];
                final times = timesStr.split(',');
                for (final t in times) {
                  try {
                    final parsed = DateFormat('h:mm a').parse(t.trim());
                    if (parsed.hour == vSlot.startTime.hour &&
                        parsed.minute == vSlot.startTime.minute) {
                      return true;
                    }
                  } catch (_) {}
                }
              }
            }
            
            return false;
          }, orElse: () => null);

      if (matchingBooking != null) {
        final isOwner = matchingBooking['user_id'] == null || matchingBooking['user_id'].toString().isEmpty;

        if (isOwner) {
          virtualSlots[i] = VirtualSlot(
            startTime: vSlot.startTime,
            endTime: vSlot.endTime,
            status: SlotStatus.blocked,
            price: vSlot.price,
            blockedSlotId: matchingBooking['id']?.toString(),
            blockReason: matchingBooking['notes']?.toString(),
            bookingDetails: matchingBooking,
          );
        } else {
          virtualSlots[i] = VirtualSlot(
            startTime: vSlot.startTime,
            endTime: vSlot.endTime,
            status: SlotStatus.booked,
            price: (matchingBooking['amount'] as num?)?.toInt() ?? vSlot.price,
            bookedPlayerName:
                matchingBooking['player_name']?.toString().isNotEmpty == true
                ? matchingBooking['player_name']
                : 'Customer',
            bookedPlayersCount: 8,
            bookingId: matchingBooking['id'],
            bookingDetails: matchingBooking,
          );
        }
      }
    }

    emit(
      SlotLoaded(
        venueName: _venueName,
        grounds: _grounds,
        selectedGroundId: _selectedGroundId,
        selectedDate: _selectedDate,
        slots: virtualSlots,
        bookedCount: virtualSlots.where((s) => s.status == SlotStatus.booked).length,
        blockedCount: virtualSlots.where((s) => s.status == SlotStatus.blocked).length,
        totalSlots: virtualSlots.length,
        todayRevenue: todayRevenue,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) {
    return _slotRepository.searchRegisteredUsers(query);
  }

  /// Books a slot as the owner. Uses optimistic update for instant UI feedback.
  Future<void> bookOwnerSlot(
    DateTime startTime,
    int price, {
    String? note,
    String? userId,
    String? playerName,
    String? playerPhone,
    String? playerEmail,
  }) async {
    try {
      final localSlotTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        startTime.hour,
        startTime.minute,
      );
      final slotTimeIso = localSlotTime.toUtc().toIso8601String();
      final endTime = localSlotTime.add(Duration(minutes: _slotDurationMins));
      final period = _periodForSlot(localSlotTime, endTime);
      final sportName = _sportNameForGround(_selectedGroundId);

      // Optimistic update — null user_id marks an owner booking
      final placeholder = {
        'id': '_pending_${startTime.millisecondsSinceEpoch}',
        'ground_id': _selectedGroundId,
        'slot_time': slotTimeIso,
        'amount': price,
        'status': 'confirmed',
        'user_id': userId,
        if (playerName != null && playerName.trim().isNotEmpty)
          'player_name': playerName.trim(),
        'sport_name': sportName,
        'period': period,
        'checked_in': false,
        'notes': ?note,
      };
      _latestBookings = [..._latestBookings, placeholder];
      _rebuildSlots();

      // Persist and swap placeholder with real DB row
      final inserted = await _slotRepository.insertOwnerBooking(
        groundId: _selectedGroundId,
        slotTime: slotTimeIso,
        localStartTime: startTime,
        price: price,
        sportName: sportName,
        period: period,
        note: note,
        userId: userId,
        playerName: playerName,
        playerPhone: playerPhone,
        playerEmail: playerEmail,
      );
      _latestBookings =
          _latestBookings.where((b) => b['id'] != placeholder['id']).toList()
            ..add(inserted);
      _rebuildSlots();
    } catch (e) {
      _latestBookings = _latestBookings
          .where((b) => b['id']?.toString().startsWith('_pending_') != true)
          .toList();
      _rebuildSlots();
      emit(SlotError('Failed to book slot: $e'));
    }
  }

  String _periodForSlot(DateTime startTime, DateTime endTime) {
    final fmt = DateFormat('h:mm a');
    return '${fmt.format(startTime)} - ${fmt.format(endTime)}';
  }

  String _sportNameForGround(String groundId) {
    final ground = _grounds.cast<Map<String, dynamic>?>().firstWhere(
      (g) => g?['id'] == groundId,
      orElse: () => null,
    );
    // Prefer category, fall back to ground_type, then ground name
    final raw =
        (ground?['category']?.toString().trim().isNotEmpty == true
                ? ground!['category']
                : ground?['ground_type']?.toString().trim().isNotEmpty == true
                ? ground!['ground_type']
                : ground?['name'])
            ?.toString()
            .trim() ??
        '';
    if (raw.isEmpty) return 'Sport';
    return raw[0].toUpperCase() + raw.substring(1).toLowerCase();
  }

  /// Removes an owner-booked slot. Optimistic — removes from UI before server confirms.
  Future<void> unbookOwnerSlot(String bookingId) async {
    final removed = _latestBookings.firstWhere(
      (b) => b['id'] == bookingId,
      orElse: () => {},
    );
    try {
      _latestBookings = _latestBookings
          .where((b) => b['id'] != bookingId)
          .toList();
      _rebuildSlots();
      await _slotRepository.deleteOwnerBooking(
        bookingId: bookingId,
        groundId: _selectedGroundId,
        localStartTime: DateTime.parse(removed['slot_time']).toLocal(),
        defaultPrice: _defaultPrice,
      );
    } catch (e) {
      // Rollback
      if (removed.isNotEmpty) {
        _latestBookings = [..._latestBookings, removed];
        _rebuildSlots();
      }
      emit(SlotError('Failed to unbook slot: $e'));
    }
  }
}
