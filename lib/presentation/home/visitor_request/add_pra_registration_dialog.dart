// ignore_for_file: unused_import, unused_local_variable, unused_element, use_build_context_synchronously, sized_box_for_whitespace, unnecessary_underscores, unnecessary_import, unnecessary_null_comparison, curly_braces_in_flow_control_structures, unused_element_parameter, deprecated_member_use
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import '../../../../core/constants/colors.dart';
import '../../../../core/helper/responsive_helper.dart';
import '../../../../core/components/custom_date_time_picker.dart';
import '../../../../core/components/buttons.dart';
import '../../../../core/gen/assets.gen.dart';
import '../../../../data/datasources/api_service.dart';
import '../../../../data/models/access_pass_model.dart';
import '../../../../data/models/visitor_type_model.dart';
import 'controllers/pra_registration_controller.dart';

/// Entry point to display the Walk-In / Create Invitation dialog
Future<bool?> showAddPraRegistrationDialog(
  BuildContext context, {
  AccessPassModel? duplicateData,
  List<Map<String, dynamic>>? subVisitors,
}) async {
  Get.delete<PraRegistrationController>(force: true);
  final ctrl = Get.put(PraRegistrationController());

  if (duplicateData != null) {
    await ctrl.autofillFromAccessPass(duplicateData, subVisitors: subVisitors);
  }

  if (!context.mounted) return null;

  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _AddPraRegistrationDialog(),
  );
}

