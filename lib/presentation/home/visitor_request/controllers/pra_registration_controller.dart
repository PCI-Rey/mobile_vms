// ignore_for_file: unused_import, unused_local_variable, unused_element, use_build_context_synchronously, sized_box_for_whitespace, unnecessary_underscores, unnecessary_import, unnecessary_null_comparison, curly_braces_in_flow_control_structures, unused_element_parameter, deprecated_member_use
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/helper/format_date.dart';
import '../../../../data/datasources/api_service.dart';
import '../../../../data/datasources/hive_service.dart';
import '../../../../data/models/visitor_type_model.dart';
import '../../../../data/models/visitor_type_detail_model.dart';
import '../../../../data/models/access_pass_model.dart';
import '../../invitation/controller/invitation_controller.dart';
import '../../../auth/controller/user_controller.dart';

// ─── Simple model for dropdown items (Employee, Host, Site) ──────────────────

class DropdownItem {
  final String id;
  final String name;
  DropdownItem({required this.id, required this.name});
}

/// Uploaded file model for Selfie and KTP
class UploadedFileData {
  final String name;
  final int sizeBytes;
  final String extension;
  final String? localPath;
  final Uint8List? bytes;

  UploadedFileData({
    required this.name,
    required this.sizeBytes,
    required this.extension,
    this.localPath,
    this.bytes,
  });

