import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../data/datasources/api_service.dart';
import '../../../../data/datasources/hive_service.dart';
import '../../../../data/models/access_pass_model.dart';
import '../../../../data/models/approval_ticket_model.dart';
import '../../../../data/models/dashboard_overview_model.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

List<AccessPassModel> _parseAccessPassData(dynamic responseData) {
  if (responseData is! List) return [];
  final List<AccessPassModel> list = [];
  for (final trx in responseData) {
    try {
      if (trx is Map) {
        list.add(AccessPassModel.fromJson(Map<String, dynamic>.from(trx)));
      }
    } catch (e) {
      debugPrint('Error parsing AccessPassModel item: $e');
    }
  }
  return list;
}

List<ApprovalTicketModel> _parseApprovalTicketData(dynamic responseData) {
  final collection = responseData as List<dynamic>? ?? [];
  return collection
      .map((e) => ApprovalTicketModel.fromJson(e as Map<String, dynamic>))
      .toList();
}

class InvitationController extends GetxController {
  final ApiService _api = ApiService();
  final HiveService _hive = HiveService();

  final RxList<AccessPassModel> allInvitations = <AccessPassModel>[].obs;
  final RxList<AccessPassModel> allRawVisitors = <AccessPassModel>[].obs;
  final RxInt visitorTodayCount = 0.obs;
  final RxBool isVisitorTodayLoading = false.obs;
  int _visitorTodayFetchId = 0;
  final RxMap<String, int> transactionVisitorCounts = <String, int>{}.obs;
  final RxMap<String, List<AccessPassModel>> transactionVisitorsCache =
      <String, List<AccessPassModel>>{}.obs;
  final RxList<AccessPassModel> ongoingInvitations = <AccessPassModel>[].obs;
  final RxList<AccessPassModel> quickAccessInvitations =
      <AccessPassModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isNewestFirst = true.obs; // Default: Terbaru di atas

  // Dashboard Overview state (/api/dashboard-visitor/overview)
  final Rxn<DashboardOverviewModel> dashboardOverview =
      Rxn<DashboardOverviewModel>();
  final RxBool isDashboardOverviewLoading = false.obs;
  final RxString dashboardOverviewError = ''.obs;

  // Approval Ticket States
  final RxList<ApprovalTicketModel> approvalTickets =
      <ApprovalTicketModel>[].obs;
  final RxBool isApprovalLoading = false.obs;

  // Persistent date filters for Approval tabs
  DateTime? approvalPendingStartDate;
  DateTime? approvalPendingEndDate;
  DateTime? approvalApprovedStartDate;
  DateTime? approvalApprovedEndDate;
  DateTime? approvalRejectedStartDate;
  DateTime? approvalRejectedEndDate;

  bool hasShownPendingPopup = false;
  Timer? _reminderTimer;
  Timer? _countdownTimer;
  Timer? _activitiesTimer;
  int _pendingPollCount = 0;
  final RxInt reminderCountdown = 0.obs;
  final RxSet<String> postponedTicketIds = <String>{}.obs;
  final RxMap<String, String> ticketVisitorNames = <String, String>{}.obs;
  final RxSet<String> unreadTicketIds = <String>{}.obs;
  final Set<String> _resolvedTickets = {};
  final Set<String> _pendingFetches = {};

  void startReminderTimer(
    int minutes,
    String ticketId,
    VoidCallback onTrigger,
  ) {
    postponedTicketIds.add(ticketId);

    if (_reminderTimer == null) {
      reminderCountdown.value = minutes * 60;
      _countdownTimer?.cancel();
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (reminderCountdown.value > 0) {
          reminderCountdown.value--;
        } else {
          timer.cancel();
        }
      });

