import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:turfpro_owner/common/constants/colors.dart';
import 'package:turfpro_owner/common/constants/size_constants.dart';
import 'package:turfpro_owner/owner_booking/presentation/blocs/slot/slot_cubit.dart';
import 'package:turfpro_owner/owner_booking/presentation/blocs/slot/slot_state.dart';

class OwnerBookSlotScreen extends StatefulWidget {
  final VirtualSlot slot;

  const OwnerBookSlotScreen({super.key, required this.slot});

  @override
  State<OwnerBookSlotScreen> createState() => _OwnerBookSlotScreenState();
}

class _OwnerBookSlotScreenState extends State<OwnerBookSlotScreen> {
  final _reasonController = TextEditingController();
  final _searchUserController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();

  bool _showUserDetails = false;
  bool _isSearchingUsers = false;
  List<Map<String, dynamic>> _userResults = [];
  Map<String, dynamic>? _selectedUser;

  @override
  void dispose() {
    _reasonController.dispose();
    _searchUserController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _confirmBooking() {
    final phone = _phoneController.text.trim();
    if (phone.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid 10-digit number starting with 6-9'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    context.read<SlotCubit>().bookOwnerSlot(
      widget.slot.startTime,
      widget.slot.price,
      note: _reasonController.text.trim().isNotEmpty
          ? _reasonController.text.trim()
          : null,
      userId: _selectedUser?['id']?.toString(),
      playerName: _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : null,
      playerPhone: phone.isNotEmpty ? phone : null,
      playerEmail: _emailController.text.trim().isNotEmpty
          ? _emailController.text.trim()
          : null,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.slot;
    final timeFormat = DateFormat('h:mm a');
    final startStr = timeFormat.format(slot.startTime);
    final endStr = timeFormat.format(slot.endTime);
    final dateStr = DateFormat('EEE, d MMM').format(slot.startTime);
    final isPeak = slot.status == SlotStatus.peak;
    final durationMins = slot.endTime.difference(slot.startTime).inMinutes;
    final durationLabel = durationMins % 60 == 0
        ? "${durationMins ~/ 60} hr"
        : "${(durationMins / 60).toStringAsFixed(1)} hr";

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isPeak
            ? AppColors.accentOrange
            : AppColors.primaryDarkGreen,
        foregroundColor: AppColors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Book This Slot",
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.white,
              ),
            ),
            Text(
              dateStr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSizes.lg),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                border: Border.all(
                  color: isPeak
                      ? AppColors.statusPendingBorder
                      : AppColors.borderLight,
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSizes.md),
                    decoration: BoxDecoration(
                      color: isPeak
                          ? AppColors.statusPendingBg
                          : AppColors.statusConfirmedBg,
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time_filled_rounded,
                          size: 20,
                          color: isPeak
                              ? AppColors.statusPending
                              : AppColors.statusConfirmed,
                        ),
                        const SizedBox(width: AppSizes.sm + 2),
                        Expanded(
                          child: Text(
                            "$startStr – $endStr",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: isPeak
                                  ? AppColors.statusPending
                                  : AppColors.statusConfirmed,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.sm + 2,
                            vertical: AppSizes.xs + 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(
                              AppSizes.radiusFull,
                            ),
                          ),
                          child: Text(
                            durationLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isPeak
                                  ? AppColors.statusPending
                                  : AppColors.statusConfirmed,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSizes.md),
                  Row(
                    children: [
                      Expanded(
                        child: _SlotInfoChip(
                          icon: isPeak
                              ? Icons.bolt_rounded
                              : Icons.event_seat_rounded,
                          label: isPeak ? "Peak Slot" : "Regular Slot",
                          color: isPeak
                              ? AppColors.accentOrange
                              : AppColors.primaryDarkGreen,
                          bgColor: isPeak
                              ? AppColors.statusPendingBg
                              : AppColors.statusConfirmedBg,
                        ),
                      ),
                      const SizedBox(width: AppSizes.sm + 2),
                      Expanded(
                        child: _SlotInfoChip(
                          icon: Icons.currency_rupee_rounded,
                          label: "₹${slot.price}",
                          color: AppColors.primaryDarkGreen,
                          bgColor: AppColors.statusConfirmedBg,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.lg),
            Text(
              "This slot will be marked as Booked by Owner and won't be available for customer bookings.",
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondaryLight,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppSizes.lg),
            const Text(
              "Booking Information",
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: AppSizes.sm),
            TextField(
              controller: _reasonController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: "Optional note (e.g., Maintenance, Walk-in match)",
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondaryLight,
                ),
                filled: true,
                fillColor: AppColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  borderSide: const BorderSide(color: AppColors.borderLight),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  borderSide: const BorderSide(color: AppColors.borderLight),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  borderSide: const BorderSide(
                    color: AppColors.primaryDarkGreen,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.lg,
                  vertical: AppSizes.md,
                ),
              ),
            ),
            const SizedBox(height: AppSizes.lg),
            InkWell(
              borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              onTap: () =>
                  setState(() => _showUserDetails = !_showUserDetails),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.md,
                  vertical: AppSizes.md,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_add_alt_1_outlined,
                      size: 18,
                      color: AppColors.primaryDarkGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedUser != null
                            ? "User: ${_selectedUser!['name'] ?? _selectedUser!['email']}"
                            : "Add User Details (Optional)",
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimaryLight,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      _showUserDetails
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textSecondaryLight,
                    ),
                  ],
                ),
              ),
            ),
            if (_showUserDetails) ...[
              const SizedBox(height: AppSizes.md),
              if (_selectedUser != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.sm),
                  child: Chip(
                    avatar: const Icon(Icons.verified_user_outlined, size: 16),
                    label: Text(
                      "Linked: ${_selectedUser!['name'] ?? ''} (${_selectedUser!['email'] ?? ''})",
                      overflow: TextOverflow.ellipsis,
                    ),
                    onDeleted: () => setState(() {
                      _selectedUser = null;
                      _searchUserController.clear();
                    }),
                  ),
                )
              else ...[
                TextField(
                  controller: _searchUserController,
                  onChanged: (val) async {
                    if (val.trim().length < 2) {
                      setState(() => _userResults = []);
                      return;
                    }
                    setState(() => _isSearchingUsers = true);
                    final results = await context.read<SlotCubit>().searchUsers(
                      val,
                    );
                    if (mounted) {
                      setState(() {
                        _userResults = results;
                        _isSearchingUsers = false;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    hintText: "Search Slottix user (name or email)",
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondaryLight,
                    ),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _isSearchingUsers
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.white,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                      borderSide: const BorderSide(color: AppColors.borderLight),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                      borderSide: const BorderSide(color: AppColors.borderLight),
                    ),
                  ),
                ),
                if (_userResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 160),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const ClampingScrollPhysics(),
                      itemCount: _userResults.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AppColors.borderLight),
                      itemBuilder: (_, idx) {
                        final u = _userResults[idx];
                        final hasEmail =
                            u['email'] != null &&
                            u['email'].toString().isNotEmpty;
                        return ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.md,
                            vertical: 2,
                          ),
                          title: Text(
                            u['name']?.toString() ?? 'User',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: hasEmail
                              ? Text(
                                  u['email'].toString(),
                                  style: const TextStyle(fontSize: 11.5),
                                )
                              : null,
                          onTap: () => setState(() {
                            _selectedUser = u;
                            _nameController.text = u['name']?.toString() ?? '';
                            _emailController.text =
                                u['email']?.toString() ?? '';
                            _userResults = [];
                          }),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: AppSizes.sm),
              ],
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: "Player Full Name (optional)",
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondaryLight,
                  ),
                  filled: true,
                  fillColor: AppColors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: AppSizes.sm),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: InputDecoration(
                  hintText: "Phone Number (optional)",
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondaryLight,
                  ),
                  filled: true,
                  fillColor: AppColors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: AppSizes.sm),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: "Email (optional)",
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondaryLight,
                  ),
                  filled: true,
                  fillColor: AppColors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.xl,
            AppSizes.md,
            AppSizes.xl,
            AppSizes.lg,
          ),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.borderLight)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: AppSizes.md + 2),
                    side: const BorderSide(color: AppColors.borderLight),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    "Cancel",
                    style: TextStyle(
                      color: AppColors.textSecondaryLight,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.md),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: AppSizes.md + 2),
                    backgroundColor: isPeak
                        ? AppColors.accentOrange
                        : AppColors.primaryDarkGreen,
                    foregroundColor: AppColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    ),
                  ),
                  onPressed: _confirmBooking,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_rounded, size: 18),
                      SizedBox(width: 6),
                      Text(
                        "Confirm Booking",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotInfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;

  const _SlotInfoChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.md,
        vertical: AppSizes.sm + 2,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: AppSizes.iconSm, color: color),
          const SizedBox(width: AppSizes.sm - 2),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
