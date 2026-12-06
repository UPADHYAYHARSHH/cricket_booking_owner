import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:turfpro_owner/common/services/notification_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:toastification/toastification.dart';
import 'package:turfpro_owner/utils/auth_navigation_helper.dart';
import 'package:turfpro_owner/common/constants/colors.dart';
import 'package:turfpro_owner/common/constants/size_constants.dart';
import 'package:turfpro_owner/common/widgets/app_button.dart';
import 'package:turfpro_owner/common/widgets/app_text.dart';
import 'package:turfpro_owner/common/widgets/app_text_field.dart';
import 'package:turfpro_owner/owner_booking/presentation/blocs/auth/auth_cubit.dart';
import 'package:turfpro_owner/owner_booking/presentation/blocs/auth/auth_state.dart';
import 'package:turfpro_owner/utils/auth_helper.dart';
import 'onboarding_step_indicator.dart';

enum _RegDocType { aadharFront, aadharBack, pan }

class Step1PersonalInfoScreen extends StatefulWidget {
  const Step1PersonalInfoScreen({super.key});

  @override
  State<Step1PersonalInfoScreen> createState() =>
      _Step1PersonalInfoScreenState();
}

class _Step1PersonalInfoScreenState extends State<Step1PersonalInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _isLoading = true;
  bool _isUploading = false;

  File? _aadharFrontFile;
  File? _aadharBackFile;
  File? _panFile;
  Uint8List? _aadharFrontBytes;
  Uint8List? _aadharBackBytes;
  Uint8List? _panBytes;
  String? _aadharFrontName;
  String? _aadharBackName;
  String? _panName;
  String? _aadharFrontUrl;
  String? _aadharBackUrl;
  String? _panUrl;

  @override
  void initState() {
    super.initState();
    _prefillExistingData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.requestPermissions();
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _prefillExistingData() async {
    final userId = currentUserId;
    if (userId == null) {
      setState(() => _isLoading = false);
      return;
    }
    try {
      final data = await Supabase.instance.client
          .from('owner_details')
          .select('owner_name, phone, city, pan_url, aadhar_url, kyc_config')
          .eq('id', userId)
          .maybeSingle();
      if (mounted && data != null) {
        _nameCtrl.text = data['owner_name'] ?? '';
        final rawPhone = (data['phone'] ?? '').toString().trim();
        _phoneCtrl.text = rawPhone.replaceFirst(RegExp(r'^\+91'), '');
        final pan = (data['pan_url'] as String?)?.trim();
        final kyc = data['kyc_config'];
        final frontFromKyc = kyc is Map
            ? (kyc['aadhar_front_url'] as String?)?.trim()
            : null;
        final frontFromCol = (data['aadhar_url'] as String?)?.trim();
        final backFromKyc = kyc is Map
            ? (kyc['aadhar_back_url'] as String?)?.trim()
            : null;
        _panUrl = (pan != null && pan.isNotEmpty) ? pan : null;
        _aadharFrontUrl = (frontFromKyc != null && frontFromKyc.isNotEmpty)
            ? frontFromKyc
            : ((frontFromCol != null && frontFromCol.isNotEmpty)
                  ? frontFromCol
                  : null);
        _aadharBackUrl = (backFromKyc != null && backFromKyc.isNotEmpty)
            ? backFromKyc
            : null;
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  void _setSelectedDoc(
    _RegDocType docType, {
    File? file,
    Uint8List? bytes,
    String? fileName,
    String? existingUrl,
  }) {
    setState(() {
      switch (docType) {
        case _RegDocType.aadharFront:
          _aadharFrontFile = file;
          _aadharFrontBytes = bytes;
          _aadharFrontName = fileName;
          _aadharFrontUrl = existingUrl;
          break;
        case _RegDocType.aadharBack:
          _aadharBackFile = file;
          _aadharBackBytes = bytes;
          _aadharBackName = fileName;
          _aadharBackUrl = existingUrl;
          break;
        case _RegDocType.pan:
          _panFile = file;
          _panBytes = bytes;
          _panName = fileName;
          _panUrl = existingUrl;
          break;
      }
    });
  }

  void _deleteDoc(_RegDocType docType) {
    _setSelectedDoc(docType);
  }

  Future<void> _pickFile(_RegDocType docType) async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () async {
                Navigator.pop(ctx);
                final img = await ImagePicker().pickImage(
                  source: ImageSource.camera,
                  imageQuality: 70,
                );
                if (img != null) {
                  final bytes = await img.readAsBytes();
                  _setSelectedDoc(
                    docType,
                    file: kIsWeb ? null : File(img.path),
                    bytes: bytes,
                    fileName: img.name,
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () async {
                Navigator.pop(ctx);
                final img = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 70,
                );
                if (img != null) {
                  final bytes = await img.readAsBytes();
                  _setSelectedDoc(
                    docType,
                    file: kIsWeb ? null : File(img.path),
                    bytes: bytes,
                    fileName: img.name,
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('PDF Document'),
              onTap: () async {
                Navigator.pop(ctx);
                final result = await FilePicker.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['pdf'],
                  withData: true,
                );
                if (result != null && result.files.isNotEmpty) {
                  final picked = result.files.single;
                  final file = (!kIsWeb && picked.path != null)
                      ? File(picked.path!)
                      : null;
                  final bytes = picked.bytes ??
                      (file != null ? await file.readAsBytes() : null);
                  if (bytes != null) {
                    _setSelectedDoc(
                      docType,
                      file: file,
                      bytes: bytes,
                      fileName: picked.name,
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _fileExtension(String? name, File? file) {
    final target = name ?? file?.path.split(RegExp(r'[/\\]')).last ?? '';
    final dot = target.lastIndexOf('.');
    if (dot > 0 && dot < target.length - 1) {
      return target.substring(dot + 1).toLowerCase();
    }
    return 'jpg';
  }

  String _contentTypeFor(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'pdf':
        return 'application/pdf';
      default:
        return 'image/jpeg';
    }
  }

  Future<String> _uploadDoc({
    required File? file,
    required Uint8List? bytes,
    required String? fileName,
    required String? existingUrl,
    required String docKey,
  }) async {
    if (file == null && bytes == null) {
      if (existingUrl != null && existingUrl.isNotEmpty) {
        return existingUrl;
      }
      throw Exception('Please upload $docKey.');
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw Exception('Not authenticated. Please log in again.');
    }

    final fileBytes = bytes ?? await file!.readAsBytes();
    if (fileBytes.isEmpty) {
      throw Exception('Selected $docKey file is empty.');
    }

    final ext = _fileExtension(fileName, file);
    final uploadPath =
        '$uid/kyc/${docKey}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    final supabase = Supabase.instance.client;
    await supabase.storage
        .from('venue_media')
        .uploadBinary(
          uploadPath,
          fileBytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _contentTypeFor(ext),
          ),
        );

    return supabase.storage.from('venue_media').getPublicUrl(uploadPath);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final hasAadharFront =
        _aadharFrontFile != null ||
        _aadharFrontBytes != null ||
        (_aadharFrontUrl?.isNotEmpty ?? false);
    final hasAadharBack =
        _aadharBackFile != null ||
        _aadharBackBytes != null ||
        (_aadharBackUrl?.isNotEmpty ?? false);
    final hasPan =
        _panFile != null ||
        _panBytes != null ||
        (_panUrl?.isNotEmpty ?? false);

    if (!hasAadharFront || !hasAadharBack || !hasPan) {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        title: const Text('Documents Required'),
        description: const Text(
          'Please upload Aadhar Front, Aadhar Back, and PAN Card.',
        ),
        autoCloseDuration: const Duration(seconds: 4),
      );
      return;
    }

    setState(() => _isUploading = true);
    try {
      final aadharFrontUrl = await _uploadDoc(
        file: _aadharFrontFile,
        bytes: _aadharFrontBytes,
        fileName: _aadharFrontName,
        existingUrl: _aadharFrontUrl,
        docKey: 'aadhar_front',
      );
      final aadharBackUrl = await _uploadDoc(
        file: _aadharBackFile,
        bytes: _aadharBackBytes,
        fileName: _aadharBackName,
        existingUrl: _aadharBackUrl,
        docKey: 'aadhar_back',
      );
      final panUrl = await _uploadDoc(
        file: _panFile,
        bytes: _panBytes,
        fileName: _panName,
        existingUrl: _panUrl,
        docKey: 'pan',
      );

      if (!mounted) return;
      await context.read<AuthCubit>().saveStep1(
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        city: '',
        panUrl: panUrl,
        aadharUrl: aadharFrontUrl,
        aadharBackUrl: aadharBackUrl,
      );
    } catch (e) {
      if (mounted) {
        toastification.show(
          context: context,
          type: ToastificationType.error,
          title: const Text('Upload Failed'),
          description: Text(e.toString().replaceFirst('Exception: ', '')),
          autoCloseDuration: const Duration(seconds: 5),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthStep2Required) {
          Navigator.pushReplacementNamed(context, '/onboarding/step2');
        } else if (state is AuthStep3Required) {
          Navigator.pushReplacementNamed(context, '/onboarding/step3');
        } else if (state is AuthPendingApproval) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/pending-approval',
            (r) => false,
          );
        } else if (state is AuthSuccess) {
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/dashboard',
            (r) => false,
          );
        } else if (state is AuthLocationRequired || state is AuthGroundRequired) {
          AuthNavigationHelper.navigateForAuthState(context, state);
        } else if (state is AuthError) {
          toastification.show(
            context: context,
            type: ToastificationType.error,
            title: const Text('Error'),
            description: Text(state.message),
            autoCloseDuration: const Duration(seconds: 4),
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.bgLight,
        body: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryDarkGreen,
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSizes.xl),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: AppSizes.lg),
                        buildOnboardingHeader(
                          currentStep: 1,
                          onBack: () async {
                            await context.read<AuthCubit>().logout();
                            if (!context.mounted) return;
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/',
                              (route) => false,
                            );
                          },
                        ),
                        const SizedBox(height: AppSizes.xl),
                        const AppText(
                          text: 'Personal Details',
                          size: 24,
                          weight: FontWeight.w700,
                        ),
                        const SizedBox(height: AppSizes.xs),
                        const AppText(
                          text:
                              'Tell us about yourself so we can get you started.',
                          size: 14,
                          color: AppColors.textSecondaryLight,
                        ),
                        const SizedBox(height: AppSizes.xxl),
                        AppTextField(
                          label: 'Full Name',
                          controller: _nameCtrl,
                          prefixIcon: Icons.person_outline,
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Full name is required'
                              : null,
                        ),
                        const SizedBox(height: AppSizes.md),
                        AppTextField(
                          label: 'Phone Number',
                          controller: _phoneCtrl,
                          prefixIcon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Phone is required';
                            }
                            final digits = v.trim();
                            if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
                              return 'Enter a valid 10-digit number starting with 6-9';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSizes.xl),
                        const AppText(
                          text: 'KYC Documents (Photo or PDF)',
                          size: 14,
                          weight: FontWeight.w600,
                        ),
                        const SizedBox(height: AppSizes.md),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDocCard(
                                label: 'Aadhar Front',
                                file: _aadharFrontFile,
                                bytes: _aadharFrontBytes,
                                fileName: _aadharFrontName,
                                existingUrl: _aadharFrontUrl,
                                onPick: () => _pickFile(_RegDocType.aadharFront),
                                onDelete: () =>
                                    _deleteDoc(_RegDocType.aadharFront),
                              ),
                            ),
                            const SizedBox(width: AppSizes.md),
                            Expanded(
                              child: _buildDocCard(
                                label: 'Aadhar Back',
                                file: _aadharBackFile,
                                bytes: _aadharBackBytes,
                                fileName: _aadharBackName,
                                existingUrl: _aadharBackUrl,
                                onPick: () => _pickFile(_RegDocType.aadharBack),
                                onDelete: () =>
                                    _deleteDoc(_RegDocType.aadharBack),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSizes.md),
                        SizedBox(
                          width: double.infinity,
                          child: _buildDocCard(
                            label: 'PAN Card',
                            file: _panFile,
                            bytes: _panBytes,
                            fileName: _panName,
                            existingUrl: _panUrl,
                            onPick: () => _pickFile(_RegDocType.pan),
                            onDelete: () => _deleteDoc(_RegDocType.pan),
                          ),
                        ),
                        const SizedBox(height: AppSizes.xxl),
                        BlocBuilder<AuthCubit, AuthState>(
                          builder: (context, state) => AppButton(
                            title: 'Continue',
                            isLoading: _isUploading || state is AuthLoading,
                            onTap: _submit,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildDocCard({
    required String label,
    required File? file,
    required Uint8List? bytes,
    required String? fileName,
    required String? existingUrl,
    required VoidCallback onPick,
    required VoidCallback onDelete,
  }) {
    final hasLocal = file != null || bytes != null;
    final hasRemote = !hasLocal && existingUrl != null && existingUrl.isNotEmpty;
    final hasDoc = hasLocal || hasRemote;

    final lowerName =
        (fileName ?? file?.path ?? existingUrl ?? '').toLowerCase();
    final isPdf = lowerName.contains('.pdf');

    return GestureDetector(
      onTap: onPick,
      child: Container(
        height: 132,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasDoc ? AppColors.primaryDarkGreen : AppColors.borderLight,
            width: 2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: hasDoc
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isPdf)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.picture_as_pdf,
                              color: AppColors.primaryDarkGreen,
                              size: 32,
                            ),
                            const SizedBox(height: 6),
                            AppText(
                              text: fileName ?? '$label PDF',
                              size: 12,
                              weight: FontWeight.w600,
                              color: AppColors.primaryDarkGreen,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      )
                    else if (bytes != null)
                      Image.memory(bytes, fit: BoxFit.cover)
                    else if (file != null)
                      Image.file(file, fit: BoxFit.cover)
                    else
                      Image.network(
                        existingUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.insert_drive_file_outlined,
                            color: AppColors.primaryDarkGreen,
                            size: 32,
                          ),
                        ),
                      ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _docActionBtn(
                            icon: Icons.edit_rounded,
                            tooltip: 'Edit $label',
                            bgColor: Colors.black.withValues(alpha: 0.65),
                            onTap: onPick,
                          ),
                          const SizedBox(width: 6),
                          _docActionBtn(
                            icon: Icons.delete_outline_rounded,
                            tooltip: 'Delete $label',
                            bgColor: Colors.red.shade600.withValues(alpha: 0.9),
                            onTap: onDelete,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.upload_file,
                      color: AppColors.textSecondaryLight,
                      size: 30,
                    ),
                    const SizedBox(height: 6),
                    AppText(
                      text: label,
                      size: 13,
                      weight: FontWeight.w600,
                      color: AppColors.textPrimaryLight,
                    ),
                    const SizedBox(height: 2),
                    const AppText(
                      text: 'Photo or PDF',
                      size: 11,
                      color: AppColors.textSecondaryLight,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _docActionBtn({
    required IconData icon,
    required String tooltip,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: bgColor,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
      ),
    );
  }
}