      _reminderTimer = Timer(Duration(minutes: minutes), () {
        hasShownPendingPopup = false;
        reminderCountdown.value = 0;
        _countdownTimer?.cancel();
        _countdownTimer = null;
        _reminderTimer = null;
        onTrigger();
      });
    }
  }

  void cancelReminderTimer() {
    _reminderTimer?.cancel();
    _reminderTimer = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    reminderCountdown.value = 0;
    postponedTicketIds.clear();
  }

  final Rx<DateTime?> startDate = Rx<DateTime?>(null);
  final Rx<DateTime?> endDate = Rx<DateTime?>(null);
  final Rx<DateTime> selectedDashboardDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  ).obs;
  final RxString selectedSiteId = ''.obs;
  final RxString selectedSiteName = ''.obs;
  final RxString selectedStatus = ''.obs;
  final RxString selectedFlow = ''.obs;

  // Invitation Pagination States
  final RxInt invitationCurrentPage = 0.obs;
  final RxInt invitationPageSize = 10.obs;
  final RxInt invitationTotalRecords = 0.obs;

  // Share Link Tab filters
  final Rx<DateTime?> startDateShare = Rx<DateTime?>(null);
  final Rx<DateTime?> endDateShare = Rx<DateTime?>(null);
  final RxString selectedSiteIdShare = ''.obs;
  final RxString selectedSiteNameShare = ''.obs;
  final RxString selectedStatusShare = ''.obs;

  // Quick Access Tab filters
  final Rx<DateTime?> startDateQuick = Rx<DateTime?>(null);
  final Rx<DateTime?> endDateQuick = Rx<DateTime?>(null);
  final RxString selectedSiteIdQuick = ''.obs;
  final RxString selectedSiteNameQuick = ''.obs;
  final RxString selectedStatusQuick = ''.obs;

  // Quick Access Pagination States
  final RxInt quickCurrentPage = 0.obs;
  final RxInt quickPageSize = 10.obs;
  final RxInt quickTotalRecords = 0.obs;

  void triggerActivityRefresh() {
    _pendingPollCount = 5;
    fetchTodayActivities(isSilent: true);

    if (_activitiesTimer == null || !_activitiesTimer!.isActive) {
      _activitiesTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
        if (_pendingPollCount > 0) {
          fetchTodayActivities(isSilent: true);
          _pendingPollCount--;
        } else {
          timer.cancel();
          _activitiesTimer = null;
        }
      });
    }
  }

  @override
  void onInit() {
    super.onInit();
    ever(allRawVisitors, (_) => fetchVisitorTodayCount());
    ever(selectedDashboardDate, (d) {
      fetchDashboardOverview(date: d);
      fetchTodayActivities();
      fetchVisitorTodayCount();
    });

    // ── STAGE 1: Immediate & High Priority (Critical for Home Screen) ──
    fetchOngoingInvitations();
    fetchApprovalTickets();
    fetchDashboardOverview();

    // ── STAGE 2: Secondary Data (Staggered by 400ms after initial build) ──
    Future.delayed(const Duration(milliseconds: 400), () {
      if (isClosed) return;
      fetchDashboardShareLinks();
      fetchTodayActivities(isSilent: true);
    });

    // ── STAGE 3: Background / On-demand Masters (Deferred by 1500ms) ──
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (isClosed) return;
      fetchMasterData();
    });
  }

  @override
  void onClose() {
    _reminderTimer?.cancel();
    _activitiesTimer?.cancel();
    super.onClose();
  }

  void setFilters({
    DateTime? start,
    DateTime? end,
    String? siteId,
    String? siteName,
    String? status,
    String? flow,
  }) {
    invitationCurrentPage.value = 0;
    startDate.value = start;
    endDate.value = end;
    selectedSiteId.value = siteId ?? '';
    selectedSiteName.value = siteName ?? '';
    selectedStatus.value = status ?? '';
    selectedFlow.value = flow ?? '';
    _applyFilters();
  }

  void setQuickFilters({
    DateTime? start,
    DateTime? end,
    String? siteId,
    String? siteName,
    String? status,
  }) {
    quickCurrentPage.value = 0;
    startDateQuick.value = start;
    endDateQuick.value = end;
    selectedSiteIdQuick.value = siteId ?? '';
    selectedSiteNameQuick.value = siteName ?? '';
    selectedStatusQuick.value = status ?? '';
    _applyFilters();
  }

  void setShareFilters({
    DateTime? start,
    DateTime? end,
    String? siteId,
    String? siteName,
    String? status,
  }) {
    shareLinkCurrentPage.value = 0;
    startDateShare.value = start;
    endDateShare.value = end;
    selectedSiteIdShare.value = siteId ?? '';
    selectedSiteNameShare.value = siteName ?? '';
    selectedStatusShare.value = status ?? '';
    _applyShareFilters();
  }

  void toggleSort() {
    isNewestFirst.value = !isNewestFirst.value;
    _applyFilters();
  }

  bool _isQuickAccessItem(AccessPassModel item) {
    final flow = item.flow.toLowerCase().trim();
    final status = item.visitorStatus.toLowerCase().trim();
    final type = item.visitorTypeName.toLowerCase().trim();
    final role = item.visitorRole.toLowerCase().trim();
    final agenda = item.agenda.toLowerCase().trim();

    return flow == 'quickaccessvisit' ||
        flow == 'quickaccess' ||
        flow.contains('quick') ||
        status == 'quickaccess' ||
        status.contains('quick') ||
        type == 'quick access' ||
        type.contains('quick') ||
        role == 'quick access' ||
        role.contains('quick') ||
        agenda.contains('quick access');
  }

  void _applyFilters() {
    List<AccessPassModel> filtered = List.from(
      allInvitations.where((item) =>
          !_isQuickAccessItem(item) &&
          item.visitorStatus.toLowerCase() != 'undercreated' &&
          !(item.agenda.trim().isEmpty && item.visitorTypeName.trim().isEmpty)),
    );
    List<AccessPassModel> quickAccess = List.from(
      allInvitations.where((item) =>
          _isQuickAccessItem(item) &&
          item.visitorStatus.toLowerCase() != 'undercreated' &&
          !(item.agenda.trim().isEmpty && item.visitorTypeName.trim().isEmpty)),
    );

    // 1. Filter Berdasarkan Tanggal (Lokal)
    if (startDate.value != null) {
      filtered = filtered.where((item) {
        final itemDate = item.invitationCreatedAt ?? item.visitorPeriodStart;
        final start = DateTime(
          startDate.value!.year,
          startDate.value!.month,
          startDate.value!.day,
        );
        final date = DateTime(itemDate.year, itemDate.month, itemDate.day);
        return date.isAtSameMomentAs(start) || date.isAfter(start);
      }).toList();
    }

    if (endDate.value != null) {
      filtered = filtered.where((item) {
        final itemDate = item.invitationCreatedAt ?? item.visitorPeriodStart;
        final end = DateTime(
          endDate.value!.year,
          endDate.value!.month,
          endDate.value!.day,
        );
        final date = DateTime(itemDate.year, itemDate.month, itemDate.day);
        return date.isAtSameMomentAs(end) || date.isBefore(end);
      }).toList();
    }

    // 2. Filter Berdasarkan Gedung (Lokal)
    if (selectedSiteId.value.isNotEmpty || selectedSiteName.value.isNotEmpty) {
      filtered = filtered.where((item) {
        return (selectedSiteId.value.isNotEmpty &&
                (item.sitePlaceId ?? '').toLowerCase() ==
                    selectedSiteId.value.toLowerCase()) ||
            (selectedSiteName.value.isNotEmpty &&
                item.sitePlaceName.toLowerCase() ==
                    selectedSiteName.value.toLowerCase());
      }).toList();
    }

    // Filter Berdasarkan Status (Lokal)
    if (selectedStatus.value.isNotEmpty) {
      if (selectedStatus.value.toLowerCase() == 'active') {
        filtered = filtered
            .where((item) => !item.visitorPeriodEnd.isBefore(DateTime.now()))
            .toList();
      } else if (selectedStatus.value.toLowerCase() == 'expired') {
        filtered = filtered
            .where((item) => item.visitorPeriodEnd.isBefore(DateTime.now()))
            .toList();
      } else {
        filtered = filtered
            .where(
              (item) =>
                  item.visitorStatus.toLowerCase() ==
                  selectedStatus.value.toLowerCase(),
            )
            .toList();
      }
    }

    // Filter Berdasarkan Flow (Lokal)
    if (selectedFlow.value.isNotEmpty) {
      filtered = filtered.where((item) {
        final label = _getAccessPassJenis(item);
        return label.toLowerCase() == selectedFlow.value.toLowerCase();
      }).toList();
    }

    // ─── Filter Quick Access (Lokal) ───
    if (startDateQuick.value != null) {
      quickAccess = quickAccess.where((item) {
        final itemDate = item.invitationCreatedAt ?? item.visitorPeriodStart;
        final start = DateTime(
          startDateQuick.value!.year,
          startDateQuick.value!.month,
          startDateQuick.value!.day,
        );
        final date = DateTime(itemDate.year, itemDate.month, itemDate.day);
        return date.isAtSameMomentAs(start) || date.isAfter(start);
      }).toList();
    }

    if (endDateQuick.value != null) {
      quickAccess = quickAccess.where((item) {
        final itemDate = item.invitationCreatedAt ?? item.visitorPeriodStart;
        final end = DateTime(
          endDateQuick.value!.year,
          endDateQuick.value!.month,
          endDateQuick.value!.day,
        );
        final date = DateTime(itemDate.year, itemDate.month, itemDate.day);
        return date.isAtSameMomentAs(end) || date.isBefore(end);
      }).toList();
    }

    if (selectedSiteIdQuick.value.isNotEmpty ||
        selectedSiteNameQuick.value.isNotEmpty) {
      quickAccess = quickAccess.where((item) {
        return (selectedSiteIdQuick.value.isNotEmpty &&
                (item.sitePlaceId ?? '').toLowerCase() ==
                    selectedSiteIdQuick.value.toLowerCase()) ||
            (selectedSiteNameQuick.value.isNotEmpty &&
                item.sitePlaceName.toLowerCase() ==
                    selectedSiteNameQuick.value.toLowerCase());
      }).toList();
    }

    if (selectedStatusQuick.value.isNotEmpty) {
      quickAccess = quickAccess.where((item) {
        final isExpired = DateTime.now().isAfter(item.visitorPeriodEnd);
        final uiStatus = isExpired ? 'Expired' : 'Active';
        return uiStatus.toLowerCase() ==
            selectedStatusQuick.value.toLowerCase();
      }).toList();
    }

    // 3. Sorting
    final now = DateTime.now();
    int compareAccessPass(AccessPassModel a, AccessPassModel b) {
      final aExpired = now.isAfter(a.visitorPeriodEnd);
      final bExpired = now.isAfter(b.visitorPeriodEnd);
      if (aExpired != bExpired) {
        return aExpired ? 1 : -1;
      }
      final aDate = a.invitationCreatedAt ?? a.visitorPeriodStart;
      final bDate = b.invitationCreatedAt ?? b.visitorPeriodStart;
      return isNewestFirst.value
          ? bDate.compareTo(aDate)
          : aDate.compareTo(bDate);
    }

    filtered.sort(compareAccessPass);
    quickAccess.sort(compareAccessPass);

    // Invitation Pagination
    invitationTotalRecords.value = filtered.length;
    int safeStartInv = invitationCurrentPage.value * invitationPageSize.value;
    if (safeStartInv >= filtered.length) {
      safeStartInv = 0;
      invitationCurrentPage.value = 0;
    }
    final pagedInv = filtered
        .skip(safeStartInv)
        .take(invitationPageSize.value)
        .toList();

    // Quick Access Pagination
    quickTotalRecords.value = quickAccess.length;
    int safeStartQuick = quickCurrentPage.value * quickPageSize.value;
    if (safeStartQuick >= quickAccess.length) {
      safeStartQuick = 0;
      quickCurrentPage.value = 0;
    }
    final pagedQuick = quickAccess
        .skip(safeStartQuick)
        .take(quickPageSize.value)
        .toList();

    ongoingInvitations.assignAll(pagedInv);
    quickAccessInvitations.assignAll(pagedQuick);
  }

  String _getAccessPassJenis(AccessPassModel item) {
    final cached = transactionVisitorsCache[item.id];
    final targetItem = (cached != null && cached.isNotEmpty)
        ? cached.first
        : item;

    final lowerStatus = targetItem.visitorStatus.toLowerCase().trim();
    if (lowerStatus == 'checkin') {
      return 'Checkin';
    } else if (lowerStatus == 'checkout') {
      return 'Checkout';
    } else if (lowerStatus == 'preregis' ||
        lowerStatus == 'praregis' ||
        lowerStatus == 'praregister' ||
        targetItem.flow.toLowerCase() == 'praregister') {
      return 'Praregis';
    }

    if (_isQuickAccessItem(targetItem)) {
      return 'Quick Access';
    }

    return 'Available';
  }

  Future<void> fetchOngoingInvitations({
    bool isSilent = false,
    bool clearFilters = false,
    bool resetPage = true,
  }) async {
    if (resetPage) {
      invitationCurrentPage.value = 0;
      quickCurrentPage.value = 0;
    }
    if (clearFilters) {
      startDate.value = null;
      endDate.value = null;
      selectedSiteId.value = '';
      selectedSiteName.value = '';
      selectedStatus.value = '';
      selectedFlow.value = '';

      startDateQuick.value = null;
      endDateQuick.value = null;
      selectedSiteIdQuick.value = '';
      selectedSiteNameQuick.value = '';
      selectedStatusQuick.value = '';
    }
    final user = _hive.getUser();
    final token = user?.token;

    if (token == null) return;

    if (!isSilent) isLoading.value = true;
    try {
      final response = await _api.getVisitorDt(
        token,
        draw: 1,
        start: 0,
        length: 100,
        search: '',
      );

      if (response.data is Map &&
          (response.data['status'] == 'success' ||
              response.data['status_code'] == 200 ||
              response.statusCode == 200)) {
        final rawCollection =
            response.data['collection'] ?? response.data['data'];

        final List<AccessPassModel> allVisitors = await compute(
          _parseAccessPassData,
          rawCollection,
        );

        allRawVisitors.assignAll(allVisitors);

        allInvitations.assignAll(allVisitors);
        _applyFilters();
        _prefetchTransactionVisitorCounts(allVisitors);
        fetchVisitorTodayCount();
      }
    } catch (e) {
      debugPrint('fetchOngoingInvitations error: $e');
    } finally {
      if (!isSilent) isLoading.value = false;
    }
  }
  // ─── Share Link Data Masters ──────────────────────────────────────────

  final RxList<Map<String, dynamic>> hosts = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> sites = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> dropPoints = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> visitorTypes =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> visitorProviders =
      <Map<String, dynamic>>[].obs;
  final RxBool isLoadingMasters = false.obs;

  Future<void> fetchMasterData() async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    isLoadingMasters.value = true;
    try {
      await Future.wait([
        _fetchHosts(token),
        _fetchSites(token),
        _fetchDropPoints(token),
        _fetchVisitorTypes(token),
        _fetchVisitorProviders(token),
      ]);
    } finally {
      isLoadingMasters.value = false;
    }
  }

  Future<void> fetchDropPoints() async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;
    await _fetchDropPoints(token);
  }

  Future<void> _fetchHosts(String token) async {
    try {
      final response = await _api.getHosts(token);
      if (response.data['status'] == 'success') {
        hosts.assignAll(
          List<Map<String, dynamic>>.from(response.data['collection']),
        );
      }
    } catch (e) {
      debugPrint('fetchHosts error: $e');
    }
  }

  Future<void> _fetchSites(String token) async {
    try {
      final response = await _api.getSitesWithToken(token);
      if (response.data['status'] == 'success') {
        sites.assignAll(
          List<Map<String, dynamic>>.from(response.data['collection']),
        );
      }
    } catch (e) {
      debugPrint('fetchSites error: $e');
    }
  }

  Future<void> _fetchDropPoints(String token) async {
    try {
      final response = await _api.getDropPoints(token);
      if (response.data['status'] == 'success' &&
          response.data['collection'] != null) {
        dropPoints.assignAll(
          List<Map<String, dynamic>>.from(response.data['collection']),
        );
      }
    } catch (e) {
      debugPrint('fetchDropPoints error: $e');
    }
  }

  Future<void> _fetchVisitorTypes(String token) async {
    try {
      final response = await _api.getVisitorTypes(token);
      if (response.data['status'] == 'success') {
        visitorTypes.assignAll(
          List<Map<String, dynamic>>.from(response.data['collection']),
        );
      }
    } catch (e) {
      debugPrint('fetchVisitorTypes error: $e');
    }
  }

  Future<void> _fetchVisitorProviders(String token) async {
    try {
      final response = await _api.getVisitorProviders(token);
      if (response.data['status'] == 'success' ||
          response.data['status_code'] == 200) {
        visitorProviders.assignAll(
          List<Map<String, dynamic>>.from(response.data['collection']),
        );
      }
    } catch (e) {
      debugPrint('fetchVisitorProviders error: $e');
    }
  }

  // ─── Share Link Logic ───────────────────────────────────────────────────

  final RxList<dynamic> shareLinks = <dynamic>[].obs;
  final RxList<dynamic> dashboardShareLinks = <dynamic>[].obs;
  final RxBool isShareLinkLoading = false.obs;

  Future<void> fetchDashboardShareLinks() async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    try {
      final response = await _api.getShareLinkDt(
        token,
        start: 0,
        length: 500,
        sortDir: 'desc',
      );
      if (response.data['status'] == 'success' ||
          response.data['status_code'] == 200) {
        final collection =
            response.data['collection'] as List<dynamic>? ?? [];
        final list = List<dynamic>.from(collection);
        list.sort((a, b) {
          final dateA = _parseItemCreationDate(a);
          final dateB = _parseItemCreationDate(b);
          if (dateA != null && dateB != null) {
            return dateB.compareTo(dateA);
          } else if (dateA != null) {
            return -1;
          } else if (dateB != null) {
            return 1;
          }
          return 0;
        });
        dashboardShareLinks.assignAll(list);
      } else if (response.data['status'] == 'not_found' ||
          response.data['status_code'] == 404) {
        dashboardShareLinks.clear();
      }
    } catch (e) {
      debugPrint('fetchDashboardShareLinks error: $e');
    }
  }

  final RxList<dynamic> todayActivities = <dynamic>[].obs;
  final RxBool isActivitiesLoading = false.obs;

  Future<void> fetchTodayActivities({bool isSilent = false}) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    if (!isSilent) isActivitiesLoading.value = true;
    try {
      final date = selectedDashboardDate.value;
      final formattedDate = DateFormat('yyyy-MM-dd').format(date);

      final response = await _api.getTodayActivities(
        token,
        startDate: formattedDate,
        endDate: formattedDate,
        length: 1000,
      );

      if (response.data is Map &&
          (response.data['status'] == 'success' ||
              response.data['status_code'] == 200)) {
        final collection = response.data['collection'] as List<dynamic>? ?? [];
        todayActivities.assignAll(collection);
      } else {
        todayActivities.clear();
      }
    } catch (e) {
      debugPrint('fetchTodayActivities error: $e');
    } finally {
      if (!isSilent) isActivitiesLoading.value = false;
    }
  }

  // Pagination States
  final RxInt shareLinkCurrentPage = 0.obs;
  final RxInt shareLinkPageSize = 10.obs;
  final RxInt shareLinkTotalRecords = 0.obs;
  final RxList<dynamic> allShareLinks = <dynamic>[].obs;

  Future<void> fetchShareLinks({
    bool resetPage = false,
    bool clearFilters = false,
  }) async {
    if (clearFilters) {
      startDateShare.value = null;
      endDateShare.value = null;
      selectedSiteIdShare.value = '';
      selectedSiteNameShare.value = '';
      selectedStatusShare.value = '';
    }
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    if (resetPage) shareLinkCurrentPage.value = 0;

    isShareLinkLoading.value = true;
    try {
      final response = await _api.getShareLinkDt(
        token,
        start: 0,
        length: 500,
        sortDir: 'desc',
      );

      debugPrint(
        'DEBUG: fetchShareLinks response status: ${response.statusCode}',
      );
      if (response.data is Map &&
          (response.data['status'] == 'success' ||
              response.data['status_code'] == 200)) {
        final collection =
            response.data['collection'] as List<dynamic>? ?? [];
        allShareLinks.assignAll(collection);
        _applyShareFilters();
      } else if (response.data is Map &&
          (response.data['status'] == 'not_found' ||
              response.data['status_code'] == 404)) {
        allShareLinks.clear();
        _applyShareFilters();
      }
    } catch (e) {
      debugPrint('fetchShareLinks error: $e');
    } finally {
      isShareLinkLoading.value = false;
    }
  }

  DateTime? _parseItemCreationDate(dynamic item) {
    if (item == null || item is! Map) return null;
    final keys = ['active_at', 'created_at', 'link_active_at'];
    for (final key in keys) {
      final value = item[key];
      if (value == null) continue;
      final valueStr = value.toString().trim();
      if (valueStr.isEmpty || valueStr == 'null' || valueStr == '-') continue;
      try {
        String normalized = valueStr;
        if (!normalized.endsWith('Z') && !normalized.contains('+')) {
          normalized = '${normalized.replaceFirst(' ', 'T')}Z';
        }
        final parsed = DateTime.tryParse(normalized);
        if (parsed != null) {
          return parsed.toLocal();
        }
      } catch (_) {}
    }

    final urlStr = item['url']?.toString();
    if (urlStr != null && urlStr.contains('timestamp=')) {
      try {
        final uri = Uri.tryParse(urlStr);
        final ts = uri?.queryParameters['timestamp'];
        if (ts != null && ts.isNotEmpty) {
          String normalized = ts;
          if (!normalized.endsWith('Z') && !normalized.contains('+')) {
            normalized = '${normalized.replaceFirst(' ', 'T')}Z';
          }
          final parsed = DateTime.tryParse(normalized);
          if (parsed != null) return parsed.toLocal();
        }
      } catch (_) {}
    }

    return _parseItemDate(item);
  }

  DateTime? _parseItemDate(dynamic item) {
    if (item == null || item is! Map) return null;
    final keys = ['visitor_period_start', 'expired_at', 'created_at'];
    for (final key in keys) {
      final value = item[key];
      if (value == null) continue;
      final valueStr = value.toString().trim();
      if (valueStr.isEmpty || valueStr == 'null' || valueStr == '-') continue;
      try {
        String normalized = valueStr;
        if (!normalized.endsWith('Z') && !normalized.contains('+')) {
          normalized = '${normalized.replaceFirst(' ', 'T')}Z';
        }
        final parsed = DateTime.tryParse(normalized);
        if (parsed != null) {
          return parsed.toLocal();
        }
      } catch (_) {}
    }
    return null;
  }

  void _applyShareFilters() {
    debugPrint(
      'DEBUG: _applyShareFilters starting with ${allShareLinks.length} items',
    );
    debugPrint(
      'DEBUG: filters: startDateShare=${startDateShare.value}, endDateShare=${endDateShare.value}, selectedSiteIdShare=${selectedSiteIdShare.value}, selectedSiteNameShare=${selectedSiteNameShare.value}, selectedStatusShare=${selectedStatusShare.value}',
    );
    List<dynamic> filtered = List.from(allShareLinks);

    // 1. Filter Berdasarkan Tanggal (Lokal)
    if (startDateShare.value != null || endDateShare.value != null) {
      if (startDateShare.value != null) {
        filtered = filtered.where((item) {
          final itemDate = _parseItemDate(item);
          if (itemDate == null) return false;
          final start = DateTime(
            startDateShare.value!.year,
            startDateShare.value!.month,
            startDateShare.value!.day,
          );
          final date = DateTime(itemDate.year, itemDate.month, itemDate.day);
          return date.isAtSameMomentAs(start) || date.isAfter(start);
        }).toList();
      }
      if (endDateShare.value != null) {
        filtered = filtered.where((item) {
          final itemDate = _parseItemDate(item);
          if (itemDate == null) return false;
          final end = DateTime(
            endDateShare.value!.year,
            endDateShare.value!.month,
            endDateShare.value!.day,
          );
          final date = DateTime(itemDate.year, itemDate.month, itemDate.day);
          return date.isAtSameMomentAs(end) || date.isBefore(end);
        }).toList();
      }
    }

    // 2. Filter Berdasarkan Gedung (Lokal)
    if (selectedSiteIdShare.value.isNotEmpty ||
        selectedSiteNameShare.value.isNotEmpty) {
      filtered = filtered.where((item) {
        final itemSiteId =
            item['site_place_id']?.toString() ??
            item['site_place']?.toString() ??
            item['site_id']?.toString() ??
            '';
        final itemSiteName = item['site_place_name']?.toString() ?? '';
        return (selectedSiteIdShare.value.isNotEmpty &&
                itemSiteId.toLowerCase() ==
                    selectedSiteIdShare.value.toLowerCase()) ||
            (selectedSiteNameShare.value.isNotEmpty &&
                itemSiteName.toLowerCase() ==
                    selectedSiteNameShare.value.toLowerCase());
      }).toList();
    }

    // 3. Filter Berdasarkan Status (Lokal - Active / Expired)
    if (selectedStatusShare.value.isNotEmpty) {
      filtered = filtered.where((item) {
        final expiredAtStr = item['expired_at'];
        DateTime? expiredAt;
        if (expiredAtStr != null) {
          String normalized = expiredAtStr.toString();
          if (!normalized.endsWith('Z') && !normalized.contains('+')) {
            normalized = '${normalized.replaceFirst(' ', 'T')}Z';
          }
          expiredAt = DateTime.tryParse(normalized)?.toLocal();
        }

        final int maxUsage = item['max_usage'] ?? 0;
        final int currentUsage = item['current_usage'] ?? 0;
        final bool isSingleUse = item['is_single_use'] == true;

        bool isExpired = false;
        if (expiredAt != null && expiredAt.isBefore(DateTime.now())) {
          isExpired = true;
        }
        if ((maxUsage > 0 && currentUsage >= maxUsage) ||
            (isSingleUse && currentUsage >= 1)) {
          isExpired = true;
        }

        final String computedStatus = isExpired ? 'Expired' : 'Active';
        return computedStatus.toLowerCase() ==
            selectedStatusShare.value.toLowerCase();
      }).toList();
    }

    // Sort: Newest created share link first (nomor 1 untuk data paling baru dibuat di UI Mobile)
    filtered.sort((a, b) {
      final aMap = Map<String, dynamic>.from(a as Map);
      final bMap = Map<String, dynamic>.from(b as Map);

      // 1. Prioritaskan tanggal pembuatan terbaru (active_at / created_at / url timestamp)
      final dateA = _parseItemCreationDate(aMap);
      final dateB = _parseItemCreationDate(bMap);
      if (dateA != null && dateB != null) {
        final cmp = dateB.compareTo(dateA);
        if (cmp != 0) return cmp;
      } else if (dateA != null) {
        return -1;
      } else if (dateB != null) {
        return 1;
      }

      // 2. Jika tanggal pembuatan sama persis, prioritaskan status Active
      bool isExpiredLink(Map<String, dynamic> item) {
        final expiredAtStr = item['expired_at'];
        DateTime? expiredAt;
        if (expiredAtStr != null) {
          String normalized = expiredAtStr.toString();
          if (!normalized.endsWith('Z') && !normalized.contains('+')) {
            normalized = '${normalized.replaceFirst(' ', 'T')}Z';
          }
          expiredAt = DateTime.tryParse(normalized)?.toLocal();
        }
        final int maxUsage = item['max_usage'] ?? 0;
        final int currentUsage = item['current_usage'] ?? 0;
        final bool isSingleUse = item['is_single_use'] == true;
        if (expiredAt != null && expiredAt.isBefore(DateTime.now())) {
          return true;
        }
        if ((maxUsage > 0 && currentUsage >= maxUsage) ||
            (isSingleUse && currentUsage >= 1)) {
          return true;
        }
        return false;
      }

      final aExpired = isExpiredLink(aMap);
      final bExpired = isExpiredLink(bMap);
      if (aExpired != bExpired) {
        return aExpired ? 1 : -1;
      }

      // 3. Fallback: visitor_period_start descending
      final periodA = _parseItemDate(aMap);
      final periodB = _parseItemDate(bMap);
      if (periodA != null && periodB != null) {
        return periodB.compareTo(periodA);
      }

      return 0;
    });

    // 4. Paginate
    debugPrint(
      'DEBUG: _applyShareFilters: after filtering and sorting, count = ${filtered.length}',
    );
    shareLinkTotalRecords.value = filtered.length;
    final start = shareLinkCurrentPage.value * shareLinkPageSize.value;

    // Safety check start index
    int safeStart = start;
    if (safeStart >= filtered.length) {
      safeStart = 0;
      shareLinkCurrentPage.value = 0;
    }

    final pagedList = filtered
        .skip(safeStart)
        .take(shareLinkPageSize.value)
        .toList();
    debugPrint(
      'DEBUG: _applyShareFilters: final pagedList size = ${pagedList.length}',
    );
    shareLinks.assignAll(pagedList);
  }

  void nextShareLinkPage() {
    if ((shareLinkCurrentPage.value + 1) * shareLinkPageSize.value <
        shareLinkTotalRecords.value) {
      shareLinkCurrentPage.value++;
      _applyShareFilters();
    }
  }

  void prevShareLinkPage() {
    if (shareLinkCurrentPage.value > 0) {
      shareLinkCurrentPage.value--;
      _applyShareFilters();
    }
  }

  void nextInvitationPage() {
    if ((invitationCurrentPage.value + 1) * invitationPageSize.value <
        invitationTotalRecords.value) {
      invitationCurrentPage.value++;
      _applyFilters();
    }
  }

  void prevInvitationPage() {
    if (invitationCurrentPage.value > 0) {
      invitationCurrentPage.value--;
      _applyFilters();
    }
  }

  void nextQuickPage() {
    if ((quickCurrentPage.value + 1) * quickPageSize.value <
        quickTotalRecords.value) {
      quickCurrentPage.value++;
      _applyFilters();
    }
  }

  void prevQuickPage() {
    if (quickCurrentPage.value > 0) {
      quickCurrentPage.value--;
      _applyFilters();
    }
  }

  Future<Map<String, dynamic>?> createShareLinkAction(
    Map<String, dynamic> body, {
    bool sendEmail = false,
  }) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return null;

    try {
      final response = sendEmail
          ? await _api.createShareLinkAndEmail(token, body)
          : await _api.createShareLink(token, body);

      final data = response.data;
      final statusCode = response.statusCode ?? 0;
      final isSuccess = (statusCode == 200 || statusCode == 201) &&
          (data is Map && data['status'] != 'error' && data['status'] != 'failed');

      if (isSuccess ||
          (data is Map &&
              (data['status'] == 'success' ||
                  data['status_code'] == 200 ||
                  data['status_code'] == 201))) {
        await fetchShareLinks(resetPage: true); // Refresh list
        fetchDashboardShareLinks(); // Refresh dashboard list
        triggerActivityRefresh();

        // Return the created item if available in response
        Map<String, dynamic>? createdItem;
        if (data['collection'] is Map) {
          createdItem = Map<String, dynamic>.from(data['collection']);
        } else if (data['item'] is Map) {
          createdItem = Map<String, dynamic>.from(data['item']);
        }

        // Pastikan item yang baru dibuat berada di paling depan (nomor 1 di UI Mobile)
        if (createdItem != null && createdItem['id'] != null) {
          final idStr = createdItem['id'].toString();
          final index = allShareLinks.indexWhere((el) => el['id']?.toString() == idStr);
          if (index >= 0) {
            allShareLinks.removeAt(index);
          }
          allShareLinks.insert(0, createdItem);
          _applyShareFilters();
        }

        if (createdItem == null && shareLinks.isNotEmpty) {
          createdItem = shareLinks.first;
        }

        return createdItem ?? {}; // Success
      } else {
        String errorMsg = 'Failed to create share link';
        if (data is Map) {
          errorMsg = data['message']?.toString() ??
              data['msg']?.toString() ??
              data['error']?.toString() ??
              errorMsg;
        }
        throw errorMsg;
      }
    } catch (e) {
      if (e is DioException && e.response != null) {
        debugPrint('createShareLinkAction error response: ${e.response?.data}');
        final resData = e.response?.data;
        if (resData is Map) {
          throw resData['message'] ??
              resData['msg'] ??
              resData['error'] ??
              'Failed to create share link';
        }
        throw e.response?.data.toString() ?? 'Failed to create share link';
      }
      debugPrint('createShareLinkAction error: $e');
      rethrow;
    }
  }

  Future<bool> sendEmailForExistingShareLinkAction(
    String id,
    List<String> emails,
  ) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      final response = await _api.sendEmailForExistingShareLink(token, id, {
        'emails': emails,
      });
      if (response.data['status'] == 'success' ||
          response.data['status_code'] == 200) {
        return true;
      }
      return false;
    } catch (e) {
      if (e is DioException && e.response != null) {
        debugPrint(
          'sendEmailForExistingShareLinkAction error response: ${e.response?.data}',
        );
        throw e.response?.data['message'] ??
            e.response?.data.toString() ??
            'Failed to send email';
      }
      debugPrint('sendEmailForExistingShareLinkAction error: $e');
      throw 'Failed to send email';
    }
  }

  Future<bool> deleteShareLinkAction(String id) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      final response = await _api.deleteShareLink(token, id);
      if (response.data['status'] == 'success' ||
          response.data['status_code'] == 200) {
        // Remove locally from lists immediately to ensure UI is updated instantly
        shareLinks.removeWhere((item) => item['id']?.toString() == id);
        dashboardShareLinks.removeWhere((item) => item['id']?.toString() == id);

        // Refetch after a small delay to ensure backend has completed the transaction
        Future.delayed(const Duration(milliseconds: 500), () {
          fetchShareLinks(resetPage: true);
          fetchDashboardShareLinks();
        });

        triggerActivityRefresh();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('deleteShareLinkAction error: $e');
      return false;
    }
  }

  Future<bool> createQuickAccessAction(Map<String, dynamic> body) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    debugPrint('createQuickAccessAction payload: ${jsonEncode(body)}');

    try {
      final response = await _api.createQuickAccessVisit(token, body);
      debugPrint('createQuickAccessAction status code: ${response.statusCode}');
      debugPrint('createQuickAccessAction response data: ${response.data}');

      if (response.data is Map &&
          (response.data['status'] == 'success' ||
              response.data['status_code'] == 200)) {
        quickCurrentPage.value = 0;
        await fetchOngoingInvitations(clearFilters: false);
        triggerActivityRefresh();
        Future.delayed(const Duration(milliseconds: 500), () {
          fetchOngoingInvitations(isSilent: true, clearFilters: false);
        });
        return true;
      }

      // If not successful, check if response has an error message
      if (response.data is Map) {
        throw response.data['message'] ??
            response.data['msg'] ??
            'Failed to create quick access visit: ${response.data}';
      } else {
        throw 'Failed to create quick access visit: Status ${response.statusCode}';
      }
    } catch (e) {
      if (e is DioException && e.response != null) {
        debugPrint(
          'createQuickAccessAction error response: ${e.response?.data}',
        );
        throw e.response?.data['message'] ??
            e.response?.data['msg'] ??
            e.response?.data.toString() ??
            'Failed to create quick access visit';
      }
      debugPrint('createQuickAccessAction error: $e');
      if (e is String) rethrow;
      throw e.toString();
    }
  }

  // ─── Approval Ticket Action ──────────────────────────────────────────

  void fetchVisitorNameForTicket(ApprovalTicketModel ticket) {
    final entityId = ticket.entityId;
    final ticketId = ticket.approvalTicketId ?? ticket.ticketId;
    if (entityId == null || ticketId == null) return;
    if (_resolvedTickets.contains(ticketId)) return;
    if (_pendingFetches.contains(ticketId)) return;

    // Use placeholder first if not already set
    if (!ticketVisitorNames.containsKey(ticketId)) {
      ticketVisitorNames[ticketId] = ticket.hostName ?? 'Visitor';
    }

    _pendingFetches.add(ticketId);

    fetchTransactionVisitors(entityId)
        .then((visitors) {
          _pendingFetches.remove(ticketId);
          if (visitors.isNotEmpty) {
            final name =
                visitors.first['visitor_name']?.toString() ??
                visitors.first['name']?.toString() ??
                'Visitor';
            ticketVisitorNames[ticketId] = name;
            _resolvedTickets.add(ticketId);
          }
        })
        .catchError((e) {
          _pendingFetches.remove(ticketId);
          debugPrint('Error fetching visitor name for $ticketId: $e');
        });
  }

  Future<void> fetchApprovalTickets({bool isSilent = false}) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    if (!isSilent) isApprovalLoading.value = true;
    try {
      // Step 1: Fetch total count
      final countResponse = await _api.getApprovalTickets(
        token,
        draw: 1,
        start: 0,
        length: 1,
      );

      if (countResponse.data['status'] == 'success' ||
          countResponse.data['status_code'] == 200) {
        final recordsFiltered =
            (countResponse.data['recordsFiltered'] ??
                    countResponse.data['RecordsFiltered'] ??
                    countResponse.data['records_filtered'] ??
                    9999)
                as int;
        final totalCount = recordsFiltered > 0 ? recordsFiltered : 1;

        // Step 2: Fetch all records
        final response = await _api.getApprovalTickets(
          token,
          draw: 2,
          start: 0,
          length: totalCount,
        );

        if (response.data['status'] == 'success' ||
            response.data['status_code'] == 200) {
          final collection = response.data['collection'];
          debugPrint(
            'fetchApprovalTickets raw collection count: ${(collection as List?)?.length}',
          );

          // Step 3: Parse in background isolate
          final newTickets = await compute(
            _parseApprovalTicketData,
            collection,
          );

          if (!isSilent) {
            _resolvedTickets.clear();
            _pendingFetches.clear();
          }

          approvalTickets.assignAll(newTickets);

          for (final ticket in newTickets) {
            fetchVisitorNameForTicket(ticket);
          }
        }
      }
    } catch (e) {
      debugPrint('fetchApprovalTickets error: $e');
    } finally {
      if (!isSilent) isApprovalLoading.value = false;
    }
  }

  Future<bool> approveTicketAction(
    String approvalTicketId,
    String actorId,
  ) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      final response = await _api.approveTicket(
        token,
        approvalTicketId,
        actorId,
      );
      if (response.data['status'] == 'success' ||
          response.data['status_code'] == 200) {
        Get.snackbar(
          'Success',
          response.data['msg']?.toString() ?? 'Ticket approved successfully',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
        fetchApprovalTickets(isSilent: true); // Refresh list
        triggerActivityRefresh();
        return true;
      }
      Get.snackbar(
        'Failed',
        response.data['msg']?.toString() ?? 'Failed to approve ticket',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } catch (e) {
      debugPrint('approveTicketAction error: $e');
      Get.snackbar(
        'Error',
        'An error occurred: $e',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  Future<bool> rejectTicketAction(
    String approvalTicketId,
    String actorId,
  ) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      final response = await _api.rejectTicket(
        token,
        approvalTicketId,
        actorId,
      );
      if (response.data['status'] == 'success' ||
          response.data['status_code'] == 200) {
        Get.snackbar(
          'Success',
          response.data['msg']?.toString() ?? 'Ticket rejected successfully',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
        fetchApprovalTickets(isSilent: true); // Refresh list
        triggerActivityRefresh();
        return true;
      }
      Get.snackbar(
        'Failed',
        response.data['msg']?.toString() ?? 'Failed to reject ticket',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } catch (e) {
      debugPrint('rejectTicketAction error: $e');
      Get.snackbar(
        'Error',
        'An error occurred: $e',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    }
  }

  // ─── Transaction Visitors ────────────────────────────────────────────

  /// Fetch list of visitors for a transaction.
  /// [entityId] is the `entity_id` field from the approval ticket.
  Future<List<Map<String, dynamic>>> fetchTransactionVisitors(
    String entityId,
  ) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return [];

    try {
      final response = await _api.getTransactionVisitors(token, entityId);
      if (response.statusCode != 200) {
        debugPrint(
          'fetchTransactionVisitors got status code ${response.statusCode}',
        );
        return [];
      }
      final data = response.data;
      if (data is Map &&
          (data['status'] == 'success' || data['status_code'] == 200)) {
        final raw = data['collection'] ?? data['data'] ?? data['visitors'];
        if (raw is List) {
          return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
      return [];
    } catch (e) {
      debugPrint('fetchTransactionVisitors error: $e');
      return [];
    }
  }

  List<AccessPassModel> parseAndCacheSubVisitors(
    AccessPassModel parent,
    List<Map<String, dynamic>> list,
  ) {
    final List<AccessPassModel> results = [];
    final parentFlow = parent.flow;
    final parentSiteId = parent.siteId;
    final parentSitePlaceName = parent.sitePlaceName;
    final parentPeriodStart = parent.visitorPeriodStart;
    final parentPeriodEnd = parent.visitorPeriodEnd;
    final parentAgenda = parent.agenda;
    final parentHostName = parent.hostName;
    final parentVisitorTypeName = parent.visitorTypeName;
    final parentVisitorTypeId = parent.visitorTypeId;
    final parentGCode = parent.groupCode.isNotEmpty
        ? parent.groupCode
        : (parent.invitationCode.contains('-')
              ? parent.invitationCode.split('-').first
              : '');

    for (var visitor in list) {
      final mutableVisitor = Map<String, dynamic>.from(visitor);
      if ((mutableVisitor['flow']?.toString() ?? '').isEmpty) {
        mutableVisitor['flow'] = parentFlow;
      }
      if ((mutableVisitor['site_id']?.toString() ?? '').isEmpty &&
          (mutableVisitor['site_place']?.toString() ?? '').isEmpty) {
        mutableVisitor['site_id'] = parentSiteId;
      }
      if ((mutableVisitor['site_place_name']?.toString() ?? '').isEmpty) {
        mutableVisitor['site_place_name'] = parentSitePlaceName;
      }
      if (mutableVisitor['visitor_period_start'] == null &&
          mutableVisitor['visit_start'] == null &&
          mutableVisitor['start_date'] == null &&
          mutableVisitor['visit_date'] == null) {
        mutableVisitor['visitor_period_start'] = parentPeriodStart
            .toIso8601String();
      }
      if (mutableVisitor['visitor_period_end'] == null &&
          mutableVisitor['visit_end'] == null &&
          mutableVisitor['end_date'] == null) {
        mutableVisitor['visitor_period_end'] = parentPeriodEnd
            .toIso8601String();
      }
      if ((mutableVisitor['agenda']?.toString() ?? '').isEmpty) {
        mutableVisitor['agenda'] = parentAgenda;
      }
      if ((mutableVisitor['host_name']?.toString() ?? '').isEmpty) {
        mutableVisitor['host_name'] = parentHostName;
      }
      if ((mutableVisitor['visitor_type_name']?.toString() ?? '').isEmpty) {
        mutableVisitor['visitor_type_name'] = parentVisitorTypeName;
      }
      if ((mutableVisitor['visitor_type_id']?.toString() ?? '').isEmpty) {
        mutableVisitor['visitor_type_id'] = parentVisitorTypeId;
      }
      if ((mutableVisitor['group_code']?.toString() ?? '').isEmpty) {
        mutableVisitor['group_code'] = parentGCode;
      }
      if ((mutableVisitor['group_name']?.toString() ?? '').isEmpty) {
        mutableVisitor['group_name'] = parent.groupName;
      }
      if (mutableVisitor['transaction_status'] == null &&
          mutableVisitor['visitor_status'] == null) {
        mutableVisitor['transaction_status'] = parent.visitorStatus;
      }

      results.add(AccessPassModel.fromJson(mutableVisitor));
    }

    if (results.isEmpty) {
      results.add(parent);
    }

    transactionVisitorsCache[parent.id] = results;
    return results;
  }

  List<AccessPassModel> getTodayVisitors() {
    // 1. First priority: Check if dashboardOverview has activeVisitors from API
    final overview = dashboardOverview.value;
    if (overview != null && overview.details.activeVisitors.isNotEmpty) {
      final List<AccessPassModel> overviewList = [];
      for (final map in overview.details.activeVisitors) {
        try {
          overviewList.add(AccessPassModel.fromJson(map));
        } catch (e) {
          debugPrint('Error parsing active_visitor from overview: $e');
        }
      }
      if (overviewList.isNotEmpty) {
        return overviewList;
      }
    }

    // 2. Fallback: Filter locally from allRawVisitors
    final date = selectedDashboardDate.value;
    final todayTransactions = allRawVisitors.where((item) {
      final itemDate = item.visitorPeriodStart;
      final isEmptyDraft =
          item.visitorStatus.toLowerCase() == 'undercreated' ||
          (item.agenda.trim().isEmpty && item.visitorTypeName.trim().isEmpty) ||
          item.visitorPeriodStart.year < 2000;
      return itemDate.year == date.year &&
          itemDate.month == date.month &&
          itemDate.day == date.day &&
          !isEmptyDraft;
    }).toList();

    final List<AccessPassModel> results = [];
    for (final tx in todayTransactions) {
      final cachedList = transactionVisitorsCache[tx.id];
      if (cachedList != null && cachedList.isNotEmpty) {
        results.addAll(cachedList);
      } else {
        // Fallback to tx parent itself if cache not populated yet
        results.add(tx);
      }
    }

    // Filter out visitors with empty names
    final filteredResults = results
        .where((item) => item.visitorName.trim().isNotEmpty)
        .toList();

    // Sort descending by invitationCreatedAt
    filteredResults.sort((a, b) {
      final aDate = a.invitationCreatedAt ?? a.visitorPeriodStart;
      final bDate = b.invitationCreatedAt ?? b.visitorPeriodStart;
      return bDate.compareTo(aDate);
    });
    return filteredResults;
  }

  Future<void> prefetchRecentTransactionVisitors({int limit = 15}) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    final targets = (ongoingInvitations.isNotEmpty ? ongoingInvitations : allInvitations)
        .where((item) =>
            !(item.agenda.isEmpty &&
                item.hostName.isEmpty &&
                item.visitorTypeName.isEmpty))
        .take(limit)
        .where((item) => !transactionVisitorsCache.containsKey(item.id))
        .toList();

    if (targets.isEmpty) return;

    await Future.wait(
      targets.map((item) async {
        try {
          final list = await fetchTransactionVisitors(item.id);
          parseAndCacheSubVisitors(item, list);
          int count = 1;
          if (list.isNotEmpty) {
            count = list.length;
          } else if (item.isGroup) {
            final parsed = int.tryParse(item.visitorNumber) ?? 1;
            count = parsed > 0 ? parsed : 1;
          }
          transactionVisitorCounts[item.id] = count;
        } catch (_) {}
      }),
    );
  }

  Future<void> _prefetchTransactionVisitorCounts(
    List<AccessPassModel> items,
  ) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return;

    final uncounted = items.where((item) {
      if (transactionVisitorCounts.containsKey(item.id)) return false;
      final isEmptyDraft =
          item.visitorStatus.toLowerCase() == 'undercreated' ||
          (item.agenda.trim().isEmpty && item.visitorTypeName.trim().isEmpty) ||
          item.visitorPeriodStart.year < 2000;
      return !isEmptyDraft;
    }).toList();

    if (uncounted.isEmpty) return;

    // Process in small batches of 3 items to avoid saturating network sockets
    const int batchSize = 3;
    for (int i = 0; i < uncounted.length; i += batchSize) {
      if (isClosed) return;
      final batch = uncounted.skip(i).take(batchSize).toList();

      await Future.wait(
        batch.map((item) async {
          try {
            final list = await fetchTransactionVisitors(item.id);
            parseAndCacheSubVisitors(item, list);

            int count = 1;
            if (list.isNotEmpty) {
              count = list.length;
            } else if (item.isGroup) {
              final parsed = int.tryParse(item.visitorNumber) ?? 1;
              count = parsed > 0 ? parsed : 1;
            }
            transactionVisitorCounts[item.id] = count;
          } catch (_) {}
        }),
      );

      // Refresh filters & counts periodically as batches finish
      if (i == 0 || i + batchSize >= uncounted.length) {
        fetchVisitorTodayCount();
        _applyFilters();
      }

      // Small 100ms pause between batches to yield CPU to UI frame rendering
      if (i + batchSize < uncounted.length) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  Future<void> fetchVisitorTodayCount() async {
    final date = selectedDashboardDate.value;
    debugPrint('fetchVisitorTodayCount: called for date $date');
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) {
      debugPrint('fetchVisitorTodayCount: token is null');
      visitorTodayCount.value = 0;
      return;
    }

    final todayTransactions = allRawVisitors.where((item) {
      final itemDate = item.visitorPeriodStart;
      final isEmptyDraft =
          item.visitorStatus.toLowerCase() == 'undercreated' ||
          (item.agenda.trim().isEmpty && item.visitorTypeName.trim().isEmpty) ||
          item.visitorPeriodStart.year < 2000;
      return itemDate.year == date.year &&
          itemDate.month == date.month &&
          itemDate.day == date.day &&
          !isEmptyDraft;
    }).toList();

    debugPrint(
      'fetchVisitorTodayCount: allRawVisitors length is ${allRawVisitors.length}',
    );
    debugPrint(
      'fetchVisitorTodayCount: todayTransactions on this day is ${todayTransactions.length}',
    );

    int total = 0;
    final List<AccessPassModel> missingTransactions = [];

    for (final item in todayTransactions) {
      if (transactionVisitorCounts.containsKey(item.id)) {
        total += transactionVisitorCounts[item.id]!;
      } else {
        int estimate = 1;
        if (item.isGroup) {
          final parsed = int.tryParse(item.visitorNumber) ?? 1;
          estimate = parsed > 0 ? parsed : 1;
        }
        total += estimate;
        missingTransactions.add(item);
      }
    }

    visitorTodayCount.value = total;

    if (missingTransactions.isEmpty) {
      isVisitorTodayLoading.value = false;
      return;
    }

    final fetchId = ++_visitorTodayFetchId;
    isVisitorTodayLoading.value = true;

    try {
      final tasks = missingTransactions.map((item) async {
        final list = await fetchTransactionVisitors(item.id);
        parseAndCacheSubVisitors(item, list);

        int count = 1;
        if (list.isNotEmpty) {
          count = list.length;
        } else if (item.isGroup) {
          final parsed = int.tryParse(item.visitorNumber) ?? 1;
          count = parsed > 0 ? parsed : 1;
        }
        transactionVisitorCounts[item.id] = count;
      });

      await Future.wait(tasks);

      if (fetchId == _visitorTodayFetchId) {
        int newTotal = 0;
        for (final item in todayTransactions) {
          newTotal += transactionVisitorCounts[item.id] ?? 1;
        }
        visitorTodayCount.value = newTotal;
        isVisitorTodayLoading.value = false;

        debugPrint('--- Visitor Today Calculation Log for Date: $date ---');
        for (int i = 0; i < todayTransactions.length; i++) {
          final tx = todayTransactions[i];
          final c = transactionVisitorCounts[tx.id] ?? 1;
          debugPrint(
            'Tx #${i + 1}: ID=${tx.id}, Agenda="${tx.agenda}", Host="${tx.hostName}", Date=${tx.visitorPeriodStart}, Group=${tx.isGroup}, SubCount=$c, Status="${tx.visitorStatus}"',
          );
        }
        debugPrint('Total Visitor Today: $newTotal');
        debugPrint('----------------------------------------------------');
      }
    } catch (e) {
      debugPrint('fetchVisitorTodayCount async error: $e');
      if (fetchId == _visitorTodayFetchId) {
        isVisitorTodayLoading.value = false;
      }
    }
  }

  // ── Dashboard Overview (GET /dashboard-visitor/overview) ───────────────────
  Future<void> fetchDashboardOverview({
    DateTime? date,
    bool isSilent = false,
  }) async {
    final targetDate = date ?? selectedDashboardDate.value;
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null || token.isEmpty) {
      debugPrint('[fetchDashboardOverview] token is null or empty');
      return;
    }

    if (!isSilent) isDashboardOverviewLoading.value = true;
    dashboardOverviewError.value = '';

    final now = DateTime.now();
    final isToday = targetDate.year == now.year &&
        targetDate.month == now.month &&
        targetDate.day == now.day;
    final dateStr = DateFormat('yyyy-MM-dd').format(targetDate);
    // Format full UTC timestamps as expected by the backend overview contract
    final startIso = '${dateStr}T00:00:00Z';
    final endIso = '${dateStr}T23:59:59Z';

    try {
      final response = await _api.getDashboardOverview(
        token,
        today: isToday,
        startDate: startIso,
        endDate: endIso,
        includeDetails: true,
      );

      if (response.statusCode == 200 && response.data != null) {
        final dynamic raw = response.data;
        if (raw is Map) {
          final data = Map<String, dynamic>.from(raw);
          final model = DashboardOverviewModel.fromJson(data);
          dashboardOverview.value = model;
          dashboardOverviewError.value = '';

          // Update visitorTodayCount from API
          visitorTodayCount.value = model.kpiSummary.totalActiveVisitor;
          isVisitorTodayLoading.value = false;
          debugPrint(
            '✅ [fetchDashboardOverview] Success: overall=${model.kpiSummary.totalOverall}, active=${model.kpiSummary.totalActiveVisitor}, pending=${model.kpiSummary.totalPendingApproval}, guests=${model.kpiSummary.totalInvitedGuest}',
          );
        } else {
          debugPrint(
            '⚠️ [fetchDashboardOverview] 200 OK but body is not JSON map: ${raw.runtimeType}',
          );
        }
      } else if (response.data is Map &&
          (response.data['status'] == 'not_found' ||
              response.data['status_code'] == 404)) {
        // Backend returns JSON 404/not_found when there are legitimately no records for this date
        dashboardOverview.value = DashboardOverviewModel.empty(targetDate);
        visitorTodayCount.value = 0;
        isVisitorTodayLoading.value = false;
        debugPrint(
          'ℹ️ [fetchDashboardOverview] No records found on $dateStr (404 Not Found) - reset overview to 0.',
        );
      } else {
        final errorMsg = response.data is String
            ? 'Server error: ${response.statusCode} (Backend proxy offline)'
            : (response.statusMessage ?? 'Failed to load dashboard overview');
        dashboardOverviewError.value = errorMsg;
        debugPrint(
          '⚠️ [fetchDashboardOverview] Server error: ${response.statusCode} - $errorMsg',
        );
      }
    } catch (e) {
      dashboardOverviewError.value = e.toString();
      debugPrint('❌ [fetchDashboardOverview] Error: $e');
    } finally {
      isDashboardOverviewLoading.value = false;
      isVisitorTodayLoading.value = false;
    }
  }

  // ── Export Today Summary (POST /dashboard-visitor/export) ─────────────────
  Future<({bool isSuccess, String? filePath, String message})>
      exportDashboardSummary({
    required String format, // 'pdf', 'xlsx', 'csv'
    DateTime? date,
  }) async {
    final targetDate = date ?? selectedDashboardDate.value;
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null || token.isEmpty) {
      return (isSuccess: false, filePath: null, message: 'Token is missing');
    }

    final now = DateTime.now();
    final isToday = targetDate.year == now.year &&
        targetDate.month == now.month &&
        targetDate.day == now.day;
    final dateStr = DateFormat('yyyy-MM-dd').format(targetDate);

    // Prepare payload according to backend specification
    final Map<String, dynamic> body = {
      'today': isToday,
      'start_date': dateStr,
      'end_date': dateStr,
      'is_export': true,
      'export_format': format.toLowerCase(),
      'data': dashboardOverview.value?.rawCollection ?? {},
      'analytics_data': null,
    };

    try {
      final response = await _api.exportDashboardSummary(token, body);

      if (response.statusCode == 200 && response.data != null) {
        // If server returns file bytes (ResponseType.bytes)
        if (response.data is List<int>) {
          final bytes = response.data as List<int>;
          if (bytes.isNotEmpty) {
            final ext = format.toLowerCase().replaceAll('.', '');
            final filename = 'summary_report_$dateStr.$ext';
            String targetPath = '';
            bool saveSuccess = false;

            if (Platform.isAndroid) {
              try {
                final dir = Directory('/storage/emulated/0/Download');
                if (await dir.exists()) {
                  targetPath = '${dir.path}/$filename';
                  final file = File(targetPath);
                  await file.writeAsBytes(bytes, flush: true);
                  saveSuccess = true;
                }
              } catch (e) {
                debugPrint('Failed to save export to public Download folder: $e');
              }
            }

            if (!saveSuccess) {
              final tempDir = await getTemporaryDirectory();
              targetPath = '${tempDir.path}/$filename';
              final file = File(targetPath);
              await file.writeAsBytes(bytes, flush: true);
            }

            return (
              isSuccess: true,
              filePath: targetPath,
              message: 'Export file saved successfully',
            );
          }
        } else if (response.data is Map) {
          final map = response.data as Map;
          final downloadUrl = map['file_url'] ??
              map['url'] ??
              map['download_url'] ??
              (map['collection'] is Map ? map['collection']['url'] : null);
          if (downloadUrl != null && downloadUrl.toString().isNotEmpty) {
            return (
              isSuccess: true,
              filePath: downloadUrl.toString(),
              message: 'Export URL ready',
            );
          }
        }
        return (isSuccess: true, filePath: null, message: 'Export completed');
      } else {
        return (
          isSuccess: false,
          filePath: null,
          message: 'Server error: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('❌ [exportDashboardSummary] Error: $e');
      return (isSuccess: false, filePath: null, message: e.toString());
    }
  }

  /// POST approve-meetinghost. Returns true on success (no snackbar — caller handles UI).
  Future<bool> approveMeetingHostAction(
    String approvalTicketId,
    List<String> listTrxVisitorId,
  ) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      final response = await _api.approveMeetingHost(
        token,
        approvalTicketId,
        listTrxVisitorId,
      );
      if (response.data is Map) {
        final success =
            response.data['status'] == 'success' ||
            response.data['status_code'] == 200;
        if (success) {
          triggerActivityRefresh();
        }
        return success;
      }
      return false;
    } catch (e) {
      debugPrint('approveMeetingHostAction error: $e');
      return false;
    }
  }

  /// Refactored Approve action that executes BOTH approve-meetinghost and approve endpoints.
  Future<bool> approveMeetingHostAndTicketsAction({
    required String approvalTicketId,
    required String actorId,
    required List<String> listTrxVisitorId,
  }) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      isApprovalLoading.value = true;
      // 1. Call approve-meetinghost
      final responseHost = await _api.approveMeetingHost(
        token,
        approvalTicketId,
        listTrxVisitorId,
      );

      bool approveHostOk = false;
      if (responseHost.data is Map) {
        approveHostOk =
            responseHost.data['status'] == 'success' ||
            responseHost.data['status_code'] == 200;
      }

      if (!approveHostOk) {
        String errMsg = 'Failed to approve meeting host.';
        if (responseHost.data is Map && responseHost.data['msg'] != null) {
          errMsg = responseHost.data['msg'].toString();
        }
        Get.snackbar(
          'Failed',
          errMsg,
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return false;
      }

      // 2. Call approve endpoint ONCE with the approvalTicketId and actorId
      final res = await _api.approveTicket(token, approvalTicketId, actorId);

      bool approveOk = false;
      if (res.data is Map) {
        approveOk =
            res.data['status'] == 'success' || res.data['status_code'] == 200;
      }

      if (approveOk) {
        Get.snackbar(
          'Success',
          'Successfully approved ticket.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
        fetchApprovalTickets(isSilent: true);
        triggerActivityRefresh();
        return true;
      }

      String errMsg = 'Failed to approve ticket.';
      if (res.data is Map && res.data['msg'] != null) {
        errMsg = res.data['msg'].toString();
      }

      Get.snackbar(
        'Failed',
        errMsg,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } catch (e) {
      debugPrint('approveMeetingHostAndTicketsAction error: $e');
      Get.snackbar(
        'Error',
        'Terjadi kesalahan: $e',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } finally {
      isApprovalLoading.value = false;
    }
  }

  /// Refactored Reject action that calls the workflow reject endpoint.
  Future<bool> rejectMeetingHostAction({
    required String approvalTicketId,
    required String actorId,
  }) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null) return false;

    try {
      isApprovalLoading.value = true;
      final res = await _api.rejectTicket(token, approvalTicketId, actorId);

      bool rejectOk = false;
      if (res.data is Map) {
        rejectOk =
            res.data['status'] == 'success' || res.data['status_code'] == 200;
      }

      if (rejectOk) {
        Get.snackbar(
          'Success',
          'Successfully rejected ticket.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
        fetchApprovalTickets(isSilent: true);
        triggerActivityRefresh();
        return true;
      }

      String errMsg = 'Failed to reject ticket.';
      if (res.data is Map && res.data['msg'] != null) {
        errMsg = res.data['msg'].toString();
      }

      Get.snackbar(
        'Failed',
        errMsg,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return false;
    } catch (e) {
      debugPrint('rejectMeetingHostAction error: $e');
      return false;
    } finally {
      isApprovalLoading.value = false;
    }
  }

  /// Cancel an invitation transaction by its ID (from GET /visitor/transaction/dt)
  Future<(bool, String?)> cancelTransaction(String transactionVisitorId) async {
    final user = _hive.getUser();
    final token = user?.token;
    if (token == null || token.isEmpty) {
      return (false, 'Token tidak ditemukan');
    }

    try {
      final response = await _api.cancelVisitorTransaction(
        token,
        transactionVisitorId,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        if (data is Map &&
            (data['status'] == 'success' || data['status_code'] == 200)) {
          // Update in-memory lists
          for (int i = 0; i < allInvitations.length; i++) {
            if (allInvitations[i].id == transactionVisitorId) {
              allInvitations[i] = allInvitations[i].copyWith(
                visitorStatus: 'Canceled',
              );
            }
          }
          for (int i = 0; i < allRawVisitors.length; i++) {
            if (allRawVisitors[i].id == transactionVisitorId) {
              allRawVisitors[i] = allRawVisitors[i].copyWith(
                visitorStatus: 'Canceled',
              );
            }
          }
          _applyFilters();
          fetchVisitorTodayCount();
          fetchOngoingInvitations(isSilent: true);
          return (
            true,
            data['msg']?.toString() ?? 'Invitation cancelled successfully',
          );
        } else if (data is Map && data['msg'] != null) {
          return (false, data['msg'].toString());
        }
        return (true, 'Invitation cancelled successfully');
      } else {
        String msg = 'Failed to cancel invitation (${response.statusCode})';
        if (response.data is Map && response.data['msg'] != null) {
          msg = response.data['msg'].toString();
        }
        return (false, msg);
      }
    } catch (e) {
      debugPrint('cancelTransaction error: $e');
      return (false, 'Failed to cancel invitation: $e');
    }
  }
}