  String get sizeFormatted {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Group mode visitor entry model matching dekstop_tablet_vms Walk In
class GroupWalkInVisitorEntry {
  final String id = UniqueKey().toString();
  final TextEditingController searchCtrl = TextEditingController();
  final TextEditingController fullNameCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController phoneCtrl = TextEditingController();
  final TextEditingController orgCtrl = TextEditingController();
  final TextEditingController identityCtrl = TextEditingController();
  final Map<String, TextEditingController> extraControllers = {};

  final RxBool isSearchOpen = false.obs;
  Map<String, dynamic>? selectedData;
  final RxString role = ''.obs;
  final RxBool isEmployee = false.obs;

  // Vehicle data
  final RxBool isDriving = false.obs;
  final RxString vehicleType = ''.obs;
  final TextEditingController vehiclePlateCtrl = TextEditingController();

  // Documents (Selfie & KTP)
  final Rx<UploadedFileData?> selfieImage = Rx<UploadedFileData?>(null);
  final Rx<UploadedFileData?> ktpImage = Rx<UploadedFileData?>(null);

  void dispose() {
    searchCtrl.dispose();
    fullNameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    orgCtrl.dispose();
    identityCtrl.dispose();
    vehiclePlateCtrl.dispose();
    for (final c in extraControllers.values) {
      c.dispose();
    }
  }

  bool get isValid =>
      fullNameCtrl.text.trim().isNotEmpty &&
      emailCtrl.text.trim().isNotEmpty &&
      emailCtrl.text.contains('@') &&
      phoneCtrl.text.trim().isNotEmpty &&
      orgCtrl.text.trim().isNotEmpty &&
      identityCtrl.text.trim().isNotEmpty;
}

// ─── Controller ───────────────────────────────────────────────────────────────

class PraRegistrationController extends GetxController {
  final _api = ApiService();
  final _hive = HiveService();

  // ── Step Navigation ────────────────────────────────────────────────────────
  // 1: User Type (Visitor Type & Status Single/Group)
  // 2: Visitor Information
  // 3: Purpose Visit
  // 4: Vehicle/Parking Information (Dynamic)
  // 5: Selfie Image (Dynamic)
  // 6: Upload Identity (KTP) (Dynamic)
  final RxInt currentStep = 1.obs;
  final RxInt maxStepReached = 1.obs;
  final RxBool isSubmitting = false.obs;
  final RxInt formUpdateTrigger = 0.obs;

  // ── Step 1: User Type ─────────────────────────────────────────────────────
  static List<VisitorTypeModel> _cachedVisitorTypes = [];
  static List<DropdownItem> _cachedSites = [];
  static List<Map<String, dynamic>> _cachedRawSites = [];
  static List<DropdownItem> _cachedHosts = [];
  static List<Map<String, dynamic>> _cachedRawEmployees = [];
  static List<Map<String, dynamic>> _cachedAllVisitors = [];

  final RxList<VisitorTypeModel> visitorTypes = <VisitorTypeModel>[].obs;
  final RxBool isLoadingTypes = false.obs;
  final RxString selectedVisitorTypeId = ''.obs;
  final RxString selectedVisitorTypeName = ''.obs;
  final Rx<VisitorTypeDetailModel?> formStructure = Rx<VisitorTypeDetailModel?>(null);
  final Rx<Map<String, dynamic>?> visitorTypeRawDetail = Rx<Map<String, dynamic>?>(null);
  final RxBool isLoadingDetail = false.obs;

  final Rx<bool?> isGroup = Rx<bool?>(null); // false = Single, true = Group
  final RxString groupCode = ''.obs;
  final RxString groupName = ''.obs;
  final groupNameCtrl = TextEditingController();

  // ── Step 2: Single Mode ───────────────────────────────────────────────────
  final singleSearchCtrl = TextEditingController();
  final RxBool singleIsSearchOpen = false.obs;
  final Rx<Map<String, dynamic>?> singleSelectedData = Rx<Map<String, dynamic>?>(null);

  final Rx<bool?> isEmployee = Rx<bool?>(false);
  final RxString selectedEmployeeId = ''.obs;
  final RxString selectedEmployeeName = ''.obs;
  final RxString selectedVisitorRole = ''.obs;

  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final organizationCtrl = TextEditingController();
  final identityIdCtrl = TextEditingController();
  final Map<String, TextEditingController> singleExtraControllers = {};

  // ── Step 2: Group Mode ────────────────────────────────────────────────────
  final RxList<GroupWalkInVisitorEntry> groupVisitors = <GroupWalkInVisitorEntry>[].obs;
  final RxInt selectedGroupMemberIndex = 0.obs;

  // ── Step 3: Purpose Visit ─────────────────────────────────────────────────
  final RxList<DropdownItem> sites = <DropdownItem>[].obs;
  final RxList<Map<String, dynamic>> rawSites = <Map<String, dynamic>>[].obs;
  final Rx<Map<String, dynamic>?> selectedParentSite = Rx<Map<String, dynamic>?>(null);
  final Rx<Map<String, dynamic>?> selectedChildSite = Rx<Map<String, dynamic>?>(null);
  final RxString selectedSiteId = ''.obs;
  final RxString selectedSiteName = ''.obs;
  final RxBool isLoadingSites = false.obs;

  List<Map<String, dynamic>> get parentSites {
    return rawSites.where((s) {
      String parentRef = '';
      if (s['parent'] is Map) {
        parentRef = (s['parent']['id'] ?? '').toString().trim().toLowerCase();
      } else {
        parentRef = (s['parent_id'] ?? s['parent'] ?? '').toString().trim().toLowerCase();
      }
      final isChild = s['is_child'] == true ||
          s['is_child'] == 1 ||
          s['is_child'] == 'true' ||
          (parentRef.isNotEmpty && parentRef != 'null');
      return !isChild;
    }).toList();
  }

  List<Map<String, dynamic>> getChildSites(String parentId, [String? parentName]) {
    final pId = parentId.trim().toLowerCase();
    final pName = (parentName ?? '').trim().toLowerCase();
    if (pId.isEmpty && pName.isEmpty) return [];
    return rawSites.where((s) {
      String parentRef = '';
      if (s['parent'] is Map) {
        parentRef = (s['parent']['id'] ?? s['parent']['name'] ?? '').toString().trim().toLowerCase();
      } else {
        parentRef = (s['parent_id'] ?? s['parent'] ?? '').toString().trim().toLowerCase();
      }
      final isChild = s['is_child'] == true ||
          s['is_child'] == 1 ||
          s['is_child'] == 'true' ||
          (parentRef.isNotEmpty && parentRef != 'null');
      return isChild && ((pId.isNotEmpty && parentRef == pId) || (pName.isNotEmpty && parentRef == pName));
    }).toList();
  }

  void selectParentSite(Map<String, dynamic> parent) {
    selectedParentSite.value = parent;
    selectedChildSite.value = null;
    selectedSiteId.value = (parent['id'] ?? '').toString();
    selectedSiteName.value = (parent['name'] ?? '').toString();
    updateForm();
  }

  void selectChildSite(Map<String, dynamic> parent, Map<String, dynamic> child) {
    selectedParentSite.value = parent;
    selectedChildSite.value = child;
    selectedSiteId.value = (child['id'] ?? '').toString();
    selectedSiteName.value = (child['name'] ?? '').toString();
    updateForm();
  }

  void clearSite() {
    selectedParentSite.value = null;
    selectedChildSite.value = null;
    selectedSiteId.value = '';
    selectedSiteName.value = '';
    updateForm();
  }

  final RxList<DropdownItem> hosts = <DropdownItem>[].obs;
  final RxString selectedHostId = ''.obs;
  final RxString selectedHostName = ''.obs;
  final RxBool isLoadingHosts = false.obs;

  final List<String> agendaOptions = [
    'Meeting',
    'Presentation',
    'Visit',
    'Training',
    'Report',
    'Others',
  ];
  final RxString selectedAgenda = ''.obs;
  final otherAgendaCtrl = TextEditingController();
  final Map<String, TextEditingController> purposeExtraControllers = {};

  final Rx<DateTime?> visitStart = Rx<DateTime?>(null);
  final Rx<DateTime?> visitEnd = Rx<DateTime?>(null);

  // ── Pre-configured Purpose Visit (from Visitor Type detail) ───────────────
  bool get hasPreHost => (visitorTypeRawDetail.value?['pre_host_id']?.toString() ?? '').trim().isNotEmpty;
  bool get hasPreAgenda => (visitorTypeRawDetail.value?['pre_agenda']?.toString() ?? '').trim().isNotEmpty;
  bool get hasPreSite => (visitorTypeRawDetail.value?['pre_site_id']?.toString() ?? '').trim().isNotEmpty;
  bool get isPreConfiguredPurpose => hasPreHost && hasPreAgenda && hasPreSite;

  void resolvePreHost(String hostId) {
    if (hostId.isEmpty) return;
    final foundHost = hosts.firstWhereOrNull(
      (h) => h.id.toLowerCase() == hostId.toLowerCase(),
    );
    if (foundHost != null) {
      selectedHostName.value = foundHost.name;
      return;
    }
    final emp = _rawEmployees.firstWhereOrNull(
      (e) => (e['id'] ?? '').toString().toLowerCase() == hostId.toLowerCase(),
    );
    if (emp != null) {
      selectedHostName.value = (emp['name'] ?? '').toString();
    }
  }

  void resolvePreSite(String siteId) {
    if (rawSites.isEmpty || siteId.isEmpty) return;
    final found = rawSites.firstWhereOrNull(
      (s) => (s['id'] ?? '').toString().toLowerCase() == siteId.toLowerCase(),
    );
    if (found != null) {
      final isChild = found['is_child'] == true ||
          found['is_child'] == 1 ||
          found['is_child'] == 'true';
      if (isChild) {
        final pRef = (found['parent'] ?? found['parent_id'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final parent = rawSites.firstWhereOrNull(
          (s) => (s['id'] ?? '').toString().trim().toLowerCase() == pRef,
        );
        selectedParentSite.value = parent;
        selectedChildSite.value = found;
        selectedSiteName.value = (found['name'] ?? '').toString();
      } else {
        selectedParentSite.value = found;
        selectedChildSite.value = null;
        selectedSiteName.value = (found['name'] ?? '').toString();
      }
    }
  }

  // ── Step 4: Vehicle Information (Dynamic) ─────────────────────────────────
  final RxBool isDriving = false.obs;
  final RxString vehicleType = ''.obs;
  final vehiclePlateCtrl = TextEditingController();

  // ── Step 4: Parking Slot Availability (GET /invitation-site/parking/available) ─
  final RxBool isLoadingParkingSlots = false.obs;
  final RxBool hasCheckedParkingSlots = false.obs;
  final RxnInt availableParkingSlots = RxnInt(null);
  final RxString parkingAvailabilityError = ''.obs;
  String? _lastParkingQueryKey;

  bool get isParkingAvailable =>
      availableParkingSlots.value != null && availableParkingSlots.value! > 0;

  // ── Step 5 & 6: Documents (Dynamic) ───────────────────────────────────────
  final Rx<UploadedFileData?> selfieImage = Rx<UploadedFileData?>(null);
  final Rx<UploadedFileData?> ktpImage = Rx<UploadedFileData?>(null);

  // ── Dependencies Data ─────────────────────────────────────────────────────
  final List<Map<String, dynamic>> _rawEmployees = <Map<String, dynamic>>[];
  final RxList<DropdownItem> employees = <DropdownItem>[].obs;
  final RxBool isLoadingEmployees = false.obs;
  final RxString employeeSearchQuery = ''.obs;

  final RxList<Map<String, dynamic>> allVisitors = <Map<String, dynamic>>[].obs;
  final RxBool isLoadingVisitors = false.obs;
  final RxString visitorSearchQuery = ''.obs;

  final RxBool isDuplicateMode = false.obs;

  @override
  void onInit() {
    super.onInit();
    resetFields();
    if (_cachedVisitorTypes.isNotEmpty) {
      visitorTypes.assignAll(_cachedVisitorTypes);
    }
    if (_cachedRawSites.isNotEmpty) {
      rawSites.assignAll(_cachedRawSites);
    }
    if (_cachedSites.isNotEmpty) {
      sites.assignAll(_cachedSites);
    }
    if (_cachedHosts.isNotEmpty) {
      hosts.assignAll(_cachedHosts);
    }
    if (_cachedRawEmployees.isNotEmpty) {
      _rawEmployees.clear();
      _rawEmployees.addAll(_cachedRawEmployees);
      employees.value = _rawEmployees
          .map((e) => DropdownItem(
                id: e['id']?.toString() ?? '',
                name: e['name']?.toString() ?? '',
              ))
          .where((item) => item.name.isNotEmpty)
          .toList();
    }
    if (_cachedAllVisitors.isNotEmpty) {
      allVisitors.assignAll(_cachedAllVisitors);
    }

    fetchVisitorTypes();
    fetchVisitors();
    fetchEmployees();
    fetchHosts();
    fetchSites();
  }

  @override
  void onClose() {
    groupNameCtrl.dispose();
    singleSearchCtrl.dispose();
    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    organizationCtrl.dispose();
    identityIdCtrl.dispose();
    for (final c in singleExtraControllers.values) {
      c.dispose();
    }
    for (final v in groupVisitors) {
      v.dispose();
    }
    otherAgendaCtrl.dispose();
    for (final c in purposeExtraControllers.values) {
      c.dispose();
    }
    vehiclePlateCtrl.dispose();
    super.onClose();
  }

  String? get _token {
    final hiveToken = _hive.getUser()?.token;
    if (hiveToken != null && hiveToken.isNotEmpty) return hiveToken;
    if (Get.isRegistered<UserController>()) {
      final userCtrlToken = UserController.to.user.value?.token;
      if (userCtrlToken != null && userCtrlToken.isNotEmpty) return userCtrlToken;
    }
    return null;
  }

  String _generateGroupCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = Random();
    return List.generate(6, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  bool get hasChanges {
    if (isDuplicateMode.value) return true;
    if (currentStep.value > 1) return true;
    if (selectedVisitorTypeId.value.isNotEmpty) return true;
    if (isGroup.value != null) return true;
    if (groupNameCtrl.text.trim().isNotEmpty) return true;
    if (singleSearchCtrl.text.trim().isNotEmpty) return true;
    if (singleSelectedData.value != null) return true;
    if (selectedEmployeeId.value.isNotEmpty) return true;
    if (nameCtrl.text.trim().isNotEmpty) return true;
    if (emailCtrl.text.trim().isNotEmpty) return true;
    if (phoneCtrl.text.trim().isNotEmpty) return true;
    if (organizationCtrl.text.trim().isNotEmpty) return true;
    if (identityIdCtrl.text.trim().isNotEmpty) return true;
    for (final c in singleExtraControllers.values) {
      if (c.text.trim().isNotEmpty) return true;
    }
    if (groupVisitors.length > 1) return true;
    if (groupVisitors.isNotEmpty) {
      final g = groupVisitors.first;
      if (g.fullNameCtrl.text.trim().isNotEmpty ||
          g.emailCtrl.text.trim().isNotEmpty ||
          g.phoneCtrl.text.trim().isNotEmpty ||
          g.orgCtrl.text.trim().isNotEmpty ||
          g.identityCtrl.text.trim().isNotEmpty) {
        return true;
      }
    }
    if (selectedSiteId.value.isNotEmpty) return true;
    if (selectedHostId.value.isNotEmpty) return true;
    if (selectedAgenda.value.isNotEmpty) return true;
    if (otherAgendaCtrl.text.trim().isNotEmpty) return true;
    for (final c in purposeExtraControllers.values) {
      if (c.text.trim().isNotEmpty) return true;
    }
    if (visitStart.value != null || visitEnd.value != null) return true;
    if (isDriving.value == true) return true;
    if (vehiclePlateCtrl.text.trim().isNotEmpty) return true;
    if (selfieImage.value != null) return true;
    if (ktpImage.value != null) return true;
    return false;
  }

  void resetFields() {
    currentStep.value = 1;
    maxStepReached.value = 1;

    selectedVisitorTypeId.value = '';
    selectedVisitorTypeName.value = '';
    visitorTypeRawDetail.value = null;
    formStructure.value = null;

    isGroup.value = null;
    groupCode.value = _generateGroupCode();
    groupName.value = '';
    groupNameCtrl.clear();

    singleSearchCtrl.clear();
    singleIsSearchOpen.value = false;
    singleSelectedData.value = null;

    isEmployee.value = false;
    selectedEmployeeId.value = '';
    selectedEmployeeName.value = '';
    selectedVisitorRole.value = '';

    nameCtrl.clear();
    emailCtrl.clear();
    phoneCtrl.clear();
    organizationCtrl.clear();
    identityIdCtrl.clear();
    for (final c in singleExtraControllers.values) {
      c.clear();
    }

    for (final v in groupVisitors) {
      v.dispose();
    }
    groupVisitors.clear();
    final firstEntry = GroupWalkInVisitorEntry();
    groupVisitors.add(firstEntry);
    selectedGroupMemberIndex.value = 0;

    selectedSiteId.value = '';
    selectedSiteName.value = '';
    selectedParentSite.value = null;
    selectedChildSite.value = null;
    selectedHostId.value = '';
    selectedHostName.value = '';
    selectedAgenda.value = '';
    otherAgendaCtrl.clear();
    for (final c in purposeExtraControllers.values) {
      c.clear();
    }
    visitStart.value = null;
    visitEnd.value = null;

    isDriving.value = false;
    vehicleType.value = '';
    vehiclePlateCtrl.clear();
    isLoadingParkingSlots.value = false;
    hasCheckedParkingSlots.value = false;
    availableParkingSlots.value = null;
    parkingAvailabilityError.value = '';
    _lastParkingQueryKey = null;

    selfieImage.value = null;
    ktpImage.value = null;
    isDuplicateMode.value = false;
  }

  void updateForm() {
    formUpdateTrigger.value++;
  }

  bool get hasUserTypeAndStatusSelected =>
      selectedVisitorTypeId.value.isNotEmpty && isGroup.value != null;

  // ── Dynamic Step List Generation (Exact match to dekstop_tablet_vms) ──────
  List<String> get dynamicStepTitles {
    // If on Step 1 and Visitor Type / Status is not selected yet, only show Step 1
    if (currentStep.value == 1 && !hasUserTypeAndStatusSelected) {
      return ['User Type'];
    }

    final titles = ['User Type', 'Visitor Information', 'Purpose Visit'];
    final sections = visitorTypeRawDetail.value?['section_page_visitor_types'] as List<dynamic>?;

    if (sections != null && sections.isNotEmpty) {
      bool hasVehicle = false;
      bool hasSelfie = false;
      bool hasKtp = false;

      for (var s in sections) {
        if (s is! Map) continue;
        final sec = Map<String, dynamic>.from(s);
        final name = (sec['name'] ?? '').toString().toLowerCase();
        final isDoc = sec['is_document'] == true;

        if (name.contains('vehicle') ||
            name.contains('parking') ||
            sec['sort'] == 2) {
          hasVehicle = true;
        } else if (isDoc && (name.contains('selfie') || sec['sort'] == 3)) {
          hasSelfie = true;
        } else if (isDoc &&
            (name.contains('ktp') ||
                name.contains('identity') ||
                sec['sort'] == 4)) {
          hasKtp = true;
        }
      }

      if (hasVehicle) titles.add('Vehicle/Parking Information');
      if (hasSelfie) titles.add('Selfie Image');
      if (hasKtp) titles.add('Upload Identity (KTP)');
    }

    return titles;
  }

  int get maxSteps => dynamicStepTitles.length;

  bool get hasVehicleStep => dynamicStepTitles.contains('Vehicle/Parking Information');
  bool get hasSelfieStep => dynamicStepTitles.contains('Selfie Image');
  bool get hasKtpStep => dynamicStepTitles.contains('Upload Identity (KTP)');

  int get vehicleStepIndex => dynamicStepTitles.indexOf('Vehicle/Parking Information') + 1;
  int get selfieStepIndex => dynamicStepTitles.indexOf('Selfie Image') + 1;
  int get ktpStepIndex => dynamicStepTitles.indexOf('Upload Identity (KTP)') + 1;

  // ── Roles & Options Helpers ───────────────────────────────────────────────
  List<String> getRolesForSelectedType() {
    final rolesRaw = (visitorTypeRawDetail.value?['visitor_roles']) as List<dynamic>?;
    if (rolesRaw != null && rolesRaw.isNotEmpty) {
      final roles = rolesRaw
          .map((r) => (r['role'] ?? '').toString())
          .where((r) => r.isNotEmpty)
          .toSet()
          .toList();
      if (roles.isNotEmpty) return roles;
    }
    return [];
  }

  String getDefaultVisitorRole() {
    final roles = getRolesForSelectedType();
    if (roles.isNotEmpty) return roles.first;
    return 'Visitor';
  }

  Map<String, dynamic>? _findSectionFormField(List<String> remarkCandidates) {
    final sectionsRaw =
        visitorTypeRawDetail.value?['section_page_visitor_types'] as List<dynamic>?;
    if (sectionsRaw == null || sectionsRaw.isEmpty) return null;
    final targets = remarkCandidates.map((r) => r.toLowerCase().trim()).toSet();
    for (final s in sectionsRaw) {
      if (s is! Map) continue;
      final sec = Map<String, dynamic>.from(s);
      final forms = [
        ...((sec['visit_form'] as List<dynamic>?) ?? const []),
        ...((sec['pra_form'] as List<dynamic>?) ?? const []),
        ...((sec['form'] as List<dynamic>?) ?? const []),
      ];
      for (final f in forms) {
        if (f is! Map) continue;
        final field = Map<String, dynamic>.from(f);
        final remarks = (field['remarks'] ?? '').toString().toLowerCase().trim();
        if (targets.contains(remarks)) {
          return field;
        }
      }
    }
    return null;
  }

  String _resolveFieldLabel(Map<String, dynamic>? field, String fallback) {
    final longText = (field?['long_display_text'] ?? '').toString().trim();
    if (longText.isNotEmpty) return longText;
    final shortName = (field?['short_name'] ?? '').toString().trim();
    if (shortName.isNotEmpty) return shortName;
    return fallback;
  }

  bool _isFieldEnabled(Map<String, dynamic>? field) {
    if (field == null) return false;
    return field['is_enable'] != false;
  }

  Map<String, dynamic>? getIsDrivingField() =>
      _findSectionFormField(const ['is_driving']);

  Map<String, dynamic>? getVehicleTypeField() =>
      _findSectionFormField(const ['vehicle_id', 'vehicle_type']);

  Map<String, dynamic>? getVehiclePlateField() =>
      _findSectionFormField(const ['vehicle_plate']);

  List<Map<String, String>> getIsDrivingOptions() {
    final field = getIsDrivingField();
    final opts = field?['multiple_option_fields'] as List<dynamic>?;
    if (opts != null && opts.isNotEmpty) {
      final list = opts.map((opt) {
        if (opt is Map) {
          return {
            'value': (opt['value'] ?? '').toString(),
            'name': (opt['name'] ?? '').toString(),
          };
        }
        return {'value': opt.toString(), 'name': opt.toString()};
      }).where((m) => m['value']!.isNotEmpty).toList();
      list.sort((a, b) {
        final valA = (a['value'] ?? '').toLowerCase();
        final valB = (b['value'] ?? '').toLowerCase();
        if (valA == 'true' || valA == 'yes' || valA == '1') return -1;
        if (valB == 'true' || valB == 'yes' || valB == '1') return 1;
        return 0;
      });
      return list;
    }
    return const [
      {'value': 'true', 'name': 'Yes, Parking'},
      {'value': 'false', 'name': 'No, Drop Off (Passenger)'},
    ];
  }

  String getIsDrivingLabel() =>
      _resolveFieldLabel(getIsDrivingField(), 'Will you be parking?');

  String getVehicleTypeLabel() =>
      _resolveFieldLabel(getVehicleTypeField(), 'Vehicle Type');

  String getVehiclePlateLabel() =>
      _resolveFieldLabel(getVehiclePlateField(), 'License Plate Number');

  bool isIsDrivingFieldMandatory() {
    final field = getIsDrivingField();
    if (field == null) return canParking;
    if (field['mandatory'] is bool) return field['mandatory'] as bool;
    return true;
  }

  bool isVehicleTypeFieldEnabled() =>
      _isFieldEnabled(getVehicleTypeField()) && getVehicleTypeOptions().isNotEmpty;

  bool isVehiclePlateFieldEnabled() => _isFieldEnabled(getVehiclePlateField());

  bool isVehicleTypeFieldMandatory({required bool isCurrentlyParking}) {
    if (!isVehicleTypeFieldEnabled()) return false;
    if (canParking && isCurrentlyParking) return true;
    return getVehicleTypeField()?['mandatory'] == true;
  }

  bool isVehiclePlateFieldMandatory({required bool isCurrentlyParking}) {
    if (!isVehiclePlateFieldEnabled()) return false;
    if (canParking && isCurrentlyParking) return true;
    return getVehiclePlateField()?['mandatory'] == true;
  }

  List<Map<String, String>> getVehicleTypeOptions() {
    final field = getVehicleTypeField();
    final multipleOptions = field?['multiple_option_fields'] as List<dynamic>?;
    if (multipleOptions != null && multipleOptions.isNotEmpty) {
      return multipleOptions.map((opt) {
        if (opt is Map) {
          return {
            'value': (opt['value'] ?? opt['name'] ?? '').toString(),
            'name': (opt['name'] ?? opt['value'] ?? '').toString(),
          };
        }
        return {'value': opt.toString(), 'name': opt.toString()};
      }).where((m) => m['value']!.isNotEmpty).toList();
    }
    return const [];
  }

  bool isBicycle(String? typeOrId) {
    if (typeOrId == null || typeOrId.isEmpty) return false;
    final t = typeOrId.toLowerCase().trim();
    if (t == 'bicycle' || t == 'sepeda' || t.contains('bicycle') || t.contains('sepeda') || t == 'bike') {
      return true;
    }
    final options = getVehicleTypeOptions();
    final found = options.firstWhereOrNull((o) => o['value'] == typeOrId);
    if (found != null) {
      final n = (found['name'] ?? '').toLowerCase();
      return n.contains('bicycle') || n.contains('sepeda');
    }
    return false;
  }

  // ── Dynamic Form Fields Helpers ──────────────────────────────────────────
  List<Map<String, dynamic>> getVisitorInfoFormFields() {
    final sectionsRaw = visitorTypeRawDetail.value?['section_page_visitor_types'] as List<dynamic>?;
    if (sectionsRaw != null && sectionsRaw.isNotEmpty) {
      for (var s in sectionsRaw) {
        if (s is! Map) continue;
        final sec = Map<String, dynamic>.from(s);
        final isDoc = sec['is_document'] == true;
        if (isDoc) continue;
        final secName = (sec['name'] ?? '').toString().toLowerCase();
        if (secName.contains('visitor info') || sec['sort'] == 0) {
          final form = (sec['visit_form'] as List<dynamic>?) ??
              (sec['pra_form'] as List<dynamic>?) ??
              (sec['form'] as List<dynamic>?) ??
              [];
          return form
              .whereType<Map>()
              .where((f) => f['is_enable'] == true)
              .map((f) => Map<String, dynamic>.from(f))
              .toList();
        }
      }
    }
    // Fallback if not yet loaded
    return [
      {'remarks': 'name', 'long_display_text': 'Full Name', 'mandatory': true, 'field_type': 0},
      {'remarks': 'email', 'long_display_text': 'Email', 'mandatory': true, 'field_type': 2},
      {'remarks': 'phone', 'long_display_text': 'Phone', 'mandatory': true, 'field_type': 0},
      {'remarks': 'organization', 'long_display_text': 'Department / Organization / Company', 'mandatory': true, 'field_type': 0},
    ];
  }

  bool hasVisitorInfoField(String remarks) {
    final fields = getVisitorInfoFormFields();
    final target = remarks.toLowerCase().trim();
    return fields.any((f) {
      final r = (f['remarks'] ?? '').toString().toLowerCase().trim();
      return r == target;
    });
  }

  bool isVisitorInfoFieldMandatory(String remarks) {
    final fields = getVisitorInfoFormFields();
    final target = remarks.toLowerCase().trim();
    final f = fields.firstWhereOrNull((f) {
      final r = (f['remarks'] ?? '').toString().toLowerCase().trim();
      return r == target;
    });
    return f?['mandatory'] == true;
  }

  String getFieldLabel(Map<String, dynamic> field, String fallback) {
    final longText = (field['long_display_text'] ?? '').toString().trim();
    if (longText.isNotEmpty) return longText;
    final shortName = (field['short_name'] ?? '').toString().trim();
    if (shortName.isNotEmpty) return shortName;
    return fallback;
  }

  // ── Autofill helpers for Search Visitor / Employee ────────────────────────
  String _extractOrganizationName(dynamic rawOrg, [dynamic rawCompany]) {
    if (rawOrg is Map) {
      final name = rawOrg['name'] ?? rawOrg['code'];
      if (name != null && name.toString().trim().isNotEmpty) {
        return name.toString().trim();
      }
    } else if (rawOrg is String && rawOrg.trim().isNotEmpty) {
      if (rawOrg.startsWith('{') && rawOrg.contains('name:')) {
        final match = RegExp(r'name:\s*([^,}]+)').firstMatch(rawOrg);
        if (match != null) return match.group(1)?.trim() ?? rawOrg.trim();
      }
      return rawOrg.trim();
    }

    if (rawCompany is Map) {
      final name = rawCompany['name'] ?? rawCompany['code'];
      if (name != null && name.toString().trim().isNotEmpty) {
        return name.toString().trim();
      }
    } else if (rawCompany is String && rawCompany.trim().isNotEmpty) {
      return rawCompany.trim();
    }

    return '';
  }

  List<Map<String, String>> parseMultipleOptions(List<dynamic>? rawOptions) {
    if (rawOptions == null) return [];
    return rawOptions
        .map((opt) {
          if (opt is Map) {
            final value = (opt['value'] ?? opt['name'] ?? '').toString().trim();
            final name = (opt['name'] ?? opt['value'] ?? '').toString().trim();
            return {'value': value, 'name': name};
          }
          final s = opt.toString().trim();
          return {'value': s, 'name': s};
        })
        .where((m) => m['value']!.isNotEmpty)
        .toList();
  }

  String resolveOptionValue(List<dynamic>? rawOptions, String rawValue) {
    final options = parseMultipleOptions(rawOptions);
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty || options.isEmpty) return trimmed;
    final lower = trimmed.toLowerCase();
    for (final opt in options) {
      if (opt['value']!.toLowerCase() == lower || opt['name']!.toLowerCase() == lower) {
        return opt['value']!;
      }
    }
    return trimmed;
  }

  List<dynamic>? _getVisitorInfoRawOptions(String targetRemarks) {
    final target = targetRemarks.toLowerCase().trim();
    for (final f in getVisitorInfoFormFields()) {
      final r = (f['remarks'] ?? '').toString().toLowerCase().trim();
      if (r == target) {
        return f['multiple_option_fields'] as List<dynamic>?;
      }
    }
    return null;
  }

  String getDefaultOptionValue(
    List<Map<String, String>> options, {
    String? remarks,
  }) {
    if (options.isEmpty) return '';
    final targetRemarks = (remarks ?? '').toLowerCase().trim();
    if (targetRemarks == 'identity_type') {
      final nikOption = options.firstWhereOrNull(
        (o) => (o['name'] ?? '').trim().toUpperCase() == 'NIK',
      );
      if (nikOption != null && (nikOption['value'] ?? '').isNotEmpty) {
        return nikOption['value']!;
      }
    }
    return options.first['value'] ?? '';
  }

  void _applyDefaultMultipleOptionsToMap(Map<String, TextEditingController> ctrls) {
    for (final f in getVisitorInfoFormFields()) {
      final r = (f['remarks'] ?? '').toString().toLowerCase().trim();
      final options = parseMultipleOptions(f['multiple_option_fields'] as List<dynamic>?);
      if (options.isNotEmpty) {
        ctrls.putIfAbsent(r, () => TextEditingController()).text =
            getDefaultOptionValue(options, remarks: r);
      }
    }
  }

  void onSingleSelect(Map<String, dynamic> item) {
    singleSelectedData.value = item;
    singleIsSearchOpen.value = false;
    final fullName = (item['name'] ?? item['visitor_name'] ?? '').toString();
    singleSearchCtrl.text = fullName;
    nameCtrl.text = fullName;
    emailCtrl.text = (item['email'] ?? '').toString();
    phoneCtrl.text = (item['phone'] ?? '').toString();
    organizationCtrl.text = _extractOrganizationName(
      item['Organization'] ?? item['organization'],
      item['company'],
    );
    identityIdCtrl.text = (item['identity_id'] ?? item['indentity_id'] ?? '').toString();
    final idType = item['identity_type_id'] ??
        item['identity_type'] ??
        item['identityType'] ??
        item['IdentityType'];
    if (idType != null && idType.toString().trim().isNotEmpty) {
      final resolved = resolveOptionValue(
        _getVisitorInfoRawOptions('identity_type'),
        idType.toString(),
      );
      singleExtraControllers.putIfAbsent('identity_type', () => TextEditingController()).text = resolved;
    }
    updateForm();
  }

  void clearSingle() {
    singleSelectedData.value = null;
    singleSearchCtrl.clear();
    nameCtrl.clear();
    emailCtrl.clear();
    phoneCtrl.clear();
    organizationCtrl.clear();
    identityIdCtrl.clear();
    for (final c in singleExtraControllers.values) {
      c.clear();
    }
    _applyDefaultMultipleOptionsToMap(singleExtraControllers);
    updateForm();
  }

  void onGroupSelect(int index, Map<String, dynamic> item) {
    if (index >= groupVisitors.length) return;
    final v = groupVisitors[index];
    v.selectedData = item;
    v.isSearchOpen.value = false;
    final fullName = (item['name'] ?? item['visitor_name'] ?? '').toString();
    v.searchCtrl.text = fullName;
    v.fullNameCtrl.text = fullName;
    v.emailCtrl.text = (item['email'] ?? '').toString();
    v.phoneCtrl.text = (item['phone'] ?? '').toString();
    v.orgCtrl.text = _extractOrganizationName(
      item['Organization'] ?? item['organization'],
      item['company'],
    );
    v.identityCtrl.text = (item['identity_id'] ?? item['indentity_id'] ?? '').toString();
    final idType = item['identity_type_id'] ??
        item['identity_type'] ??
        item['identityType'] ??
        item['IdentityType'];
    if (idType != null && idType.toString().trim().isNotEmpty) {
      final resolved = resolveOptionValue(
        _getVisitorInfoRawOptions('identity_type'),
        idType.toString(),
      );
      v.extraControllers.putIfAbsent('identity_type', () => TextEditingController()).text = resolved;
    }
    updateForm();
  }

  void clearGroup(int index) {
    if (index >= groupVisitors.length) return;
    final v = groupVisitors[index];
    v.selectedData = null;
    v.searchCtrl.clear();
    v.fullNameCtrl.clear();
    v.emailCtrl.clear();
    v.phoneCtrl.clear();
    v.orgCtrl.clear();
    v.identityCtrl.clear();
    for (final c in v.extraControllers.values) {
      c.clear();
    }
    _applyDefaultMultipleOptionsToMap(v.extraControllers);
    updateForm();
  }

  void addGroupVisitor() {
    final entry = GroupWalkInVisitorEntry();
    final defaultRole = getDefaultVisitorRole();
    entry.role.value = defaultRole;
    _applyDefaultMultipleOptionsToMap(entry.extraControllers);
    groupVisitors.add(entry);
    selectedGroupMemberIndex.value = groupVisitors.length - 1;
    updateForm();
  }

  void removeGroupVisitor(int index) {
    if (groupVisitors.length <= 1) return;
    final entry = groupVisitors.removeAt(index);
    entry.dispose();
    if (selectedGroupMemberIndex.value >= groupVisitors.length) {
      selectedGroupMemberIndex.value = groupVisitors.length - 1;
    }
    updateForm();
  }

  // ── Image Picking (Selfie & KTP) ──────────────────────────────────────────
  Future<bool> pickImage({
    required bool isKtp,
    required bool fromCamera,
    int? groupIndex,
  }) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (file == null) return false;

      final bytes = await file.readAsBytes();
      final size = bytes.length;
      if (size > 5 * 1024 * 1024) {
        _showError('File size exceeds 5 MB');
        return false;
      }
      final ext = file.name.split('.').last.toLowerCase();
      if (!['jpg', 'jpeg', 'png'].contains(ext)) {
        _showError('Unsupported file format. Only JPG, JPEG, and PNG are allowed.');
        return false;
      }
      final uploadData = UploadedFileData(
        name: file.name,
        sizeBytes: size,
        extension: ext,
        localPath: file.path,
        bytes: bytes,
      );

      if (groupIndex != null && groupIndex < groupVisitors.length) {
        if (isKtp) {
          groupVisitors[groupIndex].ktpImage.value = uploadData;
        } else {
          groupVisitors[groupIndex].selfieImage.value = uploadData;
        }
      } else {
        if (isKtp) {
          ktpImage.value = uploadData;
        } else {
          selfieImage.value = uploadData;
        }
      }
      updateForm();
      return true;
    } catch (e) {
      debugPrint('pickImage error: $e');
      _showError('Failed to pick image.');
      return false;
    }
  }

  void removeImage({required bool isKtp, int? groupIndex}) {
    if (groupIndex != null && groupIndex < groupVisitors.length) {
      if (isKtp) {
        groupVisitors[groupIndex].ktpImage.value = null;
      } else {
        groupVisitors[groupIndex].selfieImage.value = null;
      }
    } else {
      if (isKtp) {
        ktpImage.value = null;
      } else {
        selfieImage.value = null;
      }
    }
    updateForm();
  }

  // ── Step Validation Checkers ──────────────────────────────────────────────
  bool get isStep1Valid {
    if (selectedVisitorTypeId.value.isEmpty || isGroup.value == null) return false;
    if (isGroup.value == true) {
      return groupName.value.trim().isNotEmpty && groupVisitors.isNotEmpty;
    }
    return true;
  }

  static const int minIdentityLength = 16;

  static bool isIdentityTooShort(String rawValue) {
    final len = rawValue.trim().length;
    return len > 0 && len < minIdentityLength;
  }

  static bool _isIdentityIdValid(String rawValue, {required bool isMandatory}) {
    final len = rawValue.trim().length;
    if (isMandatory) return len >= minIdentityLength;
    return len == 0 || len >= minIdentityLength;
  }

  bool get isStep2Valid {
    final fields = getVisitorInfoFormFields();
    if (isGroup.value == true) {
      if (groupName.value.trim().isEmpty) return false;
      if (groupVisitors.isEmpty) return false;
      for (final v in groupVisitors) {
        for (final f in fields) {
          final isMandatory = f['mandatory'] == true;
          final remarks = (f['remarks'] ?? '').toString().toLowerCase().trim();
          if (remarks == 'identity_id' || remarks == 'indentity_id') {
            if (!_isIdentityIdValid(v.identityCtrl.text, isMandatory: isMandatory)) {
              return false;
            }
            continue;
          }
          if (!isMandatory) continue;
          if (remarks == 'is_employee' && v.isEmployee.value == null) return false;
          if (remarks == 'name' && v.fullNameCtrl.text.trim().isEmpty) return false;
          if (remarks == 'email' && (v.emailCtrl.text.trim().isEmpty || !v.emailCtrl.text.contains('@'))) return false;
          if (remarks == 'phone' && v.phoneCtrl.text.trim().isEmpty) return false;
          if ((remarks == 'organization' || remarks == 'company') && v.orgCtrl.text.trim().isEmpty) return false;
          if (remarks == 'visitor_role' || remarks == 'role') {
            if (v.role.value.isEmpty) return false;
          }
          if (remarks != 'name' &&
              remarks != 'email' &&
              remarks != 'phone' &&
              remarks != 'organization' &&
              remarks != 'company' &&
              remarks != 'identity_id' &&
              remarks != 'indentity_id' &&
              remarks != 'visitor_role' &&
              remarks != 'role' &&
              remarks != 'is_employee' &&
              remarks != 'employee') {
            if (v.extraControllers[remarks]?.text.trim().isEmpty ?? true) {
              return false;
            }
          }
        }
      }
      return true;
    } else {
      for (final f in fields) {
        final isMandatory = f['mandatory'] == true;
        final remarks = (f['remarks'] ?? '').toString().toLowerCase().trim();
        if (remarks == 'identity_id' || remarks == 'indentity_id') {
          if (!_isIdentityIdValid(identityIdCtrl.text, isMandatory: isMandatory)) {
            return false;
          }
          continue;
        }
        if (!isMandatory) continue;
        if (remarks == 'is_employee' && isEmployee.value == null) return false;
        if (remarks == 'name' && nameCtrl.text.trim().isEmpty) return false;
        if (remarks == 'email' && (emailCtrl.text.trim().isEmpty || !emailCtrl.text.contains('@'))) return false;
        if (remarks == 'phone' && phoneCtrl.text.trim().isEmpty) return false;
        if ((remarks == 'organization' || remarks == 'company') && organizationCtrl.text.trim().isEmpty) return false;
        if (remarks == 'visitor_role' || remarks == 'role') {
          if (selectedVisitorRole.value.isEmpty) return false;
        }
        if (remarks != 'name' &&
            remarks != 'email' &&
            remarks != 'phone' &&
            remarks != 'organization' &&
            remarks != 'company' &&
            remarks != 'identity_id' &&
            remarks != 'indentity_id' &&
            remarks != 'visitor_role' &&
            remarks != 'role' &&
            remarks != 'is_employee' &&
            remarks != 'employee') {
          if (singleExtraControllers[remarks]?.text.trim().isEmpty ?? true) {
            return false;
          }
        }
      }
      return true;
    }
  }

  bool get isStep3Valid {
    // If destination site is not pre-configured, user must select it manually
    if (!hasPreSite && selectedSiteId.value.isEmpty) return false;
    // If PIC host is not pre-configured, user must select it manually
    if (!hasPreHost && selectedHostId.value.isEmpty) return false;
    // If agenda is not pre-configured, user must select it manually
    if (!hasPreAgenda) {
      if (selectedAgenda.value.isEmpty) return false;
      if (selectedAgenda.value == 'Others' && otherAgendaCtrl.text.trim().isEmpty) {
        return false;
      }
    }
    // Dates are mandatory
    if (visitStart.value == null || visitEnd.value == null) return false;
    if (visitEnd.value!.isBefore(visitStart.value!) ||
        visitEnd.value!.isAtSameMomentAs(visitStart.value!)) {
      return false;
    }
    return true;
  }

  bool get canParking {
    final raw = visitorTypeRawDetail.value;
    if (raw != null && raw['can_parking'] is bool) {
      return raw['can_parking'] as bool;
    }
    final selectedType = visitorTypes.firstWhereOrNull(
      (t) => t.id.toLowerCase() == selectedVisitorTypeId.value.toLowerCase(),
    );
    if (selectedType != null) {
      return selectedType.canParking;
    }
    return true;
  }

  void _applyNotAllowedParkingState({bool clearVehicle = false}) {
    isDriving.value = false;
    if (clearVehicle) {
      vehicleType.value = '';
      vehiclePlateCtrl.clear();
    }
    for (final v in groupVisitors) {
      v.isDriving.value = false;
      if (clearVehicle) {
        v.vehicleType.value = '';
        v.vehiclePlateCtrl.clear();
      }
    }
    hasCheckedParkingSlots.value = true;
    isLoadingParkingSlots.value = false;
    availableParkingSlots.value = 0;
    parkingAvailabilityError.value = '';
    _lastParkingQueryKey = null;
  }

  void _resetVehicleSelections() {
    isDriving.value = false;
    vehicleType.value = '';
    vehiclePlateCtrl.clear();
    for (final v in groupVisitors) {
      v.isDriving.value = false;
      v.vehicleType.value = '';
      v.vehiclePlateCtrl.clear();
    }
  }

  bool _isMemberStep4VehicleValid({
    required bool isParking,
    required String selectedVehicleType,
    required String plateText,
  }) {
    if (isVehicleTypeFieldMandatory(isCurrentlyParking: isParking) &&
        selectedVehicleType.isEmpty) {
      return false;
    }
    if (isVehiclePlateFieldMandatory(isCurrentlyParking: isParking) &&
        !isBicycle(selectedVehicleType) &&
        plateText.trim().isEmpty) {
      return false;
    }
    return true;
  }

  bool get isStep4Valid {
    if (!canParking) {
      if (isGroup.value == true) {
        return groupVisitors.every(
          (v) => _isMemberStep4VehicleValid(
            isParking: false,
            selectedVehicleType: v.vehicleType.value,
            plateText: v.vehiclePlateCtrl.text,
          ),
        );
      }
      return _isMemberStep4VehicleValid(
        isParking: false,
        selectedVehicleType: vehicleType.value,
        plateText: vehiclePlateCtrl.text,
      );
    }
    if (isGroup.value == true) {
      final anyDriving = groupVisitors.any((v) => v.isDriving.value);
      if (!anyDriving) return true;
      if (isLoadingParkingSlots.value ||
          !hasCheckedParkingSlots.value ||
          !isParkingAvailable) {
        return false;
      }
      for (final v in groupVisitors) {
        if (v.isDriving.value &&
            !_isMemberStep4VehicleValid(
              isParking: true,
              selectedVehicleType: v.vehicleType.value,
              plateText: v.vehiclePlateCtrl.text,
            )) {
          return false;
        }
      }
      return true;
    } else {
      if (!isDriving.value) return true;
      if (isLoadingParkingSlots.value ||
          !hasCheckedParkingSlots.value ||
          !isParkingAvailable) {
        return false;
      }
      return _isMemberStep4VehicleValid(
        isParking: true,
        selectedVehicleType: vehicleType.value,
        plateText: vehiclePlateCtrl.text,
      );
    }
  }

  bool get isStep5Valid => true;
  bool get isStep6Valid => true;

  bool isStepValid(int step) {
    if (step == 1) return isStep1Valid;
    if (step == 2) return isStep2Valid;
    if (step == 3) return isStep3Valid;
    if (step == 4) return isStep4Valid;
    if (step == 5) return isStep5Valid;
    if (step == 6) return isStep6Valid;
    return true;
  }

  bool get isCurrentStepValid => isStepValid(currentStep.value);

  bool canJumpToStep(int step) {
    if (currentStep.value == step) return false;
    if (step > maxSteps) return false;
    if (step == 1) return true;
    if (step == 2) return isStep1Valid;
    if (step == 3) return isStep1Valid && isStep2Valid;
    if (step == 4) return isStep1Valid && isStep2Valid && isStep3Valid;
    if (step == 5) return isStep1Valid && isStep2Valid && isStep3Valid && isStep4Valid;
    if (step == 6) return isStep1Valid && isStep2Valid && isStep3Valid && isStep4Valid && isStep5Valid;
    return false;
  }

  void goToStep(int step) {
    if (canJumpToStep(step)) {
      if (step > maxStepReached.value) {
        maxStepReached.value = step;
      }
      currentStep.value = step;
      selectedGroupMemberIndex.value = 0;
      if (hasVehicleStep && step == vehicleStepIndex) {
        invalidateStaleParkingCheck();
        fetchAvailableParkingSlots();
      }
    }
  }

  void nextStep() {
    if (!isCurrentStepValid) return;
    final next = currentStep.value + 1;
    if (next <= maxSteps) {
      if (next > maxStepReached.value) {
        maxStepReached.value = next;
      }
      currentStep.value = next;
      selectedGroupMemberIndex.value = 0;
      if (hasVehicleStep && next == vehicleStepIndex) {
        invalidateStaleParkingCheck();
        fetchAvailableParkingSlots();
      }
    }
  }

  void prevStep() {
    if (currentStep.value > 1) {
      currentStep.value--;
      selectedGroupMemberIndex.value = 0;
    }
  }

  // ── Data Fetching ─────────────────────────────────────────────────────────
  Future<void> fetchVisitorTypes() async {
    final token = _token;
    if (token == null) {
      debugPrint('fetchVisitorTypes: Bearer token is null');
      isLoadingTypes.value = false;
      updateForm();
      return;
    }
    isLoadingTypes.value = true;
    try {
      final response = await _api.getVisitorTypes(token);
      final resData = response.data;
      if (resData is Map) {
        final rawList = resData['collection'] ?? resData['data'];
        if (rawList is List) {
          final parsed = rawList
              .whereType<Map>()
              .map((e) => VisitorTypeModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          _cachedVisitorTypes = parsed;
          visitorTypes.assignAll(parsed);
        }
      } else if (resData is List) {
        final parsed = resData
            .whereType<Map>()
            .map((e) => VisitorTypeModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _cachedVisitorTypes = parsed;
        visitorTypes.assignAll(parsed);
      }
    } catch (e) {
      debugPrint('fetchVisitorTypes error: $e');
    } finally {
      isLoadingTypes.value = false;
      updateForm();
    }
  }

  Future<void> onSelectVisitorType(String id, String typeName) async {
    selectedVisitorTypeId.value = id;
    selectedVisitorTypeName.value = typeName;
    visitorTypeRawDetail.value = null;
    formStructure.value = null;
    updateForm();
    await fetchFormStructure(id);
    updateForm();
  }

  Future<void> fetchFormStructure(String id) async {
    final token = _token;
    if (token == null || id.isEmpty) return;
    isLoadingDetail.value = true;
    try {
      final response = await _api.getVisitorTypeById(token, id);
      if (response.data['status'] == 'success') {
        final collection = response.data['collection'] as Map<String, dynamic>? ?? {};
        visitorTypeRawDetail.value = collection;
        final structure = VisitorTypeDetailModel.fromJson(collection);
        formStructure.value = structure;

        // Reset single / group sub-states according to new type detail
        _resetVehicleSelections();
        if (!canParking) {
          _applyNotAllowedParkingState(clearVehicle: true);
        } else {
          hasCheckedParkingSlots.value = false;
          isLoadingParkingSlots.value = false;
          availableParkingSlots.value = null;
          parkingAvailabilityError.value = '';
          _lastParkingQueryKey = null;
        }
        final defaultRole = getDefaultVisitorRole();
        selectedVisitorRole.value = defaultRole;
        for (final v in groupVisitors) {
          v.role.value = defaultRole;
        }

        // Auto-populate Pre-configured Purpose Visit fields from visitor type (Single & Group)
        final preHost = (collection['pre_host_id'] ?? '').toString().trim();
        final preAgenda = (collection['pre_agenda'] ?? '').toString().trim();
        final preSite = (collection['pre_site_id'] ?? '').toString().trim();

        if (preHost.isNotEmpty) {
          selectedHostId.value = preHost;
          resolvePreHost(preHost);
        }
        if (preAgenda.isNotEmpty) {
          selectedAgenda.value = preAgenda;
        }
        if (preSite.isNotEmpty) {
          selectedSiteId.value = preSite;
          resolvePreSite(preSite);
        }

        // Initialize default values for multiple option fields (store backend UUID/value, e.g. identity_type)
        _applyDefaultMultipleOptionsToMap(singleExtraControllers);
        for (final v in groupVisitors) {
          _applyDefaultMultipleOptionsToMap(v.extraControllers);
        }
      }
    } catch (e) {
      debugPrint('fetchFormStructure error: $e');
    } finally {
      isLoadingDetail.value = false;
      updateForm();
    }
  }

  Future<void> fetchVisitors() async {
    final token = _token;
    if (token == null) {
      debugPrint('fetchVisitors: Token is null');
      return;
    }
    isLoadingVisitors.value = true;
    try {
      final response = await _api.getVisitors(token);
      final resData = response.data;
      if (resData is Map) {
        if (resData['status'] == 'success' ||
            resData['status_code'] == 200 ||
            response.statusCode == 200) {
          final rawList = resData['collection'] ?? resData['data'];
          if (rawList is List) {
            final parsed = rawList
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .where((e) => (e['name'] ?? e['visitor_name'] ?? '').toString().trim().isNotEmpty)
                .toList();
            _cachedAllVisitors = parsed;
            allVisitors.assignAll(parsed);
          }
        }
      } else if (resData is List) {
        final parsed = resData
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((e) => (e['name'] ?? e['visitor_name'] ?? '').toString().trim().isNotEmpty)
            .toList();
        _cachedAllVisitors = parsed;
        allVisitors.assignAll(parsed);
      }
      debugPrint('fetchVisitors loaded: ${allVisitors.length} visitors');
    } catch (e) {
      debugPrint('fetchVisitors error: $e');
    } finally {
      isLoadingVisitors.value = false;
      updateForm();
    }
  }

  Future<void> fetchEmployees() async {
    final token = _token;
    if (token == null) {
      debugPrint('fetchEmployees: Token is null');
      return;
    }
    isLoadingEmployees.value = true;
    try {
      final response = await _api.getEmployees(token);
      final resData = response.data;
      if (resData is Map) {
        if (resData['status'] == 'success' ||
            resData['status_code'] == 200 ||
            response.statusCode == 200) {
          final rawList = resData['collection'] ?? resData['data'];
          if (rawList is List) {
            _rawEmployees.clear();
            _rawEmployees.addAll(
              rawList
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .where((e) => (e['name'] ?? '').toString().trim().isNotEmpty),
            );
            _cachedRawEmployees = List.from(_rawEmployees);
            employees.value = _rawEmployees
                .map((e) => DropdownItem(
                      id: e['id']?.toString() ?? '',
                      name: e['name']?.toString() ?? '',
                    ))
                .where((item) => item.name.isNotEmpty)
                .toList();
          }
        }
      } else if (resData is List) {
        _rawEmployees.clear();
        _rawEmployees.addAll(
          resData
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((e) => (e['name'] ?? '').toString().trim().isNotEmpty),
        );
        _cachedRawEmployees = List.from(_rawEmployees);
        employees.value = _rawEmployees
            .map((e) => DropdownItem(
                  id: e['id']?.toString() ?? '',
                  name: e['name']?.toString() ?? '',
                ))
            .where((item) => item.name.isNotEmpty)
            .toList();
      }
      debugPrint('fetchEmployees loaded: ${_rawEmployees.length} employees');
    } catch (e) {
      debugPrint('fetchEmployees error: $e');
    } finally {
      isLoadingEmployees.value = false;
      updateForm();
    }
  }

  Future<void> fetchHosts() async {
    final token = _token;
    if (token == null) return;
    isLoadingHosts.value = true;
    try {
      final response = await _api.getHosts(token);
      if (response.data['status'] == 'success') {
        final collection = response.data['collection'] as List<dynamic>? ?? [];
        final parsed = collection
            .map((e) => DropdownItem(id: e['id']?.toString() ?? '', name: e['name']?.toString() ?? ''))
            .where((item) => item.name.isNotEmpty)
            .toList();
        _cachedHosts = parsed;
        hosts.assignAll(parsed);
        if (selectedHostId.value.isNotEmpty) {
          resolvePreHost(selectedHostId.value);
        }
      }
    } catch (e) {
      debugPrint('fetchHosts error: $e');
    } finally {
      isLoadingHosts.value = false;
      updateForm();
    }
  }

  Future<void> fetchSites() async {
    final token = _token;
    if (token == null) return;
    isLoadingSites.value = true;
    try {
      final response = await _api.getSitesWithToken(token);
      if (response.data['status'] == 'success') {
        final collection = response.data['collection'] as List<dynamic>? ?? [];
        final parsedMaps = collection
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _cachedRawSites = parsedMaps;
        rawSites.assignAll(parsedMaps);

        final parsed = parsedMaps
            .map((e) => DropdownItem(
                  id: e['id']?.toString() ?? '',
                  name: e['name']?.toString() ?? '',
                ))
            .where((item) => item.name.isNotEmpty)
            .toList();
        _cachedSites = parsed;
        sites.assignAll(parsed);

        // Re-resolve selected parent/child if selectedSiteId is already set
        if (selectedSiteId.value.isNotEmpty) {
          final found = parsedMaps.firstWhereOrNull(
            (s) =>
                (s['id'] ?? '').toString().toLowerCase() ==
                selectedSiteId.value.toLowerCase(),
          );
          if (found != null) {
            final isChild = found['is_child'] == true ||
                found['is_child'] == 1 ||
                found['is_child'] == 'true';
            if (isChild) {
              final pRef = (found['parent'] ?? found['parent_id'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();
              final parent = parsedMaps.firstWhereOrNull(
                (s) =>
                    (s['id'] ?? '').toString().trim().toLowerCase() == pRef,
              );
              selectedParentSite.value = parent;
              selectedChildSite.value = found;
              selectedSiteName.value = (found['name'] ?? '').toString();
            } else {
              selectedParentSite.value = found;
              selectedChildSite.value = null;
              selectedSiteName.value = (found['name'] ?? '').toString();
            }
          }
        }
      }
    } catch (e) {
      debugPrint('fetchSites error: $e');
    } finally {
      isLoadingSites.value = false;
      updateForm();
    }
  }

  String? _buildCurrentParkingQueryKey() {
    final preSite =
        (visitorTypeRawDetail.value?['pre_site_id'] ?? '').toString().trim();
    final effSiteId =
        selectedSiteId.value.isNotEmpty ? selectedSiteId.value.trim() : preSite;
    final effVisitorTypeId = selectedVisitorTypeId.value.trim();
    final start = visitStart.value;
    final end = visitEnd.value;
    if (effSiteId.isEmpty ||
        effVisitorTypeId.isEmpty ||
        start == null ||
        end == null) {
      return null;
    }
    final startIso = '${start.toUtc().toIso8601String().substring(0, 19)}Z';
    final endIso = '${end.toUtc().toIso8601String().substring(0, 19)}Z';
    return '$effSiteId|$effVisitorTypeId|$startIso|$endIso';
  }

  /// Clear previously checked parking availability if site, type, or schedule changed.
  void invalidateStaleParkingCheck() {
    if (!canParking) {
      _applyNotAllowedParkingState();
      updateForm();
      return;
    }
    final currentKey = _buildCurrentParkingQueryKey();
    if (_lastParkingQueryKey != null && _lastParkingQueryKey != currentKey) {
      hasCheckedParkingSlots.value = false;
      availableParkingSlots.value = null;
      parkingAvailabilityError.value = '';
      _lastParkingQueryKey = null;
      updateForm();
    }
  }

  /// Fetch available parking slots for the selected site, visitor type, and visit schedule.
  Future<void> fetchAvailableParkingSlots({bool force = false}) async {
    if (!canParking) {
      _applyNotAllowedParkingState();
      updateForm();
      return;
    }
    final token = _token;
    final preSite =
        (visitorTypeRawDetail.value?['pre_site_id'] ?? '').toString().trim();
    final effSiteId =
        selectedSiteId.value.isNotEmpty ? selectedSiteId.value.trim() : preSite;
    final effVisitorTypeId = selectedVisitorTypeId.value.trim();
    final start = visitStart.value;
    final end = visitEnd.value;

    if (token == null ||
        effSiteId.isEmpty ||
        effVisitorTypeId.isEmpty ||
        start == null ||
        end == null) {
      hasCheckedParkingSlots.value = false;
      availableParkingSlots.value = null;
      parkingAvailabilityError.value = '';
      _lastParkingQueryKey = null;
      return;
    }

    final startIso = '${start.toUtc().toIso8601String().substring(0, 19)}Z';
    final endIso = '${end.toUtc().toIso8601String().substring(0, 19)}Z';
    final queryKey = '$effSiteId|$effVisitorTypeId|$startIso|$endIso';

    if (!force &&
        _lastParkingQueryKey == queryKey &&
        (isLoadingParkingSlots.value || hasCheckedParkingSlots.value)) {
      return;
    }

    _lastParkingQueryKey = queryKey;
    isLoadingParkingSlots.value = true;
    parkingAvailabilityError.value = '';
    updateForm();

    try {
      final response = await _api.getAvailableParkingSlot(
        token,
        siteId: effSiteId,
        visitorTypeId: effVisitorTypeId,
        startDate: startIso,
        endDate: endIso,
      );

      final resData = response.data;
      hasCheckedParkingSlots.value = true;
      if (response.statusCode == 200 && resData is Map) {
        final parsedCount = _parseAvailableParkingSlots(resData);
        if (parsedCount != null) {
          availableParkingSlots.value = parsedCount;
          parkingAvailabilityError.value = '';
        } else {
          availableParkingSlots.value = null;
          parkingAvailabilityError.value =
              (resData['msg'] ?? resData['message'] ?? 'Unable to parse parking slots')
                  .toString();
        }
      } else if (response.statusCode == 200 && (resData is num || resData is List)) {
        final parsedCount = _parseAvailableParkingSlots(resData);
        availableParkingSlots.value = parsedCount;
        parkingAvailabilityError.value = '';
      } else {
        availableParkingSlots.value = null;
        if (resData is Map) {
          parkingAvailabilityError.value =
              (resData['msg'] ?? resData['message'] ?? 'Parking info unavailable')
                  .toString();
        } else {
          parkingAvailabilityError.value =
              'Parking info unavailable (${response.statusCode ?? '-'})';
        }
      }
    } catch (e) {
      debugPrint('fetchAvailableParkingSlots error: $e');
      hasCheckedParkingSlots.value = true;
      availableParkingSlots.value = null;
      parkingAvailabilityError.value = 'Failed to load parking availability';
    } finally {
      isLoadingParkingSlots.value = false;
      updateForm();
    }
  }

  int? _parseAvailableParkingSlots(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());

    if (raw is List) {
      if (raw.isEmpty) return 0;
      final first = raw.first;
      if (first is Map) {
        // Count items flagged available if status/availability key exists; else total items.
        final hasAvailFlag = first.containsKey('is_available') ||
            first.containsKey('available') ||
            first.containsKey('isAvailable');
        if (hasAvailFlag) {
          return raw.where((e) {
            if (e is! Map) return false;
            return e['is_available'] == true ||
                e['available'] == true ||
                e['isAvailable'] == true;
          }).length;
        }
      }
      return raw.length;
    }

    if (raw is Map) {
      final collection = raw['collection'] ?? raw['data'] ?? raw['result'];
      if (collection != null && collection != raw) {
        final nested = _parseAvailableParkingSlots(collection);
        if (nested != null) return nested;
      }

      const candidateKeys = [
        'total_available_visitor_slot',
        'total_available_slot',
        'available_slots',
        'available_slot',
        'available',
        'total_available',
        'slot_available',
        'remaining_slots',
        'remaining',
        'quota',
        'count',
        'slots',
        'slot',
        'total',
      ];
      for (final key in candidateKeys) {
        if (raw.containsKey(key) && raw[key] != null) {
          final v = raw[key];
          if (v is num) return v.toInt();
          if (v is String) {
            final parsed = int.tryParse(v.trim());
            if (parsed != null) return parsed;
          }
        }
      }

      if (raw['is_available'] == false || raw['is_full'] == true) {
        return 0;
      }
    }

    return null;
  }

  List<Map<String, dynamic>> getFilteredEmployees([String? query]) {
    final q = (query ?? singleSearchCtrl.text).toLowerCase().trim();
    return _rawEmployees.where((e) {
      final rawName = (e['name'] ?? '').toString().trim();
      if (rawName.isEmpty) return false;
      if (q.isEmpty) return true;
      final name = rawName.toLowerCase();
      final email = (e['email'] ?? '').toString().toLowerCase();
      final phone = (e['phone'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q) || phone.contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> getFilteredVisitors([String? query]) {
    final q = (query ?? singleSearchCtrl.text).toLowerCase().trim();
    return allVisitors.where((v) {
      final rawName = (v['name'] ?? v['visitor_name'] ?? '').toString().trim();
      if (rawName.isEmpty) return false;
      if (q.isEmpty) return true;
      final name = rawName.toLowerCase();
      final email = (v['email'] ?? '').toString().toLowerCase();
      final phone = (v['phone'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q) || phone.contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get filteredEmployees => getFilteredEmployees();
  List<Map<String, dynamic>> get filteredVisitors => getFilteredVisitors();

  // ── Dynamic Question Page Builder (Exact match to dekstop_tablet_vms) ─────
  Future<List<Map<String, dynamic>>> _buildDynamicQuestionPage({
    required String name,
    required String email,
    required String phone,
    required String org,
    required String identity,
    required bool isEmployee,
    required String? role,
    required String employeeId,
    required Map<String, TextEditingController> extraCtrls,
    required String hostId,
    required String agenda,
    required String siteId,
    required DateTime? start,
    required DateTime? end,
    required bool isDriving,
    required String? vehicleType,
    required String vehiclePlate,
    required UploadedFileData? selfieImage,
    required UploadedFileData? ktpImage,
  }) async {
    final startIso = start?.toUtc().toIso8601String().substring(0, 19);
    final endIso = end?.toUtc().toIso8601String().substring(0, 19);

    final preSite = (visitorTypeRawDetail.value?['pre_site_id'] ?? '').toString().trim();
    final preHost = (visitorTypeRawDetail.value?['pre_host_id'] ?? '').toString().trim();
    final preAgenda = (visitorTypeRawDetail.value?['pre_agenda'] ?? '').toString().trim();

    final effSiteId = siteId.isNotEmpty ? siteId : preSite;
    final effHostId = hostId.isNotEmpty ? hostId : preHost;
    final effAgenda = agenda.isNotEmpty ? agenda : preAgenda;

    // Upload Selfie Image to CDN if present
    String? uploadedSelfiePath;
    if (selfieImage != null && selfieImage.bytes != null) {
      uploadedSelfiePath = await _api.uploadCdnFile(
        selfieImage.bytes!,
        selfieImage.name,
        path: 'face',
      );
    }

    // Upload KTP Image to CDN if present
    String? uploadedKtpPath;
    if (ktpImage != null && ktpImage.bytes != null) {
      uploadedKtpPath = await _api.uploadCdnFile(
        ktpImage.bytes!,
        ktpImage.name,
        path: 'face',
      );
    }

    final sectionsRaw = visitorTypeRawDetail.value?['section_page_visitor_types'] as List<dynamic>?;

    if (sectionsRaw != null && sectionsRaw.isNotEmpty) {
      final List<Map<String, dynamic>> questionPages = [];

      for (var s in sectionsRaw) {
        if (s is! Map) continue;
        final sec = Map<String, dynamic>.from(s);
        final secId = (sec['id'] ?? sec['Id'])?.toString() ?? '';
        final secSort = sec['sort'] ?? 0;
        final secName = sec['name']?.toString() ?? '';
        final secStatus = sec['status'] ?? 0;
        final isDoc = sec['is_document'] == true;
        final canMulti = sec['can_multiple_used'] ?? false;
        final selfOnly = sec['self_only'] ?? false;
        final foreignId = sec['foreign_id']?.toString() ?? '';

        final formListRaw = (sec['visit_form'] as List<dynamic>?) ??
            (sec['pra_form'] as List<dynamic>?) ??
            (sec['form'] as List<dynamic>?) ??
            [];

        final List<Map<String, dynamic>> builtFormList = [];

        for (var f in formListRaw) {
          if (f is! Map) continue;
          final field = Map<String, dynamic>.from(f);
          final remarks = (field['remarks'] ?? '').toString().toLowerCase().trim();
          final fieldType = field['field_type'] ?? 0;
          final customFieldId = field['custom_field_id']?.toString() ?? '';
          final shortName = field['short_name']?.toString() ?? '';
          final longText = field['long_display_text']?.toString() ?? '';
          final isPrimary = field['is_primary'] ?? false;
          final isEnable = field['is_enable'] ?? true;
          final mandatory = field['mandatory'] ?? false;
          final multiOpts = field['multiple_option_fields'] ?? [];
          final vFormType = field['visitor_form_type'] ?? 1;

          Map<String, dynamic> formItem = {
            'sort': field['sort'] ?? builtFormList.length,
            'short_name': shortName,
            'long_display_text': longText,
            'field_type': fieldType,
            'is_primary': isPrimary,
            'is_enable': isEnable,
            'mandatory': mandatory,
            'remarks': remarks,
            if (customFieldId.isNotEmpty) 'custom_field_id': customFieldId,
            'multiple_option_fields': multiOpts,
            'visitor_form_type': vFormType,
          };

          if (isDoc || fieldType == 10 || fieldType == 12 || fieldType == 11) {
            // Document section (Selfie / KTP)
            if (remarks.contains('selfie') || fieldType == 10) {
              formItem['answer_file'] = uploadedSelfiePath;
            } else if (remarks.contains('identity') || remarks.contains('ktp') || fieldType == 12) {
              formItem['answer_file'] = uploadedKtpPath;
            } else {
              formItem['answer_file'] = null;
            }
          } else if (fieldType == 9 || fieldType == 4) {
            // Date Time fields
            if (remarks == 'visitor_period_start') {
              formItem['answer_datetime'] = startIso;
            } else if (remarks == 'visitor_period_end') {
              formItem['answer_datetime'] = endIso;
            } else {
              formItem['answer_datetime'] = null;
            }
          } else {
            // Text / Dropdown / Radio fields
            if (remarks == 'name') {
              formItem['answer_text'] = name;
            } else if (remarks == 'email') {
              formItem['answer_text'] = email;
            } else if (remarks == 'phone') {
              formItem['answer_text'] = phone;
            } else if (remarks == 'organization' || remarks == 'company') {
              formItem['answer_text'] = org;
            } else if (remarks == 'identity_id' || remarks == 'indentity_id') {
              formItem['answer_text'] = identity;
            } else if (remarks == 'is_employee') {
              formItem['answer_text'] = isEmployee ? 'true' : 'false';
            } else if (remarks == 'employee') {
              formItem['answer_text'] = employeeId;
            } else if (remarks == 'visitor_role' || remarks == 'role') {
              formItem['answer_text'] = role ?? '';
            } else if (remarks == 'site_place' || remarks == 'destination') {
              formItem['answer_text'] = effSiteId;
            } else if (remarks == 'host' || remarks == 'pic_host') {
              formItem['answer_text'] = effHostId;
            } else if (remarks == 'agenda') {
              formItem['answer_text'] = effAgenda;
            } else if (remarks == 'is_driving') {
              final effIsDriving = canParking ? isDriving : false;
              formItem['answer_text'] = effIsDriving ? 'true' : 'false';
            } else if (remarks == 'vehicle_type' || remarks == 'vehicle_id') {
              final shouldIncludeVehicle = !canParking || isDriving;
              formItem['answer_text'] =
                  (shouldIncludeVehicle && vehicleType?.isNotEmpty == true)
                      ? vehicleType
                      : null;
            } else if (remarks == 'vehicle_plate') {
              final shouldIncludeVehicle = !canParking || isDriving;
              formItem['answer_text'] =
                  (!shouldIncludeVehicle || isBicycle(vehicleType))
                      ? null
                      : (vehiclePlate.trim().isNotEmpty
                          ? vehiclePlate.trim()
                          : null);
            } else {
              final rawAnswer = extraCtrls[remarks]?.text.trim() ?? '';
              formItem['answer_text'] = (multiOpts is List && multiOpts.isNotEmpty)
                  ? resolveOptionValue(multiOpts, rawAnswer)
                  : rawAnswer;
            }
          }

          builtFormList.add(formItem);
        }

        questionPages.add({
          if (secId.isNotEmpty) 'id': secId,
          'sort': secSort,
          'name': secName,
          'status': secStatus,
          'is_document': isDoc,
          'can_multiple_used': canMulti,
          'self_only': selfOnly,
          'foreign_id': foreignId,
          'form': builtFormList,
        });
      }

      return questionPages;
    }

    return [];
  }

  // ── SUBMIT FORM ───────────────────────────────────────────────────────────
  Future<bool> submitForm() async {
    if (isSubmitting.value) {
      debugPrint('[submitForm] Blocked duplicate submission: already in progress.');
      return false;
    }
    final token = _token;
    if (token == null) {
      _showError('Autentikasi gagal. Silakan login kembali.');
      return false;
    }

    isSubmitting.value = true;
    try {
      final visitorTypeId = selectedVisitorTypeId.value;
      final preSite = (visitorTypeRawDetail.value?['pre_site_id'] ?? '').toString().trim();
      final preHost = (visitorTypeRawDetail.value?['pre_host_id'] ?? '').toString().trim();
      final preAgenda = (visitorTypeRawDetail.value?['pre_agenda'] ?? '').toString().trim();

      final siteId = selectedSiteId.value.isNotEmpty ? selectedSiteId.value : preSite;
      final hostId = selectedHostId.value.isNotEmpty ? selectedHostId.value : preHost;
      final resolvedAgenda = selectedAgenda.value.isNotEmpty
          ? (selectedAgenda.value == 'Others' ? otherAgendaCtrl.text.trim() : selectedAgenda.value)
          : preAgenda;
      final resolvedRole = selectedVisitorRole.value.isNotEmpty
          ? selectedVisitorRole.value
          : getDefaultVisitorRole();

      Map<String, dynamic> body;

      if (isGroup.value == true) {
        // Group Mode -> POST /api/operator-invitation/new-visit-group
        final List<Map<String, dynamic>> dataVisitors = [];

        final primaryVisitor = groupVisitors.isNotEmpty ? groupVisitors.first : null;
        final primaryName = primaryVisitor?.fullNameCtrl.text.trim() ?? '';
        final primaryEmail = primaryVisitor?.emailCtrl.text.trim() ?? '';
        final primaryPhone = primaryVisitor?.phoneCtrl.text.trim() ?? '';

        for (final v in groupVisitors) {
          final memberEmployeeId = (v.isEmployee.value == true)
              ? (v.selectedData?['id'] ?? v.selectedData?['employee_id'] ?? '').toString()
              : '';

          final memberQuestionPages = await _buildDynamicQuestionPage(
            name: v.fullNameCtrl.text.trim(),
            email: v.emailCtrl.text.trim(),
            phone: v.phoneCtrl.text.trim(),
            org: v.orgCtrl.text.trim(),
            identity: v.identityCtrl.text.trim(),
            isEmployee: v.isEmployee.value == true,
            role: v.role.value.isNotEmpty ? v.role.value : resolvedRole,
            employeeId: memberEmployeeId,
            extraCtrls: v.extraControllers,
            hostId: hostId,
            agenda: resolvedAgenda,
            siteId: siteId,
            start: visitStart.value,
            end: visitEnd.value,
            isDriving: v.isDriving.value,
            vehicleType: v.vehicleType.value,
            vehiclePlate: v.vehiclePlateCtrl.text.trim(),
            selfieImage: v.selfieImage.value,
            ktpImage: v.ktpImage.value,
          );

          dataVisitors.add({'question_page': memberQuestionPages});
        }

        final groupObject = {
          'visitor_type': visitorTypeId,
          'is_group': true,
          'type_registered': 1,
          'tz': 'Asia/Jakarta',
          if (siteId.isNotEmpty) 'registered_site': siteId,
          'group_code': groupCode.value,
          'group_name': groupName.value.trim(),
          'data_visitor': dataVisitors,
          'flow': 'Invitation',
        };

        body = {
          'list_group': [groupObject],
        };
      } else {
        // Single Mode -> POST /api/visitor/new-visit
        final singleEmployeeId = (isEmployee.value == true)
            ? (singleSelectedData.value?['id'] ?? singleSelectedData.value?['employee_id'] ?? '').toString()
            : '';

        final singleQuestionPages = await _buildDynamicQuestionPage(
          name: nameCtrl.text.trim(),
          email: emailCtrl.text.trim(),
          phone: phoneCtrl.text.trim(),
          org: organizationCtrl.text.trim(),
          identity: identityIdCtrl.text.trim(),
          isEmployee: isEmployee.value == true,
          role: resolvedRole,
          employeeId: singleEmployeeId,
          extraCtrls: singleExtraControllers,
          hostId: hostId,
          agenda: resolvedAgenda,
          siteId: siteId,
          start: visitStart.value,
          end: visitEnd.value,
          isDriving: isDriving.value,
          vehicleType: vehicleType.value,
          vehiclePlate: vehiclePlateCtrl.text.trim(),
          selfieImage: selfieImage.value,
          ktpImage: ktpImage.value,
        );

        body = {
          'visitor_type': visitorTypeId,
          'type_registered': 1,
          'is_group': false,
          'tz': 'Asia/Jakarta',
          if (siteId.isNotEmpty) 'registered_site': siteId,
          'flow': 'Invitation',
          'is_self_registered': true,
          'filled_by_relationship': 'Admin',
          'data_visitor': [
            {'question_page': singleQuestionPages},
          ],
        };
      }

      final payloadJson = jsonEncode(body);
      debugPrint('=== SUBMIT PAYLOAD ===');
      const chunkSize = 800;
      for (int i = 0; i < payloadJson.length; i += chunkSize) {
        debugPrint(
          payloadJson.substring(
            i,
            i + chunkSize > payloadJson.length ? payloadJson.length : i + chunkSize,
          ),
        );
      }

      final response = (isGroup.value == true)
          ? await _api.submitNewVisitGroup(token, body)
          : await _api.submitNewVisit(token, body);

      debugPrint('=== SUBMIT RESPONSE ===');
      debugPrint(jsonEncode(response.data));

      final rawData = response.data;
      if (rawData is! Map) {
        _showError(Get.locale?.languageCode == 'id'
            ? 'Format respon server tidak sesuai.'
            : 'Server error: Invalid response format.');
        return false;
      }

      final data = rawData;
      final status = data['status']?.toString().toLowerCase() ?? '';
      final statusCode = data['status_code'] ?? response.statusCode;
      final collectionMap = data['collection'] is Map ? data['collection'] as Map : null;
      final transactionStatus = collectionMap?['transaction_status']?.toString() ?? '';

      // Determine success:
      // Must not be explicitly 'error' or 'failed', and matches standard success criteria
      final isNotExplicitError = status != 'error' && status != 'failed';
      final isSuccess = isNotExplicitError &&
          (status == 'success' ||
              statusCode == 200 ||
              statusCode == 201 ||
              transactionStatus == 'UnderCreated');

      if (isSuccess) {
        final successMsg = data['msg']?.toString() ??
            data['message']?.toString() ??
            (Get.locale?.languageCode == 'id'
                ? 'Undangan berhasil dibuat!'
                : 'Invitation created successfully!');
        if (!isDuplicateMode.value) {
          Get.snackbar(
            Get.locale?.languageCode == 'id' ? 'Sukses' : 'Success',
            successMsg,
            backgroundColor: Colors.green,
            colorText: Colors.white,
            snackPosition: SnackPosition.TOP,
          );
        }

        // Auto Refresh Invitation List & activity counts if available
        if (Get.isRegistered<InvitationController>()) {
          final invCtrl = Get.find<InvitationController>();
          invCtrl.fetchOngoingInvitations(isSilent: true);
          invCtrl.fetchVisitorTodayCount();
          invCtrl.fetchDashboardOverview(isSilent: true);
          invCtrl.triggerActivityRefresh();
        }

        return true;
      } else {
        // Extract error message safely from various backend conventions (matching web implementation)
        String? errorMsg;
        if (data['collection'] is List && (data['collection'] as List).isNotEmpty) {
          final collectionList = data['collection'] as List;
          final List<String> extracted = [];
          for (final item in collectionList) {
            if (item is Map) {
              if (item['error'] is List) {
                for (final err in item['error'] as List) {
                  if (err is Map && err['message'] != null) {
                    extracted.add(err['message'].toString());
                  } else if (err != null) {
                    extracted.add(err.toString());
                  }
                }
              } else if (item['message'] != null) {
                extracted.add(item['message'].toString());
              } else if (item['msg'] != null) {
                extracted.add(item['msg'].toString());
              }
            } else if (item != null) {
              extracted.add(item.toString());
            }
          }
          if (extracted.isNotEmpty) {
            errorMsg = extracted.join('\n');
          }
        }

        if (errorMsg == null || errorMsg.trim().isEmpty) {
          if (data['msg'] != null && data['msg'].toString().trim().isNotEmpty) {
            errorMsg = data['msg'].toString();
          } else if (data['message'] != null && data['message'].toString().trim().isNotEmpty) {
            errorMsg = data['message'].toString();
          } else if (data['error'] != null && data['error'].toString().trim().isNotEmpty) {
            errorMsg = data['error'].toString();
          } else if (data['errors'] != null) {
            if (data['errors'] is Map) {
              final errMap = data['errors'] as Map;
              final firstKey = errMap.keys.firstOrNull;
              if (firstKey != null) {
                final val = errMap[firstKey];
                if (val is List && val.isNotEmpty) {
                  errorMsg = val.first.toString();
                } else {
                  errorMsg = val.toString();
                }
              }
            } else if (data['errors'] is List && (data['errors'] as List).isNotEmpty) {
              errorMsg = (data['errors'] as List).first.toString();
            }
          }
        }

        final lowerMsg = (errorMsg ?? '').toLowerCase();
        final isBlocked = lowerMsg.contains('block') || lowerMsg.contains('blacklist');

        if (isBlocked) {
          _showError(Get.locale?.languageCode == 'id'
              ? 'Pengunjung tidak dapat didaftarkan: Satu atau lebih pengunjung sedang diblokir atau masuk daftar hitam (blacklist) di sistem.'
              : 'Cannot submit invitation: One or more visitors are currently blocked or blacklisted in the system.');
        } else {
          _showError(errorMsg ??
              (Get.locale?.languageCode == 'id'
                  ? 'Terjadi kesalahan saat memproses undangan.'
                  : 'An error occurred while processing the invitation.'));
        }
        return false;
      }
    } catch (e) {
      debugPrint('submitForm error: $e');
      _showError('Gagal mengirim pendaftaran.');
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  // ── Autofill for Duplicate ────────────────────────────────────────────────
  Future<void> autofillFromAccessPass(
    AccessPassModel model, {
    List<Map<String, dynamic>>? subVisitors,
  }) async {
    resetFields();
    isDuplicateMode.value = true;

    selectedVisitorTypeId.value = model.visitorTypeId;
    selectedVisitorTypeName.value = model.visitorTypeName;
    await fetchFormStructure(model.visitorTypeId);

    final hasGroupFlag = model.isGroup || model.groupName.isNotEmpty || (subVisitors != null && subVisitors.length > 1);
    isGroup.value = hasGroupFlag;

    if (hasGroupFlag) {
      groupName.value = '';
      groupNameCtrl.clear();
      groupCode.value = _generateGroupCode();
      groupVisitors.clear();
      if (subVisitors != null && subVisitors.isNotEmpty) {
        for (final sub in subVisitors) {
          final row = GroupWalkInVisitorEntry();
          row.fullNameCtrl.text = sub['visitor_name']?.toString() ?? sub['name']?.toString() ?? '';
          row.emailCtrl.text = sub['visitor_email']?.toString() ?? sub['email']?.toString() ?? '';
          row.phoneCtrl.text = sub['visitor_phone']?.toString() ?? sub['phone']?.toString() ?? '';
          row.orgCtrl.text = sub['visitor_organization_name']?.toString() ?? sub['organization']?.toString() ?? '';
          row.identityCtrl.text = sub['visitor_identity_id']?.toString() ?? sub['identity_id']?.toString() ?? '';
          row.role.value = sub['visitor_role']?.toString() ?? model.visitorRole;
          groupVisitors.add(row);
        }
      }
    } else {
      nameCtrl.text = model.visitorName;
      emailCtrl.text = model.visitorEmail;
      phoneCtrl.text = model.visitorPhone;
      organizationCtrl.text = model.visitorOrganizationName;
      identityIdCtrl.text = model.visitorIdentityId;
      selectedVisitorRole.value = model.visitorRole;
    }

    selectedAgenda.value = model.agenda.isNotEmpty ? model.agenda : 'Meeting';
    selectedSiteId.value = model.sitePlaceId ?? model.siteId;
    selectedSiteName.value = model.sitePlaceName;
    selectedHostId.value = model.host;
    visitStart.value = model.visitorPeriodStart;
    visitEnd.value = isInvalidPeriodEnd(
      model.visitorPeriodEnd,
      start: model.visitorPeriodStart,
    )
        ? null
        : model.visitorPeriodEnd;

    currentStep.value = 1;
    maxStepReached.value = 1;
    updateForm();
  }

  void _showError(String message) {
    Get.snackbar(
      Get.locale?.languageCode == 'id' ? 'Peringatan' : 'Warning',
      message,
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
      snackPosition: SnackPosition.TOP,
      duration: const Duration(seconds: 4),
    );
  }
}