Future<bool> _showExitConfirmation(
  BuildContext context,
  PraRegistrationController controller,
) async {
  final hasData = controller.hasChanges;
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rw(context, 20)),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: rw(context, 32),
        vertical: rh(context, 24),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          rw(context, 20),
          rh(context, 24),
          rw(context, 20),
          rh(context, 20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: rw(context, 54),
              height: rw(context, 54),
              decoration: BoxDecoration(
                color: hasData ? const Color(0xFFFEF2F2) : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasData ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
                size: rw(context, 28),
                color: hasData ? const Color(0xFFDC2626) : const Color(0xFF475569),
              ),
            ),
            SizedBox(height: rh(context, 16)),
            Text(
              hasData ? 'Discard Progress?' : 'Close Form?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: rfs(context, 18),
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            SizedBox(height: rh(context, 8)),
            Text(
              hasData
                  ? 'Are you sure you want to close this form? Your progress will be lost.'
                  : 'Are you sure you want to close this form?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: rfs(context, 13.5),
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            SizedBox(height: rh(context, 22)),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: rh(context, 42),
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        backgroundColor: const Color(0xFFF8FAFC),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(rw(context, 10)),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(
                        'No',
                        style: TextStyle(
                          fontSize: rfs(context, 14),
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: rw(context, 12)),
                Expanded(
                  child: SizedBox(
                    height: rh(context, 42),
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(rw(context, 10)),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(
                        hasData ? 'Yes, Continue' : 'Yes, Close',
                        style: TextStyle(
                          fontSize: rfs(context, 14),
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

class _AddPraRegistrationDialog extends StatelessWidget {
  const _AddPraRegistrationDialog();

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<PraRegistrationController>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (ctrl.isSubmitting.value) return;
        final shouldExit = await _showExitConfirmation(context, ctrl);
        if (shouldExit && context.mounted) {
          ctrl.resetFields();
          Navigator.of(context).pop();
        }
      },
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rw(context, 16)),
        ),
        insetPadding: EdgeInsets.symmetric(
          horizontal: rw(context, 14),
          vertical: rh(context, 20),
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.90,
          child: Obx(() {
            final step = ctrl.currentStep.value;
            final _ = ctrl.formUpdateTrigger.value;

            return Column(
              children: [
                // ── Header ──────────────────────────────────────────
                _DialogHeader(controller: ctrl),

                // ── Step Content ────────────────────────────────────
                Expanded(
                  child: Container(
                    color: const Color(0xFFF8FAFC),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: rw(context, 16),
                        vertical: rh(context, 16),
                      ),
                      child: _buildStepContent(context, ctrl, step),
                    ),
                  ),
                ),

                // ── Footer Navigation ───────────────────────────────
                _BottomNav(controller: ctrl),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildStepContent(
    BuildContext context,
    PraRegistrationController ctrl,
    int step,
  ) {
    if (step == 1) return _Step1UserType(controller: ctrl);
    if (step == 2) return _Step2VisitorInfo(controller: ctrl);
    if (step == 3) return _Step3PurposeVisit(controller: ctrl);

    // Dynamic steps based on visitor type configuration
    if (ctrl.hasVehicleStep && step == ctrl.vehicleStepIndex) {
      return _Step4VehicleInfo(controller: ctrl);
    }
    if (ctrl.hasSelfieStep && step == ctrl.selfieStepIndex) {
      return _Step5SelfieImage(controller: ctrl);
    }
    if (ctrl.hasKtpStep && step == ctrl.ktpStepIndex) {
      return _Step6KtpImage(controller: ctrl);
    }

    return const SizedBox.shrink();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DIALOG HEADER: Title + Stepper (when step >= 1) + Close Button
// ─────────────────────────────────────────────────────────────────────────────

class _DialogHeader extends StatelessWidget {
  final PraRegistrationController controller;
  const _DialogHeader({required this.controller});

  @override
  Widget build(BuildContext context) {
    final step = controller.currentStep.value;
    final titles = controller.dynamicStepTitles;
    final currentTitle = step > 0 && step <= titles.length
        ? titles[step - 1]
        : 'Create Invitation';

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Title Bar (Centered title matching Create Share Link)
          Padding(
            padding: EdgeInsets.fromLTRB(
              rw(context, 16),
              rh(context, 12),
              rw(context, 10),
              rh(context, 10),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: Text(
                    'Create Invitation',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: rfs(context, 17),
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      if (controller.isSubmitting.value) return;
                      final shouldExit =
                          await _showExitConfirmation(context, controller);
                      if (shouldExit && context.mounted) {
                        controller.resetFields();
                        Navigator.of(context).pop();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Stepper: Bubbles & Connecting Lines
          Container(
            color: const Color(0xFFFAFCFF),
            padding: EdgeInsets.symmetric(
              horizontal: rw(context, 12),
              vertical: rh(context, 10),
            ),
            child: Column(
              children: [
                // Stepper Bubbles & Connecting Lines
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(titles.length * 2 - 1, (index) {
                      if (index.isOdd) {
                        final stepBefore = (index ~/ 2) + 1;
                        final stepAfter = stepBefore + 1;
                        final isGroup = controller.isGroup.value == true;

                        final isSelfieStepAfter =
                            controller.hasSelfieStep && stepAfter == controller.selfieStepIndex;
                        final isKtpStepAfter =
                            controller.hasKtpStep && stepAfter == controller.ktpStepIndex;

                        final bool isAfterPhotoCompleted;
                        if (isSelfieStepAfter) {
                          isAfterPhotoCompleted = isGroup
                              ? (controller.groupVisitors.isNotEmpty &&
                                  controller.groupVisitors.every((v) => v.selfieImage.value != null))
                              : (controller.selfieImage.value != null);
                        } else if (isKtpStepAfter) {
                          isAfterPhotoCompleted = isGroup
                              ? (controller.groupVisitors.isNotEmpty &&
                                  controller.groupVisitors.every((v) => v.ktpImage.value != null))
                              : (controller.ktpImage.value != null);
                        } else {
                          isAfterPhotoCompleted = false;
                        }

                        final isConnectorCompleted = stepBefore < step ||
                            (isAfterPhotoCompleted &&
                                stepAfter <= controller.maxStepReached.value);
                        return Container(
                          width: rw(context, 28),
                          height: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          color: isConnectorCompleted
                              ? AppColors.primary500
                              : const Color(0xFFCBD5E1),
                        );
                      }

                      final stepNum = (index ~/ 2) + 1;
                      final isCurrent = step == stepNum;

                      // Check if photo is uploaded (Selfie & KTP, Single & Group)
                      final isGroup = controller.isGroup.value == true;
                      final isSelfieStep =
                          controller.hasSelfieStep && stepNum == controller.selfieStepIndex;
                      final isKtpStep =
                          controller.hasKtpStep && stepNum == controller.ktpStepIndex;

                      // Single: photo must be uploaded.
                      // Group: ALL visitors in group must have uploaded photo.
                      final bool hasSelfieCompleted = isGroup
                          ? (controller.groupVisitors.isNotEmpty &&
                              controller.groupVisitors.every((v) => v.selfieImage.value != null))
                          : (controller.selfieImage.value != null);

                      final bool hasKtpCompleted = isGroup
                          ? (controller.groupVisitors.isNotEmpty &&
                              controller.groupVisitors.every((v) => v.ktpImage.value != null))
                          : (controller.ktpImage.value != null);

                      final bool isCompleted;
                      if (isSelfieStep) {
                        isCompleted = hasSelfieCompleted;
                      } else if (isKtpStep) {
                        isCompleted = hasKtpCompleted;
                      } else {
                        isCompleted = stepNum < step ||
                            (stepNum <= controller.maxStepReached.value &&
                                controller.isStepValid(stepNum) &&
                                !isCurrent);
                      }
                      final canJump = controller.canJumpToStep(stepNum);

                      return GestureDetector(
                        onTap: canJump ? () => controller.goToStep(stepNum) : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCurrent || isCompleted
                                ? AppColors.primary500
                                : (canJump
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFFCBD5E1)),
                          ),
                          child: Center(
                            child: isCompleted
                                ? const Icon(
                                    Icons.check,
                                    size: 14,
                                    color: Colors.white,
                                  )
                                : Text(
                                    '$stepNum',
                                    style: TextStyle(
                                      fontSize: rfs(context, 12),
                                      fontWeight: isCurrent
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                vSpace(context, 8),

                // Current Step Title Indicator Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary500.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    titles.length > 1
                        ? 'Step $step of ${titles.length}: $currentTitle'
                        : 'Step $step: $currentTitle',
                    style: TextStyle(
                      fontSize: rfs(context, 12),
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 1: USER TYPE
// ─────────────────────────────────────────────────────────────────────────────

class _Step1UserType extends StatelessWidget {
  final PraRegistrationController controller;
  const _Step1UserType({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(context, 'Visitor Type', isRequired: true),
          vSpace(context, 8),

          if (controller.visitorTypes.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: controller.visitorTypes.map((type) {
                final isSelected = controller.selectedVisitorTypeId.value == type.id;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => controller.onSelectVisitorType(type.id, type.name),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: rw(context, 12),
                      vertical: rh(context, 10),
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFEFF6FF) : Colors.white,
                      border: Border.all(
                        color: isSelected ? AppColors.primary500 : const Color(0xFFCBD5E1),
                        width: isSelected ? 1.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          size: 16,
                          color: isSelected ? AppColors.primary500 : const Color(0xFF94A3B8),
                        ),
                        hSpace(context, 8),
                        Text(
                          type.name,
                          style: TextStyle(
                            fontSize: rfs(context, 12.5),
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? AppColors.primary500 : const Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            )
          else if (controller.isLoadingTypes.value)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(
                2,
                (index) => Container(
                  width: rw(context, index == 0 ? 120 : 100),
                  height: rh(context, 38),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: EdgeInsets.symmetric(vertical: rh(context, 8)),
              child: Row(
                children: [
                  Text(
                    'No visitor types available.',
                    style: TextStyle(
                      fontSize: rfs(context, 12),
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  hSpace(context, 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => controller.fetchVisitorTypes(),
                    icon: const Icon(Icons.refresh, size: 14),
                    label: Text(
                      'Retry',
                      style: TextStyle(fontSize: rfs(context, 12)),
                    ),
                  ),
                ],
              ),
            ),

          vSpace(context, 20),

          _buildSectionHeader(context, 'Select Status Visitor', isRequired: true),
          vSpace(context, 4),
          Text(
            'Is this visit for one or more than one visitor?',
            style: TextStyle(
              fontSize: rfs(context, 12),
              color: const Color(0xFF64748B),
            ),
          ),
          vSpace(context, 10),

          // Status Cards: Single vs Group
          Row(
            children: [
              Expanded(
                child: _buildStatusCard(
                  context,
                  title: 'Single',
                  icon: Icons.person_outline_rounded,
                  isSelected: controller.isGroup.value == false,
                  onTap: () {
                    controller.isGroup.value = false;
                    controller.updateForm();
                  },
                ),
              ),
              hSpace(context, 12),
              Expanded(
                child: _buildStatusCard(
                  context,
                  title: 'Group',
                  icon: Icons.groups_outlined,
                  isSelected: controller.isGroup.value == true,
                  onTap: () {
                    controller.isGroup.value = true;
                    controller.updateForm();
                  },
                ),
              ),
            ],
          ),

          // Group mode additional inputs: Group Name & Group Code
          if (controller.isGroup.value == true) ...[
            vSpace(context, 18),
            Container(
              padding: EdgeInsets.all(rw(context, 14)),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(rw(context, 12)),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel(context, 'Group Name', isRequired: true),
                  vSpace(context, 6),
                  _buildTextInputField(
                    context,
                    controller: controller.groupNameCtrl,
                    hintText: 'Enter group name (e.g. Bank Indonesia Delegation)',
                    onChanged: (val) {
                      controller.groupName.value = val;
                      controller.updateForm();
                    },
                  ),
                  vSpace(context, 12),
                  _buildFieldLabel(context, 'Group Code', isRequired: false),
                  vSpace(context, 6),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: rw(context, 12),
                      vertical: rh(context, 11),
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Text(
                      controller.groupCode.value,
                      style: TextStyle(
                        fontSize: rfs(context, 13),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF334155),
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _buildStatusCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: rw(context, 14),
          vertical: rh(context, 12),
        ),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : Colors.white,
          border: Border.all(
            color: isSelected ? AppColors.primary500 : const Color(0xFFCBD5E1),
            width: isSelected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppColors.primary500 : const Color(0xFF64748B),
            ),
            hSpace(context, 8),
            Text(
              title,
              style: TextStyle(
                fontSize: rfs(context, 13),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? AppColors.primary500 : const Color(0xFF1E293B),
              ),
            ),
            hSpace(context, 6),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 16,
              color: isSelected ? AppColors.primary500 : const Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED NOTICE BANNER (Matching Web UI)
// ─────────────────────────────────────────────────────────────────────────────
Widget _buildRequiredNoticeBanner(BuildContext context) {
  return Container(
    padding: EdgeInsets.symmetric(
      horizontal: rw(context, 12),
      vertical: rh(context, 10),
    ),
    decoration: BoxDecoration(
      color: const Color(0xFFEFF6FF),
      borderRadius: BorderRadius.circular(rw(context, 8)),
      border: Border.all(color: const Color(0xFFBFDBFE)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          color: const Color(0xFF2563EB),
          size: rw(context, 18),
        ),
        hSpace(context, 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  text: 'Required Fields',
                  style: TextStyle(
                    fontSize: rfs(context, 12.5),
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1E3A8A),
                  ),
                  children: const [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              vSpace(context, 2),
              Text(
                'Please make sure all fields marked with * are completed before continue',
                style: TextStyle(
                  fontSize: rfs(context, 11),
                  color: const Color(0xFF3B82F6),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 2: VISITOR INFORMATION
// ─────────────────────────────────────────────────────────────────────────────

class _Step2VisitorInfo extends StatelessWidget {
  final PraRegistrationController controller;
  const _Step2VisitorInfo({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = controller.formUpdateTrigger.value;
      if (controller.isGroup.value == true) {
        return _buildGroupVisitorInfo(context);
      }
      return _buildSingleVisitorInfo(context);
    });
  }

  Widget _buildSearchBox(
    BuildContext context, {
    required String hint,
    required TextEditingController controller,
    required bool isOpen,
    required List<Map<String, dynamic>> items,
    bool isLoading = false,
    required VoidCallback onToggleOpen,
    required ValueChanged<String> onChanged,
    required ValueChanged<Map<String, dynamic>> onSelect,
    required VoidCallback onClear,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            onTap: onToggleOpen,
            style: TextStyle(
              fontSize: rfs(context, 13),
              color: const Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: TextStyle(
                color: const Color(0xFF94A3B8),
                fontSize: rfs(context, 13),
              ),
              prefixIconConstraints: BoxConstraints(
                minWidth: rw(context, 38),
                minHeight: rh(context, 44),
              ),
              prefixIcon: Padding(
                padding: EdgeInsets.only(
                  left: rw(context, 12),
                  right: rw(context, 8),
                ),
                child: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
              ),
              suffixIconConstraints: BoxConstraints(
                minWidth: rw(context, 36),
                minHeight: rh(context, 44),
              ),
              suffixIcon: Padding(
                padding: EdgeInsets.only(right: rw(context, 8)),
                child: controller.text.isNotEmpty
                    ? IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.close, size: 16, color: Color(0xFF64748B)),
                        onPressed: onClear,
                      )
                    : IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                          size: 20,
                          color: const Color(0xFF64748B),
                        ),
                        onPressed: onToggleOpen,
                      ),
              ),
              contentPadding: EdgeInsets.symmetric(
                vertical: rh(context, 12),
              ),
              border: InputBorder.none,
            ),
          ),
        ),

        // Search results dropdown overlay box
        if (isOpen) ...[
          vSpace(context, 4),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            elevation: 3,
            shadowColor: Colors.black.withValues(alpha: 0.12),
            child: Container(
              constraints: const BoxConstraints(maxHeight: 200),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: isLoading && items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                      child: Center(
                        child: Text(
                          'Loading...',
                          style: TextStyle(
                            fontSize: rfs(context, 12),
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                    )
                  : items.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                          child: Center(
                            child: Text(
                              controller.text.trim().isEmpty
                                  ? 'No visitors registered yet'
                                  : 'No results found matching "${controller.text.trim()}"',
                              style: TextStyle(
                                fontSize: rfs(context, 12),
                                color: const Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: items.take(15).length,
                          separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                          itemBuilder: (ctx, i) {
                            final it = items[i];
                            final name = (it['name'] ?? it['visitor_name'] ?? '').toString().trim();
                            final email = (it['email'] ?? '').toString().trim();
                            final phone = (it['phone'] ?? '').toString().trim();
                            final subText = email.isNotEmpty ? email : phone;

                            return ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: rw(ctx, 12),
                                vertical: rh(ctx, 2),
                              ),
                              title: Text(
                                name,
                                style: TextStyle(
                                  fontSize: rfs(ctx, 13),
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              subtitle: subText.isNotEmpty
                                  ? Text(
                                      subText,
                                      style: TextStyle(
                                        fontSize: rfs(ctx, 11),
                                        color: const Color(0xFF64748B),
                                      ),
                                    )
                                  : null,
                              onTap: () => onSelect(it),
                            );
                          },
                        ),
            ),
          ),
        ],
      ],
    );
  }

  // ── Single Mode ───────────────────────────────────────────────────────────
  Widget _buildSingleVisitorInfo(BuildContext context) {
    final hasEmployeeField = controller.hasVisitorInfoField('is_employee');
    final isEmployeeMode = hasEmployeeField && controller.isEmployee.value == true;
    final searchList = isEmployeeMode
        ? controller.filteredEmployees
        : controller.filteredVisitors;
    final roles = controller.getRolesForSelectedType();
    final fields = controller.getVisitorInfoFormFields();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Required Notice Banner (Matching Web)
        _buildRequiredNoticeBanner(context),
        vSpace(context, 14),

        // 2. Search Box
        _buildSearchBox(
          context,
          hint: isEmployeeMode ? 'Search Employee' : 'Search Visitor',
          controller: controller.singleSearchCtrl,
          isOpen: controller.singleIsSearchOpen.value,
          items: searchList,
          isLoading: isEmployeeMode
              ? controller.isLoadingEmployees.value
              : controller.isLoadingVisitors.value,
          onToggleOpen: () {
            controller.singleIsSearchOpen.value = !controller.singleIsSearchOpen.value;
            controller.updateForm();
          },
          onChanged: (val) {
            controller.singleIsSearchOpen.value = true;
            controller.updateForm();
          },
          onSelect: (item) {
            controller.onSingleSelect(item);
          },
          onClear: () {
            controller.clearSingle();
          },
        ),
        vSpace(context, 16),

        // 3. Dynamic Form Fields in Exact Sequence from Backend
        ...fields.map((f) => _buildSingleFormField(context, f, roles)),
      ],
    );
  }

  Widget _buildSingleFormField(
    BuildContext context,
    Map<String, dynamic> f,
    List<String> roles,
  ) {
    final remarks = (f['remarks'] ?? '').toString().toLowerCase().trim();
    final rawLabel = (f['long_display_text'] ?? f['short_name'] ?? remarks).toString().trim();
    final isMandatory = f['mandatory'] == true;
    final rawOptions = f['multiple_option_fields'] as List<dynamic>? ?? [];
    final optionItems = controller.parseMultipleOptions(rawOptions);
    final options = optionItems.map((o) => o['name']!).toList();

    // 1. Are you Employee? Radio
    if (remarks == 'is_employee') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Are you Employee?', isRequired: isMandatory),
            vSpace(context, 6),
            Row(
              children: [
                _buildRadioOption(
                  context,
                  label: 'Yes',
                  isSelected: controller.isEmployee.value == true,
                  onTap: () {
                    controller.isEmployee.value = true;
                    controller.clearSingle();
                  },
                ),
                hSpace(context, 20),
                _buildRadioOption(
                  context,
                  label: 'No',
                  isSelected: controller.isEmployee.value == false,
                  onTap: () {
                    controller.isEmployee.value = false;
                    controller.clearSingle();
                  },
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 2. Visitor Role Selector
    if (remarks == 'visitor_role' || remarks == 'role') {
      if (roles.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Visitor Role', isRequired: isMandatory),
            vSpace(context, 6),
            _buildDropdownField<String>(
              context,
              hintText: 'Select Visitor Role',
              value: controller.selectedVisitorRole.value.isNotEmpty
                  ? controller.selectedVisitorRole.value
                  : roles.first,
              items: roles
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  controller.selectedVisitorRole.value = val;
                  controller.updateForm();
                }
              },
            ),
          ],
        ),
      );
    }

    // 3. Fullname
    if (remarks == 'name') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Fullname', isRequired: isMandatory),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: controller.nameCtrl,
              hintText: 'Enter your fullname',
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 4. Email
    if (remarks == 'email') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Email', isRequired: isMandatory),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: controller.emailCtrl,
              hintText: 'Example: name@gmail.com',
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 5. Identity Type (Options radio: display label NIK/KTA/NRP/NIP, store backend UUID/value)
    if (remarks == 'identity_type' || (optionItems.isNotEmpty && (remarks.contains('identity') || remarks.contains('type')))) {
      final opts = optionItems.isNotEmpty
          ? optionItems
          : [
              {'value': 'NIK', 'name': 'NIK'},
              {'value': 'KTA', 'name': 'KTA'},
              {'value': 'NRP', 'name': 'NRP'},
              {'value': 'NIP', 'name': 'NIP'},
            ];
      final defaultIdVal = controller.getDefaultOptionValue(
        opts,
        remarks: 'identity_type',
      );
      final ctrl = controller.singleExtraControllers.putIfAbsent(
        'identity_type',
        () => TextEditingController(text: defaultIdVal),
      );
      if (ctrl.text.trim().isEmpty) {
        ctrl.text = defaultIdVal;
      } else {
        ctrl.text = controller.resolveOptionValue(rawOptions, ctrl.text);
      }

      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Identity Type', isRequired: isMandatory),
            vSpace(context, 8),
            Wrap(
              spacing: rw(context, 16),
              runSpacing: rh(context, 8),
              children: opts.map((opt) {
                final val = opt['value']!;
                final label = opt['name']!;
                final currentLower = ctrl.text.trim().toLowerCase();
                final isSelected = currentLower == val.toLowerCase() || currentLower == label.toLowerCase();
                return _buildRadioOption(
                  context,
                  label: label,
                  isSelected: isSelected,
                  onTap: () {
                    ctrl.text = val;
                    controller.updateForm();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      );
    }

    // 6. Identity ID
    if (remarks == 'identity_id' || remarks == 'indentity_id') {
      return _buildIdentityIdField(
        context,
        label: rawLabel.isNotEmpty ? rawLabel : 'Identity ID',
        isRequired: isMandatory,
        textController: controller.identityIdCtrl,
        onChanged: (_) => controller.updateForm(),
      );
    }

    // 7. Phone
    if (remarks == 'phone') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Phone', isRequired: isMandatory),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: controller.phoneCtrl,
              hintText: 'Enter your phone',
              keyboardType: TextInputType.phone,
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 8. Department / Organization / Company
    if (remarks == 'organization' || remarks == 'company') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(
              context,
              rawLabel.isNotEmpty ? rawLabel : 'Department/Organization/Company',
              isRequired: isMandatory,
            ),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: controller.organizationCtrl,
              hintText: 'Enter your department/organization/company',
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 9. Generic options (Radio if <= 4, Dropdown if > 4)
    if (optionItems.isNotEmpty) {
      final ctrl = controller.singleExtraControllers.putIfAbsent(
        remarks,
        () => TextEditingController(text: optionItems.first['value']!),
      );
      if (ctrl.text.trim().isEmpty) {
        ctrl.text = optionItems.first['value']!;
      } else {
        ctrl.text = controller.resolveOptionValue(rawOptions, ctrl.text);
      }

      if (optionItems.length <= 4) {
        return Padding(
          padding: EdgeInsets.only(bottom: rh(context, 14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel(context, rawLabel, isRequired: isMandatory),
              vSpace(context, 8),
              Wrap(
                spacing: rw(context, 16),
                runSpacing: rh(context, 8),
                children: optionItems.map((opt) {
                  final val = opt['value']!;
                  final label = opt['name']!;
                  final currentLower = ctrl.text.trim().toLowerCase();
                  final isSelected = currentLower == val.toLowerCase() || currentLower == label.toLowerCase();
                  return _buildRadioOption(
                    context,
                    label: label,
                    isSelected: isSelected,
                    onTap: () {
                      ctrl.text = val;
                      controller.updateForm();
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      } else {
        final selectedVal = optionItems.any((o) => o['value'] == ctrl.text)
            ? ctrl.text
            : optionItems.first['value']!;
        return Padding(
          padding: EdgeInsets.only(bottom: rh(context, 14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel(context, rawLabel, isRequired: isMandatory),
              vSpace(context, 6),
              _buildDropdownField<String>(
                context,
                hintText: 'Select $rawLabel',
                value: selectedVal,
                items: optionItems
                    .map((opt) => DropdownMenuItem(value: opt['value']!, child: Text(opt['name']!)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    ctrl.text = val;
                    controller.updateForm();
                  }
                },
              ),
            ],
          ),
        );
      }
    }

    // 10. Fallback generic text input
    final ctrl = controller.singleExtraControllers.putIfAbsent(
      remarks,
      () => TextEditingController(),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: rh(context, 14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFieldLabel(context, rawLabel, isRequired: isMandatory),
          vSpace(context, 6),
          _buildTextInputField(
            context,
            controller: ctrl,
            hintText: 'Enter your ${rawLabel.toLowerCase()}',
            onChanged: (_) => controller.updateForm(),
          ),
        ],
      ),
    );
  }

  // ── Group Mode ────────────────────────────────────────────────────────────
  Widget _buildGroupVisitorInfo(BuildContext context) {
    final activeIndex = controller.selectedGroupMemberIndex.value;
    final safeIndex = activeIndex < controller.groupVisitors.length ? activeIndex : 0;
    final v = controller.groupVisitors[safeIndex];
    final roles = controller.getRolesForSelectedType();
    final fields = controller.getVisitorInfoFormFields();
    final hasEmployeeField = controller.hasVisitorInfoField('is_employee');
    final isEmployeeMode = hasEmployeeField && v.isEmployee.value == true;
    final searchList = isEmployeeMode
        ? controller.getFilteredEmployees(v.searchCtrl.text)
        : controller.getFilteredVisitors(v.searchCtrl.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Required Notice Banner (Matching Web)
        _buildRequiredNoticeBanner(context),
        vSpace(context, 14),

        // Member Tabs + Add Button
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(controller.groupVisitors.length, (i) {
                    final isSelected = safeIndex == i;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        showCheckmark: false,
                        label: Text('Visitor ${i + 1}'),
                        selected: isSelected,
                        selectedColor: AppColors.primary500,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFF334155),
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          fontSize: rfs(context, 12),
                        ),
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: isSelected ? AppColors.primary500 : const Color(0xFFCBD5E1),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onSelected: (_) {
                          controller.selectedGroupMemberIndex.value = i;
                          controller.updateForm();
                        },
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.add, size: 16, color: AppColors.primary500),
              label: const Text('Add Visitor'),
              labelStyle: TextStyle(
                color: AppColors.primary500,
                fontWeight: FontWeight.w600,
                fontSize: rfs(context, 12),
              ),
              backgroundColor: const Color(0xFFEFF6FF),
              side: const BorderSide(color: Color(0xFF93C5FD)),
              onPressed: () {
                controller.addGroupVisitor();
              },
            ),
          ],
        ),

        vSpace(context, 8),

        // Delete button if more than 1 member
        if (controller.groupVisitors.length > 1)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.error500,
                padding: EdgeInsets.symmetric(
                  horizontal: rw(context, 6),
                  vertical: rh(context, 2),
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              icon: Icon(
                Icons.delete_outline_rounded,
                size: rw(context, 14),
                color: AppColors.error500,
              ),
              label: Text(
                'Remove this Visitor',
                style: GoogleFonts.inter(
                  fontSize: rfs(context, 11.5),
                  fontWeight: FontWeight.w500,
                  color: AppColors.error500,
                ),
              ),
              onPressed: () => controller.removeGroupVisitor(safeIndex),
            ),
          ),

        vSpace(context, 6),

        // Quick Search for current member
        _buildSearchBox(
          context,
          hint: isEmployeeMode
              ? 'Search Employee (Visitor ${safeIndex + 1})'
              : 'Search Visitor (Visitor ${safeIndex + 1})',
          controller: v.searchCtrl,
          isOpen: v.isSearchOpen.value,
          items: searchList,
          isLoading: isEmployeeMode
              ? controller.isLoadingEmployees.value
              : controller.isLoadingVisitors.value,
          onToggleOpen: () {
            v.isSearchOpen.value = !v.isSearchOpen.value;
            controller.updateForm();
          },
          onChanged: (val) {
            v.isSearchOpen.value = true;
            controller.updateForm();
          },
          onSelect: (item) {
            controller.onGroupSelect(safeIndex, item);
          },
          onClear: () {
            controller.clearGroup(safeIndex);
          },
        ),

        vSpace(context, 16),

        // Dynamic Form Fields in Exact Sequence from Backend for current group member
        ...fields.map((f) => _buildGroupFormField(context, v, safeIndex, f, roles)),
      ],
    );
  }

  Widget _buildGroupFormField(
    BuildContext context,
    GroupWalkInVisitorEntry v,
    int memberIndex,
    Map<String, dynamic> f,
    List<String> roles,
  ) {
    final remarks = (f['remarks'] ?? '').toString().toLowerCase().trim();
    final rawLabel = (f['long_display_text'] ?? f['short_name'] ?? remarks).toString().trim();
    final isMandatory = f['mandatory'] == true;
    final rawOptions = f['multiple_option_fields'] as List<dynamic>? ?? [];
    final optionItems = controller.parseMultipleOptions(rawOptions);
    final options = optionItems.map((o) => o['name']!).toList();

    // 1. Are you Employee? Radio
    if (remarks == 'is_employee') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Are you Employee?', isRequired: isMandatory),
            vSpace(context, 6),
            Row(
              children: [
                _buildRadioOption(
                  context,
                  label: 'Yes',
                  isSelected: v.isEmployee.value == true,
                  onTap: () {
                    v.isEmployee.value = true;
                    controller.clearGroup(memberIndex);
                  },
                ),
                hSpace(context, 20),
                _buildRadioOption(
                  context,
                  label: 'No',
                  isSelected: v.isEmployee.value == false,
                  onTap: () {
                    v.isEmployee.value = false;
                    controller.clearGroup(memberIndex);
                  },
                ),
              ],
            ),
          ],
        ),
      );
    }

    // 2. Visitor Role Selector
    if (remarks == 'visitor_role' || remarks == 'role') {
      if (roles.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Visitor Role', isRequired: isMandatory),
            vSpace(context, 6),
            _buildDropdownField<String>(
              context,
              hintText: 'Select Visitor Role',
              value: v.role.value.isNotEmpty ? v.role.value : roles.first,
              items: roles.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (val) {
                if (val != null) {
                  v.role.value = val;
                  controller.updateForm();
                }
              },
            ),
          ],
        ),
      );
    }

    // 3. Fullname
    if (remarks == 'name') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Fullname', isRequired: isMandatory),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: v.fullNameCtrl,
              hintText: 'Enter your fullname',
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 4. Email
    if (remarks == 'email') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Email', isRequired: isMandatory),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: v.emailCtrl,
              hintText: 'Example: name@gmail.com',
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 5. Identity Type
    if (remarks == 'identity_type' || (optionItems.isNotEmpty && (remarks.contains('identity') || remarks.contains('type')))) {
      final opts = optionItems.isNotEmpty
          ? optionItems
          : [
              {'value': 'NIK', 'name': 'NIK'},
              {'value': 'KTA', 'name': 'KTA'},
              {'value': 'NRP', 'name': 'NRP'},
              {'value': 'NIP', 'name': 'NIP'},
            ];
      final defaultIdVal = controller.getDefaultOptionValue(
        opts,
        remarks: 'identity_type',
      );
      final ctrl = v.extraControllers.putIfAbsent(
        'identity_type',
        () => TextEditingController(text: defaultIdVal),
      );
      if (ctrl.text.trim().isEmpty) {
        ctrl.text = defaultIdVal;
      } else {
        ctrl.text = controller.resolveOptionValue(rawOptions, ctrl.text);
      }

      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Identity Type', isRequired: isMandatory),
            vSpace(context, 8),
            Wrap(
              spacing: rw(context, 16),
              runSpacing: rh(context, 8),
              children: opts.map((opt) {
                final val = opt['value']!;
                final label = opt['name']!;
                final currentLower = ctrl.text.trim().toLowerCase();
                final isSelected = currentLower == val.toLowerCase() || currentLower == label.toLowerCase();
                return _buildRadioOption(
                  context,
                  label: label,
                  isSelected: isSelected,
                  onTap: () {
                    ctrl.text = val;
                    controller.updateForm();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      );
    }

    // 6. Identity ID
    if (remarks == 'identity_id' || remarks == 'indentity_id') {
      return _buildIdentityIdField(
        context,
        label: rawLabel.isNotEmpty ? rawLabel : 'Identity ID',
        isRequired: isMandatory,
        textController: v.identityCtrl,
        onChanged: (_) => controller.updateForm(),
      );
    }

    // 7. Phone
    if (remarks == 'phone') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, rawLabel.isNotEmpty ? rawLabel : 'Phone', isRequired: isMandatory),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: v.phoneCtrl,
              hintText: 'Enter your phone',
              keyboardType: TextInputType.phone,
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 8. Department / Organization / Company
    if (remarks == 'organization' || remarks == 'company') {
      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(
              context,
              rawLabel.isNotEmpty ? rawLabel : 'Department/Organization/Company',
              isRequired: isMandatory,
            ),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: v.orgCtrl,
              hintText: 'Enter your department/organization/company',
              onChanged: (_) => controller.updateForm(),
            ),
          ],
        ),
      );
    }

    // 9. Generic options (Radio if <= 4, Dropdown if > 4)
    if (optionItems.isNotEmpty) {
      final ctrl = v.extraControllers.putIfAbsent(
        remarks,
        () => TextEditingController(text: optionItems.first['value']!),
      );
      if (ctrl.text.trim().isEmpty) {
        ctrl.text = optionItems.first['value']!;
      } else {
        ctrl.text = controller.resolveOptionValue(rawOptions, ctrl.text);
      }

      if (optionItems.length <= 4) {
        return Padding(
          padding: EdgeInsets.only(bottom: rh(context, 14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel(context, rawLabel, isRequired: isMandatory),
              vSpace(context, 8),
              Wrap(
                spacing: rw(context, 16),
                runSpacing: rh(context, 8),
                children: optionItems.map((opt) {
                  final val = opt['value']!;
                  final label = opt['name']!;
                  final currentLower = ctrl.text.trim().toLowerCase();
                  final isSelected = currentLower == val.toLowerCase() || currentLower == label.toLowerCase();
                  return _buildRadioOption(
                    context,
                    label: label,
                    isSelected: isSelected,
                    onTap: () {
                      ctrl.text = val;
                      controller.updateForm();
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      } else {
        final selectedVal = optionItems.any((o) => o['value'] == ctrl.text)
            ? ctrl.text
            : optionItems.first['value']!;
        return Padding(
          padding: EdgeInsets.only(bottom: rh(context, 14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFieldLabel(context, rawLabel, isRequired: isMandatory),
              vSpace(context, 6),
              _buildDropdownField<String>(
                context,
                hintText: 'Select $rawLabel',
                value: selectedVal,
                items: optionItems
                    .map((opt) => DropdownMenuItem(value: opt['value']!, child: Text(opt['name']!)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    ctrl.text = val;
                    controller.updateForm();
                  }
                },
              ),
            ],
          ),
        );
      }
    }

    // 10. Fallback generic text input
    final ctrl = v.extraControllers.putIfAbsent(
      remarks,
      () => TextEditingController(),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: rh(context, 14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFieldLabel(context, rawLabel, isRequired: isMandatory),
          vSpace(context, 6),
          _buildTextInputField(
            context,
            controller: ctrl,
            hintText: 'Enter your ${rawLabel.toLowerCase()}',
            onChanged: (_) => controller.updateForm(),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 3: PURPOSE VISIT
// ─────────────────────────────────────────────────────────────────────────────

class _Step3PurposeVisit extends StatelessWidget {
  final PraRegistrationController controller;
  const _Step3PurposeVisit({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = controller.formUpdateTrigger.value;
      final dateFormat = DateFormat('EEEE, dd MMM yyyy, HH:mm', 'id');

      final hasPreHost = controller.hasPreHost;
      final hasPreAgenda = controller.hasPreAgenda;
      final hasPreSite = controller.hasPreSite;
      final isPreConfigured = hasPreHost && hasPreAgenda && hasPreSite;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Required Notice Banner (Matching Web UI)
          _buildRequiredNoticeBanner(context),
          vSpace(context, 14),

          // Fallback manual selectors (only when not pre-configured)
          if (!isPreConfigured) ...[
            // Select Destination (only when not pre-configured)
            if (!hasPreSite) ...[
              _buildFieldLabel(context, 'Destination (Site)', isRequired: true),
              vSpace(context, 6),
              _buildSiteSelectorField(context, controller),
              vSpace(context, 14),
            ],

            // Select PIC Host (only when not pre-configured)
            if (!hasPreHost) ...[
              _buildFieldLabel(context, 'PIC Host', isRequired: true),
              vSpace(context, 6),
              _buildDropdownField<String>(
                context,
                hintText: 'Select PIC Host',
                value: controller.selectedHostId.value.isNotEmpty
                    ? controller.selectedHostId.value
                    : null,
                items: controller.hosts
                    .map((h) => DropdownMenuItem(value: h.id, child: Text(h.name)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    controller.selectedHostId.value = val;
                    final found = controller.hosts.firstWhereOrNull((h) => h.id == val);
                    if (found != null) controller.selectedHostName.value = found.name;
                    controller.updateForm();
                  }
                },
              ),
              vSpace(context, 14),
            ],

            // Select Agenda (only when not pre-configured)
            if (!hasPreAgenda) ...[
              _buildFieldLabel(context, 'Agenda', isRequired: true),
              vSpace(context, 6),
              _buildDropdownField<String>(
                context,
                hintText: 'Select Agenda',
                value: controller.selectedAgenda.value.isNotEmpty
                    ? controller.selectedAgenda.value
                    : null,
                items: controller.agendaOptions
                    .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    controller.selectedAgenda.value = val;
                    controller.updateForm();
                  }
                },
              ),
              if (controller.selectedAgenda.value == 'Others') ...[
                vSpace(context, 10),
                _buildTextInputField(
                  context,
                  controller: controller.otherAgendaCtrl,
                  hintText: 'Specify your agenda',
                  onChanged: (_) => controller.updateForm(),
                ),
              ],
              vSpace(context, 14),
            ],
          ],

          // Visit Start
          _buildFieldLabel(context, 'Visit Start', isRequired: true),
          vSpace(context, 6),
          _buildDateTimeTile(
            context,
            value: controller.visitStart.value != null
                ? dateFormat.format(controller.visitStart.value!)
                : 'Select visit start date & time',
            isSelected: controller.visitStart.value != null,
            onTap: () async {
              final now = DateTime.now();
              final todayStart = DateTime(now.year, now.month, now.day);
              final picked = await showAppDateTimePicker(
                context,
                initialDate: controller.visitStart.value,
                minDateTime: todayStart,
                withTime: true,
                title: 'Select Visit Start',
              );
              if (picked != null) {
                controller.visitStart.value = picked;
                // If visitEnd was already set and is before or equal to new visitStart, reset it
                if (controller.visitEnd.value != null &&
                    (controller.visitEnd.value!.isBefore(picked) ||
                     controller.visitEnd.value!.isAtSameMomentAs(picked))) {
                  controller.visitEnd.value = null;
                }
                controller.updateForm();
              }
            },
          ),

          vSpace(context, 14),

          // Visit End
          _buildFieldLabel(context, 'Visit End', isRequired: true),
          vSpace(context, 6),
          _buildDateTimeTile(
            context,
            value: controller.visitEnd.value != null
                ? dateFormat.format(controller.visitEnd.value!)
                : 'Select visit end date & time',
            isSelected: controller.visitEnd.value != null,
            onTap: () async {
              final minEnd = controller.visitStart.value ?? DateTime.now();
              final picked = await showAppDateTimePicker(
                context,
                initialDate: controller.visitEnd.value,
                minDateTime: minEnd,
                referenceStartDateTime: controller.visitStart.value,
                quickHourPresets: const [2, 5],
                withTime: true,
                title: 'Select Visit End',
              );
              if (picked != null) {
                controller.visitEnd.value = picked;
                controller.updateForm();
              }
            },
          ),
        ],
      );
    });
  }

  Widget _buildDateTimeTile(
    BuildContext context, {
    required String value,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: rh(context, 48),
        padding: EdgeInsets.symmetric(
          horizontal: rw(context, 12),
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF94A3B8) : const Color(0xFFCBD5E1),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: isSelected ? AppColors.primary500 : const Color(0xFF94A3B8),
            ),
            hSpace(context, 8),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: rfs(context, 13),
                  color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF64748B),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DESTINATION SITE SELECTION DIALOG & SELECTOR
// ─────────────────────────────────────────────────────────────────────────────

Widget _buildSiteSelectorField(
  BuildContext context,
  PraRegistrationController controller,
) {
  return Obx(() {
    final hasSelection = controller.selectedSiteId.value.isNotEmpty;
    final parent = controller.selectedParentSite.value;
    final child = controller.selectedChildSite.value;

    String displayText = 'Select Destination';
    if (hasSelection) {
      if (child != null && parent != null) {
        final pName = parent['name']?.toString() ?? '';
        final cName = child['name']?.toString() ?? '';
        displayText = pName.isNotEmpty && cName.isNotEmpty
            ? '$pName - $cName'
            : (cName.isNotEmpty ? cName : pName);
      } else if (child != null) {
        displayText = child['name']?.toString() ?? 'Site';
      } else if (parent != null) {
        displayText = parent['name']?.toString() ?? 'Site';
      } else if (controller.selectedSiteName.value.isNotEmpty) {
        displayText = controller.selectedSiteName.value;
      }
    }

    return InkWell(
      onTap: () => _showSiteSelectionDialog(context, controller),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: rh(context, 48),
        padding: EdgeInsets.symmetric(horizontal: rw(context, 12)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasSelection ? const Color(0xFF94A3B8) : const Color(0xFFCBD5E1),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                displayText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: rfs(context, 13),
                  fontWeight: hasSelection ? FontWeight.w600 : FontWeight.w400,
                  color: hasSelection ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                ),
              ),
            ),
            if (hasSelection) ...[
              GestureDetector(
                onTap: () => controller.clearSite(),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Colors.grey.shade500,
                  ),
                ),
              ),
              hSpace(context, 4),
            ],
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF64748B),
              size: 20,
            ),
          ],
        ),
      ),
    );
  });
}

void _showSiteSelectionDialog(
  BuildContext context,
  PraRegistrationController controller,
) {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _SiteSelectionDialog(controller: controller),
  );
}

class _SiteSelectionDialog extends StatefulWidget {
  final PraRegistrationController controller;
  const _SiteSelectionDialog({required this.controller});

  @override
  State<_SiteSelectionDialog> createState() => _SiteSelectionDialogState();
}

class _SiteSelectionDialogState extends State<_SiteSelectionDialog> {
  final Set<String> _expandedParentIds = {};
  Map<String, dynamic>? _selectedParent;
  Map<String, dynamic>? _selectedChild;

  @override
  void initState() {
    super.initState();
    _selectedParent = widget.controller.selectedParentSite.value;
    _selectedChild = widget.controller.selectedChildSite.value;

    if (_selectedParent != null) {
      final pId = (_selectedParent!['id'] ?? '').toString().trim().toLowerCase();
      if (pId.isNotEmpty) {
        _expandedParentIds.add(pId);
      }
    }
  }

  void _onTapParent(Map<String, dynamic> parent, bool hasChildren) {
    setState(() {
      final pId = (parent['id'] ?? '').toString().trim().toLowerCase();
      final isAlreadySelected = _selectedParent?['id']?.toString().trim().toLowerCase() == pId &&
          _selectedChild == null;

      if (isAlreadySelected) {
        _selectedParent = null;
        _selectedChild = null;
      } else {
        _selectedParent = parent;
        _selectedChild = null;
        if (hasChildren && pId.isNotEmpty) {
          _expandedParentIds.add(pId);
        }
      }
    });
  }

  void _onTapChild(Map<String, dynamic> parent, Map<String, dynamic> child) {
    setState(() {
      final cId = (child['id'] ?? '').toString().trim().toLowerCase();
      final isAlreadySelected = _selectedChild?['id']?.toString().trim().toLowerCase() == cId;

      if (isAlreadySelected) {
        _selectedChild = null;
        _selectedParent = null;
      } else {
        // Checking child automatically checks parent as well
        _selectedParent = parent;
        _selectedChild = child;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasSelection = _selectedParent != null;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rw(context, 16)),
      ),
      insetPadding: EdgeInsets.symmetric(
        horizontal: rw(context, 20),
        vertical: rh(context, 24),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: rw(context, 420),
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        padding: EdgeInsets.symmetric(vertical: rh(context, 16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.symmetric(horizontal: rw(context, 20)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Destination (Site)',
                    style: GoogleFonts.inter(
                      fontSize: rfs(context, 16),
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(context),
                    color: const Color(0xFF64748B),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            vSpace(context, 12),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            vSpace(context, 12),

            // Sites List
            Flexible(
              child: Obx(() {
                if (widget.controller.isLoadingSites.value) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final parentSites = widget.controller.parentSites;

                if (parentSites.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.all(rw(context, 32)),
                      child: Text(
                        'No destinations available',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: rfs(context, 13),
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.symmetric(
                    horizontal: rw(context, 16),
                  ),
                  itemCount: parentSites.length,
                  separatorBuilder: (_, __) => vSpace(context, 8),
                  itemBuilder: (context, index) {
                    final parent = parentSites[index];
                    final pId = (parent['id'] ?? '').toString().trim().toLowerCase();
                    final pName = (parent['name'] ?? 'Site').toString();
                    final children = widget.controller.getChildSites(pId, pName);
                    final hasChildren = children.isNotEmpty;
                    final isExpanded = _expandedParentIds.contains(pId);

                    // Parent is checked if selectedParent == this parent (either alone or via child)
                    final isParentChecked = _selectedParent?['id']?.toString().trim().toLowerCase() == pId;
                    final isChildOfThisParentSelected = isParentChecked && _selectedChild != null;

                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isParentChecked
                              ? AppColors.primary500.withValues(alpha: 0.6)
                              : const Color(0xFFE2E8F0),
                          width: isParentChecked ? 1.5 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Parent Site Row
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: rw(context, 14),
                              vertical: rh(context, 4),
                            ),
                            child: Row(
                              children: [
                                // Tapping checkbox or name checks/unchecks parent
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _onTapParent(parent, hasChildren),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(vertical: rh(context, 8)),
                                      child: Row(
                                        children: [
                                          _buildCheckbox(
                                            context,
                                            isParentChecked,
                                          ),
                                          hSpace(context, 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  pName,
                                                  style: GoogleFonts.inter(
                                                    fontSize: rfs(context, 13.5),
                                                    fontWeight: isParentChecked
                                                        ? FontWeight.w700
                                                        : FontWeight.w600,
                                                    color: isParentChecked
                                                        ? AppColors.primary500
                                                        : const Color(0xFF0F172A),
                                                  ),
                                                ),
                                                if (isChildOfThisParentSelected)
                                                  Text(
                                                    'Selected: ${_selectedChild?['name'] ?? ''}',
                                                    style: GoogleFonts.inter(
                                                      fontSize: rfs(context, 11),
                                                      fontWeight: FontWeight.w500,
                                                      color: AppColors.primary500,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                // Expand / Collapse Chevron Button (if has children)
                                if (hasChildren)
                                  InkWell(
                                    onTap: () {
                                      setState(() {
                                        if (_expandedParentIds.contains(pId)) {
                                          _expandedParentIds.remove(pId);
                                        } else {
                                          _expandedParentIds.add(pId);
                                        }
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(20),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Icon(
                                        isExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 22,
                                        color: const Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // Expandable Children List
                          if (hasChildren && isExpanded) ...[
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                            ...children.map((child) {
                              final cId = (child['id'] ?? '').toString().trim().toLowerCase();
                              final cName = child['name']?.toString() ?? 'Room';
                              final isChildChecked =
                                  _selectedChild?['id']?.toString().trim().toLowerCase() == cId;

                              return InkWell(
                                onTap: () => _onTapChild(parent, child),
                                child: Container(
                                  color: isChildChecked
                                      ? AppColors.primary500.withValues(alpha: 0.08)
                                      : const Color(0xFFF8FAFC),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: rw(context, 14),
                                    vertical: rh(context, 10),
                                  ),
                                  child: Row(
                                    children: [
                                      hSpace(context, 30),
                                      _buildCheckbox(context, isChildChecked),
                                      hSpace(context, 12),
                                      Expanded(
                                        child: Text(
                                          cName,
                                          style: GoogleFonts.inter(
                                            fontSize: rfs(context, 12.5),
                                            fontWeight: isChildChecked
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                            color: isChildChecked
                                                ? AppColors.primary500
                                                : const Color(0xFF334155),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    );
                  },
                );
              }),
            ),

            vSpace(context, 12),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            vSpace(context, 12),

            // Footer Buttons (Cancel & OK)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: rw(context, 16)),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: rh(context, 42),
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.inter(
                            fontSize: rfs(context, 13),
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                  ),
                  hSpace(context, 12),
                  Expanded(
                    child: SizedBox(
                      height: rh(context, 42),
                      child: ElevatedButton(
                        onPressed: hasSelection
                            ? () {
                                if (_selectedChild != null) {
                                  widget.controller.selectChildSite(
                                    _selectedParent!,
                                    _selectedChild!,
                                  );
                                } else if (_selectedParent != null) {
                                  widget.controller.selectParentSite(_selectedParent!);
                                }
                                Navigator.pop(context);
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary500,
                          disabledBackgroundColor: const Color(0xFFE2E8F0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                          padding: EdgeInsets.zero,
                        ),
                        child: Text(
                          'OK',
                          style: GoogleFonts.inter(
                            fontSize: rfs(context, 13),
                            fontWeight: FontWeight.w600,
                            color: hasSelection ? Colors.white : const Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckbox(BuildContext context, bool isChecked) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: isChecked ? AppColors.primary500 : Colors.transparent,
        border: Border.all(
          color: isChecked ? AppColors.primary500 : const Color(0xFFCBD5E1),
          width: 1.5,
        ),
      ),
      child: isChecked
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : null,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// REUSABLE GROUP MEMBER SELECTOR TABS (Steps 4, 5, 6)
// ─────────────────────────────────────────────────────────────────────────────

Widget _buildGroupMemberTabs(
  BuildContext context, {
  required PraRegistrationController controller,
  required int activeIndex,
  bool Function(int index)? isCompleted,
}) {
  if (controller.isGroup.value != true || controller.groupVisitors.length <= 1) {
    return const SizedBox.shrink();
  }

  return Padding(
    padding: EdgeInsets.only(bottom: rh(context, 12)),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(controller.groupVisitors.length, (i) {
          final isSelected = activeIndex == i;
          final completed = isCompleted != null ? isCompleted(i) : false;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              showCheckmark: false,
              avatar: completed
                  ? Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: isSelected ? Colors.white : AppColors.primary500,
                    )
                  : null,
              label: Text('Visitor ${i + 1}'),
              selected: isSelected,
              selectedColor: AppColors.primary500,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF334155),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                fontSize: rfs(context, 12),
              ),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isSelected ? AppColors.primary500 : const Color(0xFFCBD5E1),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onSelected: (_) {
                controller.selectedGroupMemberIndex.value = i;
                controller.updateForm();
              },
            ),
          );
        }),
      ),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 4: VEHICLE/PARKING INFORMATION (Dynamic)
// ─────────────────────────────────────────────────────────────────────────────

class _Step4VehicleInfo extends StatelessWidget {
  final PraRegistrationController controller;
  const _Step4VehicleInfo({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final _ = controller.formUpdateTrigger.value;
      final vehicleOptions = controller.getVehicleTypeOptions();
      final isDrivingOptions = controller.getIsDrivingOptions();
      final isDrivingLabel = controller.getIsDrivingLabel();
      final isDrivingRequired = controller.isIsDrivingFieldMandatory();
      final canPark = controller.canParking;
      final showVehicleTypeField = controller.isVehicleTypeFieldEnabled();
      final showVehiclePlateField = controller.isVehiclePlateFieldEnabled();
      final vehicleTypeLabel = controller.getVehicleTypeLabel();
      final vehiclePlateLabel = controller.getVehiclePlateLabel();

      if (controller.isGroup.value == true) {
        final activeIndex = controller.selectedGroupMemberIndex.value;
        final safeIndex = activeIndex < controller.groupVisitors.length ? activeIndex : 0;
        final v = controller.groupVisitors[safeIndex];
        final memberName = v.fullNameCtrl.text.trim();
        final anyGroupDriving =
            canPark && controller.groupVisitors.any((m) => m.isDriving.value);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildRequiredNoticeBanner(context),
            vSpace(context, 14),
            _buildParkingAvailabilityCard(
              context,
              showBlockingNotice: anyGroupDriving,
              canPark: canPark,
            ),
            vSpace(context, 16),
            _buildGroupMemberTabs(
              context,
              controller: controller,
              activeIndex: safeIndex,
            ),
            vSpace(context, 10),
            Text(
              memberName.isNotEmpty
                  ? 'Vehicle Information for $memberName (Visitor ${safeIndex + 1})'
                  : 'Vehicle Information for Visitor ${safeIndex + 1}',
              style: TextStyle(
                fontSize: rfs(context, 14),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F2B48),
              ),
            ),
            vSpace(context, 12),
            ..._buildParkingAndVehicleSection(
              context,
              canPark: canPark,
              isDrivingLabel: isDrivingLabel,
              isDrivingRequired: isDrivingRequired,
              isDrivingOptions: isDrivingOptions,
              currentIsDriving: canPark ? v.isDriving.value : false,
              onSelectDriving: (isYes) {
                if (!canPark) return;
                v.isDriving.value = isYes;
                if (!isYes) {
                  v.vehicleType.value = '';
                  v.vehiclePlateCtrl.clear();
                }
                controller.updateForm();
              },
              showVehicleTypeField: showVehicleTypeField,
              showVehiclePlateField: showVehiclePlateField,
              vehicleTypeLabel: vehicleTypeLabel,
              vehiclePlateLabel: vehiclePlateLabel,
              vehicleOptions: vehicleOptions,
              selectedType: v.vehicleType.value,
              plateController: v.vehiclePlateCtrl,
              onVehicleTypeChanged: (val) {
                v.vehicleType.value = val;
                if (val.isEmpty || controller.isBicycle(val)) {
                  v.vehiclePlateCtrl.clear();
                }
                controller.updateForm();
              },
            ),
          ],
        );
      }

      // Single Mode
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildRequiredNoticeBanner(context),
          vSpace(context, 14),
          _buildParkingAvailabilityCard(
            context,
            showBlockingNotice: canPark && controller.isDriving.value,
            canPark: canPark,
          ),
          vSpace(context, 16),
          ..._buildParkingAndVehicleSection(
            context,
            canPark: canPark,
            isDrivingLabel: isDrivingLabel,
            isDrivingRequired: isDrivingRequired,
            isDrivingOptions: isDrivingOptions,
            currentIsDriving: canPark ? controller.isDriving.value : false,
            onSelectDriving: (isYes) {
              if (!canPark) return;
              controller.isDriving.value = isYes;
              if (!isYes) {
                controller.vehicleType.value = '';
                controller.vehiclePlateCtrl.clear();
              }
              controller.updateForm();
            },
            showVehicleTypeField: showVehicleTypeField,
            showVehiclePlateField: showVehiclePlateField,
            vehicleTypeLabel: vehicleTypeLabel,
            vehiclePlateLabel: vehiclePlateLabel,
            vehicleOptions: vehicleOptions,
            selectedType: controller.vehicleType.value,
            plateController: controller.vehiclePlateCtrl,
            onVehicleTypeChanged: (val) {
              controller.vehicleType.value = val;
              if (val.isEmpty || controller.isBicycle(val)) {
                controller.vehiclePlateCtrl.clear();
              }
              controller.updateForm();
            },
          ),
        ],
      );
    });
  }

  List<Widget> _buildParkingAndVehicleSection(
    BuildContext context, {
    required bool canPark,
    required String isDrivingLabel,
    required bool isDrivingRequired,
    required List<Map<String, String>> isDrivingOptions,
    required bool currentIsDriving,
    required ValueChanged<bool> onSelectDriving,
    required bool showVehicleTypeField,
    required bool showVehiclePlateField,
    required String vehicleTypeLabel,
    required String vehiclePlateLabel,
    required List<Map<String, String>> vehicleOptions,
    required String selectedType,
    required TextEditingController plateController,
    required ValueChanged<String> onVehicleTypeChanged,
  }) {
    final bool shouldShowVehicleInputs = canPark
        ? (currentIsDriving &&
            controller.hasCheckedParkingSlots.value &&
            controller.isParkingAvailable &&
            (showVehicleTypeField || showVehiclePlateField))
        : (showVehicleTypeField || showVehiclePlateField);

    final bool isVehicleRequired = controller.isVehicleTypeFieldMandatory(
      isCurrentlyParking: canPark && currentIsDriving,
    );
    final bool isPlateRequired = controller.isVehiclePlateFieldMandatory(
      isCurrentlyParking: canPark && currentIsDriving,
    );

    return [
      _buildDrivingSelector(
        context,
        label: isDrivingLabel,
        isRequired: isDrivingRequired,
        options: isDrivingOptions,
        currentValue: currentIsDriving,
        allowParking: canPark,
        onSelect: onSelectDriving,
      ),
      if (shouldShowVehicleInputs)
        _buildVehicleInputs(
          context,
          vehicleOptions: vehicleOptions,
          selectedType: selectedType,
          plateController: plateController,
          onTypeChanged: onVehicleTypeChanged,
          showVehicleType: showVehicleTypeField,
          showVehiclePlate: showVehiclePlateField,
          vehicleTypeLabel: vehicleTypeLabel,
          vehiclePlateLabel: vehiclePlateLabel,
          isVehicleRequired: isVehicleRequired,
          isPlateRequired: isPlateRequired,
        ),
    ];
  }

  Widget _buildDrivingSelector(
    BuildContext context, {
    required String label,
    required bool isRequired,
    required List<Map<String, String>> options,
    required bool currentValue,
    required ValueChanged<bool> onSelect,
    bool allowParking = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildFieldLabel(context, label, isRequired: isRequired),
        vSpace(context, 8),
        Wrap(
          spacing: rw(context, 20),
          runSpacing: rh(context, 8),
          children: options.map((opt) {
            final rawVal = (opt['value'] ?? '').toLowerCase().trim();
            final isYes = rawVal == 'true' || rawVal == 'yes' || rawVal == '1';
            final optLabel = (opt['name'] ?? '').trim();
            final isDisabled = !allowParking;
            final isSelected = allowParking ? (currentValue == isYes) : !isYes;
            return InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: isDisabled ? null : () => onSelect(isYes),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: rh(context, 4)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                      size: rw(context, 18),
                      color: isDisabled
                          ? const Color(0xFFCBD5E1)
                          : (isSelected ? AppColors.primary500 : const Color(0xFF94A3B8)),
                    ),
                    hSpace(context, 8),
                    Text(
                      optLabel.isNotEmpty
                          ? optLabel
                          : (isYes ? 'Yes, Parking' : 'No, Drop Off (Passenger)'),
                      style: GoogleFonts.inter(
                        fontSize: rfs(context, 13),
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isDisabled
                            ? const Color(0xFF94A3B8)
                            : (isSelected ? const Color(0xFF0F172A) : const Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildVehicleInputs(
    BuildContext context, {
    required List<Map<String, String>> vehicleOptions,
    required String selectedType,
    required TextEditingController plateController,
    required ValueChanged<String> onTypeChanged,
    required bool showVehicleType,
    required bool showVehiclePlate,
    required String vehicleTypeLabel,
    required String vehiclePlateLabel,
    required bool isVehicleRequired,
    required bool isPlateRequired,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showVehicleType) ...[
          vSpace(context, 16),
          _buildFieldLabel(context, vehicleTypeLabel, isRequired: isVehicleRequired),
          vSpace(context, 8),
          Wrap(
            spacing: rw(context, 20),
            runSpacing: rh(context, 8),
            children: vehicleOptions.map((opt) {
              final optVal = opt['value'] ?? '';
              final optName = opt['name'] ?? optVal;
              final isSelected = selectedType == optVal;
              return InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  if (isSelected && !isVehicleRequired) {
                    onTypeChanged('');
                  } else {
                    onTypeChanged(optVal);
                  }
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: rh(context, 4)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: rw(context, 18),
                        color: isSelected
                            ? AppColors.primary500
                            : const Color(0xFF94A3B8),
                      ),
                      hSpace(context, 8),
                      Text(
                        optName,
                        style: GoogleFonts.inter(
                          fontSize: rfs(context, 13),
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected
                              ? const Color(0xFF0F172A)
                              : const Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        if (showVehiclePlate && !controller.isBicycle(selectedType)) ...[
          vSpace(context, 16),
          _buildFieldLabel(context, vehiclePlateLabel, isRequired: isPlateRequired),
          vSpace(context, 6),
          _buildTextInputField(
            context,
            controller: plateController,
            hintText: 'Enter your license plate number',
            onChanged: (_) => controller.updateForm(),
          ),
        ],
      ],
    );
  }

  Widget _buildParkingAvailabilityCard(
    BuildContext context, {
    required bool showBlockingNotice,
    required bool canPark,
  }) {
    final isLoading = canPark && controller.isLoadingParkingSlots.value;
    final hasChecked = !canPark || controller.hasCheckedParkingSlots.value;
    final slots = !canPark ? 0 : controller.availableParkingSlots.value;
    final errorMsg = controller.parkingAvailabilityError.value;

    final bool hasData = hasChecked && slots != null;
    final bool isAvailable = hasChecked && slots != null && slots > 0;
    final bool isFull = hasChecked && slots != null && slots <= 0;
    final bool isUnavailable = hasChecked && slots == null;

    final Color accentColor = !hasChecked || isLoading
        ? AppColors.primary500
        : hasData
            ? AppColors.primary600
            : const Color(0xFFD97706);

    final Color iconBoxBg = !hasChecked || isLoading
        ? const Color(0xFFEFF6FF)
        : hasData
            ? AppColors.primary600
            : const Color(0xFFFEF3C7);

    final Color iconColor = !hasChecked || isLoading
        ? AppColors.primary500
        : hasData
            ? Colors.white
            : const Color(0xFFD97706);

    final String badgeText = isLoading || !hasChecked
        ? 'Checking'
        : isAvailable
            ? 'Available'
            : isFull
                ? 'Full'
                : 'Unavailable';

    final Color badgeBg = isLoading || !hasChecked
        ? const Color(0xFFEFF6FF)
        : isAvailable
            ? AppColors.primary600
            : isFull
                ? AppColors.error500
                : const Color(0xFFFEF3C7);

    final Color badgeTextColor = isLoading || !hasChecked
        ? AppColors.primary600
        : hasData
            ? Colors.white
            : const Color(0xFF92400E);

    final String statusDesc = isLoading || !hasChecked
        ? 'Checking visitor parking slots...'
        : hasData
            ? 'Visitor parking slots available'
            : (errorMsg.isNotEmpty
                ? errorMsg
                : 'Parking slot information unavailable');

    return Container(
      padding: EdgeInsets.all(rw(context, 14)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(rw(context, 12)),
        border: Border.all(
          color: isUnavailable
              ? const Color(0xFFFDE68A)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row: Title + Refresh + Status Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Parking Availability',
                style: GoogleFonts.inter(
                  fontSize: rfs(context, 12.5),
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF475569),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canPark && !isLoading)
                    InkWell(
                      onTap: () => controller.fetchAvailableParkingSlots(force: true),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: EdgeInsets.all(rw(context, 6)),
                        child: Icon(
                          Icons.refresh_rounded,
                          size: rw(context, 16),
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  if (canPark && !isLoading) hSpace(context, 4),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: rw(context, 10),
                      vertical: rh(context, 4),
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badgeText,
                      style: GoogleFonts.inter(
                        fontSize: rfs(context, 11),
                        fontWeight: FontWeight.w600,
                        color: badgeTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          vSpace(context, 10),
          // Body Row: P Icon Badge + Count / Status Description
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: rw(context, 44),
                height: rw(context, 44),
                decoration: BoxDecoration(
                  color: iconBoxBg,
                  borderRadius: BorderRadius.circular(rw(context, 10)),
                ),
                child: Center(
                  child: (isLoading || !hasChecked)
                      ? SizedBox(
                          width: rw(context, 20),
                          height: rw(context, 20),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: accentColor,
                          ),
                        )
                      : Container(
                          width: rw(context, 24),
                          height: rw(context, 24),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: iconColor,
                              width: 1.8,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'P',
                              style: GoogleFonts.inter(
                                fontSize: rfs(context, 13),
                                fontWeight: FontWeight.w800,
                                color: iconColor,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              hSpace(context, 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasChecked && !isLoading) ...[
                      Text(
                        hasData ? '$slots' : '--',
                        style: GoogleFonts.inter(
                          fontSize: rfs(context, 22),
                          fontWeight: FontWeight.w700,
                          color: hasData ? accentColor : const Color(0xFF475569),
                          height: 1.1,
                        ),
                      ),
                      vSpace(context, 2),
                    ],
                    Text(
                      statusDesc,
                      style: GoogleFonts.inter(
                        fontSize: rfs(context, 12),
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Full parking info banner matching web & blocking notice when Yes, Parking is chosen
          if (!isLoading && hasChecked && (isFull || (showBlockingNotice && isUnavailable))) ...[
            vSpace(context, 10),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: rw(context, 10),
                vertical: rh(context, 8),
              ),
              decoration: BoxDecoration(
                color: isUnavailable
                    ? const Color(0xFFFFFBEB)
                    : (showBlockingNotice && isFull)
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isUnavailable
                      ? const Color(0xFFFDE68A)
                      : (showBlockingNotice && isFull)
                          ? const Color(0xFFFECACA)
                          : const Color(0xFFBFDBFE),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: rw(context, 15),
                    color: isUnavailable
                        ? const Color(0xFF92400E)
                        : (showBlockingNotice && isFull)
                            ? const Color(0xFFB91C1C)
                            : AppColors.primary600,
                  ),
                  hSpace(context, 8),
                  Expanded(
                    child: Text(
                      isUnavailable
                          ? 'Parking is unavailable. Please retry or select "No, Drop Off (Passenger)" to continue.'
                          : (showBlockingNotice && isFull)
                              ? 'Parking is full. Please select "No, Drop Off (Passenger)" to continue.'
                              : 'Parking slots are currently full. Please select Drop-off if you do not need a parking space.',
                      style: GoogleFonts.inter(
                        fontSize: rfs(context, 11.5),
                        fontWeight: FontWeight.w500,
                        color: isUnavailable
                            ? const Color(0xFF92400E)
                            : (showBlockingNotice && isFull)
                                ? const Color(0xFFB91C1C)
                                : AppColors.primary600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// UPLOAD FEEDBACK POPUP DIALOG (Upload, Retry, Remove)
// ─────────────────────────────────────────────────────────────────────────────

enum UploadFeedbackType {
  upload,
  remove,
  retry,
}

void showUploadSnackbar({
  required UploadFeedbackType type,
  required bool isKtp,
}) {
  String message;
  switch (type) {
    case UploadFeedbackType.upload:
      message = isKtp ? 'KTP photo uploaded successfully' : 'Selfie photo uploaded successfully';
      break;
    case UploadFeedbackType.remove:
      message = isKtp ? 'KTP photo removed successfully' : 'Selfie photo removed successfully';
      break;
    case UploadFeedbackType.retry:
      message = isKtp ? 'KTP photo updated successfully' : 'Selfie photo updated successfully';
      break;
  }

  Get.snackbar(
    'Success',
    message,
    backgroundColor: Colors.green,
    colorText: Colors.white,
    snackPosition: SnackPosition.TOP,
    duration: const Duration(seconds: 3),
  );
}

Future<void> _handlePhotoRetake(
  BuildContext context, {
  required PraRegistrationController controller,
  required bool isKtp,
  int? groupIndex,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: rw(ctx, 20),
          vertical: rh(ctx, 16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            vSpace(ctx, 16),
            Text(
              isKtp ? 'Retake KTP Photo' : 'Retake Selfie Photo',
              style: GoogleFonts.inter(
                fontSize: rfs(ctx, 15),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F2B48),
              ),
              textAlign: TextAlign.center,
            ),
            vSpace(ctx, 4),
            Text(
              'Select photo source',
              style: GoogleFonts.inter(
                fontSize: rfs(ctx, 12),
                color: const Color(0xFF64748B),
              ),
              textAlign: TextAlign.center,
            ),
            vSpace(ctx, 16),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.camera_alt, color: AppColors.primary500, size: 20),
              ),
              title: Text(
                'Camera',
                style: GoogleFonts.inter(
                  fontSize: rfs(ctx, 13.5),
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B),
                ),
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.photo_library, color: AppColors.primary500, size: 20),
              ),
              title: Text(
                'Gallery',
                style: GoogleFonts.inter(
                  fontSize: rfs(ctx, 13.5),
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1E293B),
                ),
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );

  if (source != null) {
    final ok = await controller.pickImage(
      isKtp: isKtp,
      fromCamera: source == ImageSource.camera,
      groupIndex: groupIndex,
    );
    if (ok) {
      showUploadSnackbar(type: UploadFeedbackType.retry, isKtp: isKtp);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 5: SELFIE IMAGE (Dynamic)
// ─────────────────────────────────────────────────────────────────────────────

class _Step5SelfieImage extends StatelessWidget {
  final PraRegistrationController controller;
  const _Step5SelfieImage({required this.controller});

  @override
  Widget build(BuildContext context) {
    final isGroup = controller.isGroup.value == true;
    final activeIndex = controller.selectedGroupMemberIndex.value;
    final safeIndex = activeIndex < controller.groupVisitors.length ? activeIndex : 0;
    final currentImage = isGroup
        ? controller.groupVisitors[safeIndex].selfieImage.value
        : controller.selfieImage.value;
    final memberName = isGroup ? controller.groupVisitors[safeIndex].fullNameCtrl.text.trim() : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildRequiredNoticeBanner(context),
        vSpace(context, 14),
        if (isGroup) ...[
          _buildGroupMemberTabs(
            context,
            controller: controller,
            activeIndex: safeIndex,
            isCompleted: (i) => controller.groupVisitors[i].selfieImage.value != null,
          ),
          vSpace(context, 10),
        ],
        _buildSectionHeader(
          context,
          isGroup
              ? (memberName.isNotEmpty
                  ? 'Selfie Image for $memberName (Visitor ${safeIndex + 1})'
                  : 'Selfie Image for Visitor ${safeIndex + 1}')
              : 'Selfie Image',
          isRequired: false,
        ),
        vSpace(context, 8),
        _buildSelfieGuidelines(context),
        vSpace(context, 16),

        if (currentImage != null)
          _buildImagePreview(
            context,
            fileData: currentImage,
            onRemove: () {
              controller.removeImage(isKtp: false, groupIndex: isGroup ? safeIndex : null);
              showUploadSnackbar(type: UploadFeedbackType.remove, isKtp: false);
            },
            onRetake: () => _handlePhotoRetake(
              context,
              controller: controller,
              isKtp: false,
              groupIndex: isGroup ? safeIndex : null,
            ),
          )
        else
          _buildUploadPlaceholder(
            context,
            title: 'Upload File',
            onCamera: () async {
              final ok = await controller.pickImage(isKtp: false, fromCamera: true, groupIndex: isGroup ? safeIndex : null);
              if (ok) {
                showUploadSnackbar(type: UploadFeedbackType.upload, isKtp: false);
              }
            },
            onGallery: () async {
              final ok = await controller.pickImage(isKtp: false, fromCamera: false, groupIndex: isGroup ? safeIndex : null);
              if (ok) {
                showUploadSnackbar(type: UploadFeedbackType.upload, isKtp: false);
              }
            },
          ),
      ],
    );
  }

  Widget _buildSelfieGuidelines(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: rw(context, 12),
        vertical: rh(context, 10),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(rw(context, 8)),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: const Color(0xFF2563EB),
                size: rw(context, 16),
              ),
              hSpace(context, 6),
              Text(
                'Selfie Guidelines',
                style: GoogleFonts.inter(
                  fontSize: rfs(context, 12),
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E3A8A),
                ),
              ),
            ],
          ),
          vSpace(context, 6),
          _buildGuidelineBullet(context, 'Make sure your entire face is clearly visible.'),
          vSpace(context, 3),
          _buildGuidelineBullet(context, 'Remove glasses and accessories that cover your face.'),
          vSpace(context, 3),
          _buildGuidelineBullet(context, 'Take the photo in a well-lit area and avoid shadows.'),
          vSpace(context, 3),
          _buildGuidelineBullet(context, 'Look directly at the camera and use a simple background.'),
        ],
      ),
    );
  }

  Widget _buildGuidelineBullet(BuildContext context, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '• ',
          style: TextStyle(
            fontSize: rfs(context, 11),
            fontWeight: FontWeight.w700,
            color: const Color(0xFF3B82F6),
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              fontSize: rfs(context, 11),
              color: const Color(0xFF1E3A8A),
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP 6: UPLOAD IDENTITY / KTP (Dynamic)
// ─────────────────────────────────────────────────────────────────────────────

class _Step6KtpImage extends StatelessWidget {
  final PraRegistrationController controller;
  const _Step6KtpImage({required this.controller});

  @override
  Widget build(BuildContext context) {
    final isGroup = controller.isGroup.value == true;
    final activeIndex = controller.selectedGroupMemberIndex.value;
    final safeIndex = activeIndex < controller.groupVisitors.length ? activeIndex : 0;
    final currentImage = isGroup
        ? controller.groupVisitors[safeIndex].ktpImage.value
        : controller.ktpImage.value;
    final memberName = isGroup ? controller.groupVisitors[safeIndex].fullNameCtrl.text.trim() : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isGroup)
          _buildGroupMemberTabs(
            context,
            controller: controller,
            activeIndex: safeIndex,
            isCompleted: (i) => controller.groupVisitors[i].ktpImage.value != null,
          ),
        _buildSectionHeader(
          context,
          isGroup
              ? (memberName.isNotEmpty
                  ? 'Upload Identity (KTP) for $memberName (Visitor ${safeIndex + 1})'
                  : 'Upload Identity (KTP) for Visitor ${safeIndex + 1}')
              : 'Upload Identity (KTP)',
          isRequired: false,
        ),
        vSpace(context, 4),
        Text(
          'Take a clear photo of your Identity Card (KTP) or select from gallery (Supports JPG, JPEG, and PNG only, max 5 MB).',
          style: TextStyle(
            fontSize: rfs(context, 12),
            color: const Color(0xFF64748B),
          ),
        ),
        vSpace(context, 16),

        if (currentImage != null)
          _buildImagePreview(
            context,
            fileData: currentImage,
            onRemove: () {
              controller.removeImage(isKtp: true, groupIndex: isGroup ? safeIndex : null);
              showUploadSnackbar(type: UploadFeedbackType.remove, isKtp: true);
            },
            onRetake: () => _handlePhotoRetake(
              context,
              controller: controller,
              isKtp: true,
              groupIndex: isGroup ? safeIndex : null,
            ),
          )
        else
          _buildUploadPlaceholder(
            context,
            title: 'Take KTP Photo or Choose File',
            onCamera: () async {
              final ok = await controller.pickImage(isKtp: true, fromCamera: true, groupIndex: isGroup ? safeIndex : null);
              if (ok) {
                showUploadSnackbar(type: UploadFeedbackType.upload, isKtp: true);
              }
            },
            onGallery: () async {
              final ok = await controller.pickImage(isKtp: true, fromCamera: false, groupIndex: isGroup ? safeIndex : null);
              if (ok) {
                showUploadSnackbar(type: UploadFeedbackType.upload, isKtp: true);
              }
            },
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FOOTER NAVIGATION BAR: BACK & NEXT / SUBMIT BUTTONS
// ─────────────────────────────────────────────────────────────────────────────

class _BottomNav extends StatelessWidget {
  final PraRegistrationController controller;
  const _BottomNav({required this.controller});

  @override
  Widget build(BuildContext context) {
    final step = controller.currentStep.value;
    final isFinalStep = step > 1 && step == controller.maxSteps;
    final isValid = controller.isCurrentStepValid && !controller.isSubmitting.value;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: rw(context, 16),
        vertical: rh(context, 12),
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Back Button
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(
                horizontal: rw(context, 16),
                vertical: rh(context, 10),
              ),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: !controller.isSubmitting.value
                ? () async {
                    if (step <= 1) {
                      final shouldExit =
                          await _showExitConfirmation(context, controller);
                      if (shouldExit && context.mounted) {
                        controller.resetFields();
                        Navigator.of(context).pop();
                      }
                    } else {
                      controller.prevStep();
                    }
                  }
                : null,
            icon: const Icon(Icons.arrow_back, size: 16, color: AppColors.primary500),
            label: Text(
              'Back',
              style: TextStyle(
                fontSize: rfs(context, 13),
                fontWeight: FontWeight.w600,
                color: AppColors.primary500,
              ),
            ),
          ),

          // Next / Submit Button
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isValid ? AppColors.primary500 : const Color(0xFFE2E8F0),
              foregroundColor: isValid ? Colors.white : const Color(0xFF94A3B8),
              elevation: isValid ? 1.5 : 0,
              padding: EdgeInsets.symmetric(
                horizontal: rw(context, 22),
                vertical: rh(context, 10),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: (isValid && !controller.isSubmitting.value)
                ? () async {
                    if (controller.isSubmitting.value) return;
                    if (isFinalStep) {
                      final success = await controller.submitForm();
                      if (success && context.mounted) {
                        Navigator.of(context).pop(true);
                      }
                    } else {
                      controller.nextStep();
                    }
                  }
                : null,
            child: controller.isSubmitting.value
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isFinalStep ? 'Submit' : 'Next',
                        style: TextStyle(
                          fontSize: rfs(context, 13),
                          fontWeight: FontWeight.w700,
                          color: isValid ? Colors.white : const Color(0xFF94A3B8),
                        ),
                      ),
                      if (!isFinalStep) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward,
                          size: 16,
                          color: isValid ? Colors.white : const Color(0xFF94A3B8),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED UI HELPER WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

Widget _buildSectionHeader(BuildContext context, String title, {bool isRequired = false}) {
  return Row(
    children: [
      Container(
        width: 3.5,
        height: 16,
        decoration: BoxDecoration(
          color: AppColors.primary500,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      hSpace(context, 8),
      Text(
        title,
        style: TextStyle(
          fontSize: rfs(context, 14),
          fontWeight: FontWeight.w700,
          color: const Color(0xFF0F2B48),
        ),
      ),
      if (isRequired) ...[
        hSpace(context, 4),
        const Text(
          '*',
          style: TextStyle(
            color: Colors.red,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ],
  );
}

Widget _buildFieldLabel(BuildContext context, String label, {bool isRequired = false}) {
  return RichText(
    text: TextSpan(
      text: label,
      style: TextStyle(
        fontSize: rfs(context, 12.5),
        fontWeight: FontWeight.w600,
        color: const Color(0xFF334155),
      ),
      children: isRequired
          ? const [
              TextSpan(
                text: ' *',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            ]
          : null,
    ),
  );
}

Widget _buildIdentityIdField(
  BuildContext context, {
  required String label,
  required bool isRequired,
  required TextEditingController textController,
  required ValueChanged<String> onChanged,
}) {
  return ValueListenableBuilder<TextEditingValue>(
    valueListenable: textController,
    builder: (context, value, _) {
      final trimmed = value.text.trim();
      const minLen = PraRegistrationController.minIdentityLength;
      final showShortWarning = PraRegistrationController.isIdentityTooShort(trimmed);

      return Padding(
        padding: EdgeInsets.only(bottom: rh(context, 14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFieldLabel(context, label, isRequired: isRequired),
            vSpace(context, 6),
            _buildTextInputField(
              context,
              controller: textController,
              hintText: 'Enter your identity id',
              keyboardType: TextInputType.text,
              hasError: showShortWarning,
              onChanged: onChanged,
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topLeft,
              child: showShortWarning
                  ? Padding(
                      padding: EdgeInsets.only(top: rh(context, 6)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: rw(context, 14),
                            color: AppColors.error500,
                          ),
                          hSpace(context, 5),
                          Expanded(
                            child: Text(
                              '$label must be at least $minLen characters (${trimmed.length}/$minLen)',
                              style: GoogleFonts.inter(
                                fontSize: rfs(context, 11.5),
                                fontWeight: FontWeight.w500,
                                color: AppColors.error500,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    },
  );
}

Widget _buildTextInputField(
  BuildContext context, {
  required TextEditingController controller,
  required String hintText,
  TextInputType keyboardType = TextInputType.text,
  ValueChanged<String>? onChanged,
  bool hasError = false,
}) {
  return Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: hasError ? AppColors.error500 : const Color(0xFFCBD5E1),
        width: hasError ? 1.2 : 1,
      ),
    ),
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: TextStyle(fontSize: rfs(context, 13)),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: const Color(0xFF94A3B8),
          fontSize: rfs(context, 12.5),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: rw(context, 12),
          vertical: rh(context, 11),
        ),
        border: InputBorder.none,
      ),
    ),
  );
}

Widget _buildDropdownField<T>(
  BuildContext context, {
  required T? value,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?> onChanged,
  String? hintText,
  IconData? prefixIcon,
}) {
  final hasMatchingItem = items.any((i) => i.value == value);
  final resolvedValue = hasMatchingItem ? value : null;
  final isSelected = resolvedValue != null && (resolvedValue is! String || (resolvedValue as String).isNotEmpty);

  return Container(
    height: rh(context, 48),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: isSelected ? const Color(0xFF94A3B8) : const Color(0xFFCBD5E1),
        width: 1.2,
      ),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton2<T>(
        isExpanded: true,
        value: resolvedValue,
        hint: Row(
          children: [
            if (prefixIcon != null) ...[
              Icon(prefixIcon, size: 18, color: const Color(0xFF94A3B8)),
              hSpace(context, 8),
            ],
            Expanded(
              child: Text(
                hintText ?? 'Select an option',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: rfs(context, 13),
                  color: const Color(0xFF94A3B8),
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
        selectedItemBuilder: (BuildContext context) {
          return items.map((item) {
            return Row(
              children: [
                if (prefixIcon != null) ...[
                  Icon(prefixIcon, size: 18, color: AppColors.primary500),
                  hSpace(context, 8),
                ],
                Expanded(
                  child: DefaultTextStyle(
                    style: GoogleFonts.inter(
                      fontSize: rfs(context, 13),
                      color: const Color(0xFF0F172A),
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: item.child,
                  ),
                ),
              ],
            );
          }).toList();
        },
        items: items.map((item) {
          final isItemActive = item.value == resolvedValue;
          return DropdownMenuItem<T>(
            value: item.value,
            enabled: item.enabled,
            child: Row(
              children: [
                if (prefixIcon != null) ...[
                  Icon(
                    prefixIcon,
                    size: 18,
                    color: isItemActive ? AppColors.primary500 : const Color(0xFF64748B),
                  ),
                  hSpace(context, 8),
                ],
                Expanded(
                  child: DefaultTextStyle(
                    style: GoogleFonts.inter(
                      fontSize: rfs(context, 13),
                      color: isItemActive ? AppColors.primary500 : const Color(0xFF0F172A),
                      fontWeight: isItemActive ? FontWeight.w600 : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: item.child,
                  ),
                ),
                if (isItemActive) ...[
                  const Icon(Icons.check, size: 16, color: AppColors.primary500),
                ],
              ],
            ),
          );
        }).toList(),
        onChanged: onChanged,
        buttonStyleData: ButtonStyleData(
          height: rh(context, 48),
          padding: EdgeInsets.only(
            left: 0,
            right: rw(context, 12),
          ),
        ),
        iconStyleData: const IconStyleData(
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF64748B),
            size: 20,
          ),
          openMenuIcon: Icon(
            Icons.keyboard_arrow_up_rounded,
            color: AppColors.primary500,
            size: 20,
          ),
        ),
        dropdownStyleData: DropdownStyleData(
          maxHeight: rh(context, 260),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          offset: const Offset(0, -4),
          scrollbarTheme: ScrollbarThemeData(
            radius: const Radius.circular(4),
            thickness: WidgetStateProperty.all(4),
            thumbColor: WidgetStateProperty.all(const Color(0xFFCBD5E1)),
          ),
        ),
        menuItemStyleData: MenuItemStyleData(
          height: rh(context, 42),
          padding: EdgeInsets.symmetric(horizontal: rw(context, 12)),
        ),
      ),
    ),
  );
}

Widget _buildRadioOption(
  BuildContext context, {
  required String label,
  required bool isSelected,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
          size: 18,
          color: isSelected ? AppColors.primary500 : const Color(0xFF94A3B8),
        ),
        hSpace(context, 6),
        Text(
          label,
          style: TextStyle(
            fontSize: rfs(context, 13),
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? AppColors.primary500 : const Color(0xFF334155),
          ),
        ),
      ],
    ),
  );
}

Widget _buildUploadPlaceholder(
  BuildContext context, {
  required String title,
  required VoidCallback onCamera,
  required VoidCallback onGallery,
}) {
  return Container(
    padding: EdgeInsets.all(rw(context, 18)),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
    ),
    child: Column(
      children: [
        Icon(Icons.cloud_upload_outlined, size: 40, color: const Color(0xFF2563EB)),
        vSpace(context, 8),
        Text(
          title,
          style: TextStyle(
            fontSize: rfs(context, 14),
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1E293B),
          ),
        ),
        vSpace(context, 4),
        Text(
          'Tap to select file from gallery or use camera',
          style: TextStyle(
            fontSize: rfs(context, 12),
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w400,
          ),
        ),
        vSpace(context, 4),
        Text(
          'Supports: JPG, PNG, JPEG, Up to 5 MB',
          style: TextStyle(
            fontSize: rfs(context, 11),
            color: const Color(0xFF94A3B8),
            fontWeight: FontWeight.w400,
          ),
        ),
        vSpace(context, 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary500,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              icon: const Icon(Icons.camera_alt_outlined, size: 16),
              label: const Text('Use Camera'),
              onPressed: onCamera,
            ),
            hSpace(context, 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary500,
                side: const BorderSide(color: AppColors.primary500),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              icon: const Icon(Icons.photo_library_outlined, size: 16),
              label: const Text('Gallery'),
              onPressed: onGallery,
            ),
          ],
        ),
      ],
    ),
  );
}

Widget _buildImagePreview(
  BuildContext context, {
  required UploadedFileData fileData,
  required VoidCallback onRemove,
  required VoidCallback onRetake,
}) {
  return Container(
    padding: EdgeInsets.all(rw(context, 12)),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFCBD5E1)),
    ),
    child: Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: fileData.bytes != null
              ? Image.memory(
                  fileData.bytes!,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                )
              : (fileData.localPath != null
                  ? Image.file(
                      File(fileData.localPath!),
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  : const SizedBox(height: 160)),
        ),
        vSpace(context, 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fileData.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: rfs(context, 12),
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    fileData.sizeFormatted,
                    style: TextStyle(
                      fontSize: rfs(context, 11),
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: AppColors.primary500, size: 20),
              tooltip: 'Retake',
              onPressed: onRetake,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
              tooltip: 'Remove',
              onPressed: onRemove,
            ),
          ],
        ),
      ],
    ),
  );
}
