import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../core/helper/format_date.dart';
import '../../../../core/helper/responsive_helper.dart';
import '../controller/invitation_controller.dart';
import 'create_share_link_dialog.dart';
import 'invite_share_link_dialog.dart';

class ShareLinkListDialog extends StatefulWidget {
  const ShareLinkListDialog({super.key});

  @override
  State<ShareLinkListDialog> createState() => _ShareLinkListDialogState();
}

class _ShareLinkListDialogState extends State<ShareLinkListDialog> {
  final InvitationController controller = Get.find<InvitationController>();
  Timer? _timer;
  final RxInt _refreshTick = 0.obs;

  @override
  void initState() {
    super.initState();
    controller.fetchShareLinks(resetPage: true);
    // Jalankan timer setiap 5 detik untuk update status expired secara real-time
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _refreshTick.value++;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.black),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'List Share Link',
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: rfs(context, 18),
            ),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(
                Icons.add_circle,
                color: const Color(0xFF005596),
                size: rw(context, 28),
              ),
              onPressed: () => _showCreateDialog(),
            ),
            hSpace(context, 8),
          ],
        ),
        body: Obx(() {
          // Listen to refreshTick to force rebuild every 30 seconds
          _refreshTick.value;

          if (controller.isShareLinkLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }

          if (controller.shareLinks.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.link_off, size: rw(context, 64), color: Colors.grey.shade300),
                  vSpace(context, 16),
                  Text(
                    'No share links found',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => controller.fetchShareLinks(resetPage: true),
            child: ListView.separated(
              padding: EdgeInsets.all(rw(context, 16)),
              physics:
                  const AlwaysScrollableScrollPhysics(), // Memastikan bisa ditarik meski data sedikit
              itemCount: controller.shareLinks.length,
              separatorBuilder: (context, index) => vSpace(context, 12),
              itemBuilder: (context, index) {
                final item = controller.shareLinks[index];
                return _buildShareLinkCard(
                  item,
                  (controller.shareLinkCurrentPage.value *
                          controller.shareLinkPageSize.value) +
                      index +
                      1,
                );
              },
            ),
          );
        }),
        bottomNavigationBar: Obx(() {
          if (controller.shareLinkTotalRecords.value <=
              controller.shareLinkPageSize.value) {
            return const SizedBox.shrink();
          }

          final start =
              (controller.shareLinkCurrentPage.value *
                  controller.shareLinkPageSize.value) +
              1;
          final end = start + controller.shareLinks.length - 1;
          final total = controller.shareLinkTotalRecords.value;

          return Container(
            padding: EdgeInsets.symmetric(horizontal: rw(context, 16), vertical: rh(context, 8)),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: rw(context, 10),
                  offset: Offset(0, rh(context, -2)),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Showing $start to $end of $total',
                    style: TextStyle(fontSize: rfs(context, 12), color: Colors.grey.shade600),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.chevron_left, size: rw(context, 20)),
                        onPressed: controller.shareLinkCurrentPage.value > 0
                            ? () => controller.prevShareLinkPage()
                            : null,
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: rw(context, 12),
                          vertical: rh(context, 6),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF005596).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(rw(context, 4)),
                        ),
                        child: Text(
                          '${controller.shareLinkCurrentPage.value + 1}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF005596),
                            fontSize: rfs(context, 12),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.chevron_right, size: rw(context, 20)),
                        onPressed:
                            (controller.shareLinkCurrentPage.value + 1) *
                                    controller.shareLinkPageSize.value <
                                total
                            ? () => controller.nextShareLinkPage()
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildShareLinkCard(dynamic item, int no) {
    final String agenda = item['agenda'] ?? '-';
    final int maxUsage = item['max_usage'] ?? 0;
    final int currentUsage = item['current_usage'] ?? 0;
    final bool isSingleUse = item['is_single_use'] == true;

    final expiredAtStr = item['expired_at'];
    DateTime? expiredAt;
    if (expiredAtStr != null) {
      // API usually sends UTC. Ensure it's treated as UTC before converting to local.
      String normalized = expiredAtStr.toString();
      if (!normalized.endsWith('Z') && !normalized.contains('+')) {
        normalized = '${normalized.replaceFirst(' ', 'T')}Z';
      }
      expiredAt = DateTime.tryParse(normalized)?.toLocal();
    }

    // Tentukan status real-time berdasarkan waktu sekarang atau batas limit usage
    bool isExpired = false;
    if (expiredAt != null && expiredAt.isBefore(DateTime.now())) {
      isExpired = true;
    }
    if ((maxUsage > 0 && currentUsage >= maxUsage) || (isSingleUse && currentUsage >= 1)) {
      isExpired = true;
    }

    String getRemainingTime() {
      // Check if it's "No Expired" (expired_number is 0 or 99999)
      final int expiredNumber = item['expired_number'] ?? -1;
      if (expiredNumber == 0 || expiredNumber == 99999 || expiredNumber == 9999 || expiredNumber == 99999999) return 'No Expired';

      if (expiredAt == null) return '00:00:00';
      final now = DateTime.now();
      final difference = expiredAt.difference(now);
      if (difference.isNegative) return '00:00:00';

      String twoDigits(int n) => n.toString().padLeft(2, '0');
      final hours = twoDigits(difference.inHours);
      final minutes = twoDigits(difference.inMinutes.remainder(60));
      final seconds = twoDigits(difference.inSeconds.remainder(60));

      return "$hours:$minutes:$seconds";
    }

    String status = isExpired ? 'Expired' : (item['link_status'] ?? 'Active');
    Color statusColor = isExpired
        ? const Color(0xFFE53935)
        : const Color(0xFF43A047);
    // Formatting dates
    String formatDate(String? dateStr) {
      if (dateStr == null) return '-';
      try {
        String normalized = dateStr;
        if (!normalized.endsWith('Z') && !normalized.contains('+')) {
          normalized = '${normalized.replaceFirst(' ', 'T')}Z';
        }
        final date = DateTime.parse(normalized).toLocal();
        return DateFormat('dd MMMM yyyy, HH:mm').format(date);
      } catch (e) {
        return dateStr;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(rw(context, 12)),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: rw(context, 10),
            offset: Offset(0, rh(context, 4)),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: No & Status
          Padding(
            padding: EdgeInsets.all(rw(context, 12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.fromLTRB(rw(context, 4), rw(context, 4), rw(context, 12), rw(context, 4)),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(rw(context, 20)),
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.2),
                        blurRadius: rw(context, 4),
                        offset: Offset(0, rh(context, 2)),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: rw(context, 20),
                        height: rw(context, 20),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            no.toString(),
                            style: TextStyle(
                              fontSize: rfs(context, 10),
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ),
                      hSpace(context, 8),
                      Text(
                        status.toUpperCase(),
                        style: TextStyle(
                          fontSize: rfs(context, 10),
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: rw(context, 8),
                    vertical: rh(context, 4),
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(rw(context, 6)),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: rw(context, 14),
                        color: isExpired ? Colors.grey : Colors.orange,
                      ),
                      hSpace(context, 4),
                      Text(
                        getRemainingTime(),
                        style: TextStyle(
                          fontSize: rfs(context, 12),
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          color: isExpired ? Colors.grey : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Content
          Padding(
            padding: EdgeInsets.all(rw(context, 12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Agenda', agenda, isBold: true),
                vSpace(context, 8),
                _buildInfoRow(
                  'Usage',
                  item['is_single_use'] == true
                      ? '$currentUsage/$maxUsage (Single Use)'
                      : '$currentUsage/$maxUsage',
                ),
                vSpace(context, 8),
                _buildInfoRow(
                  'Period Start',
                  formatDate(item['visitor_period_start']),
                ),
                vSpace(context, 4),
                _buildInfoRow(
                  'Period End',
                  formatPeriodEndString(
                    item['visitor_period_end']?.toString(),
                    startStr: item['visitor_period_start']?.toString(),
                  ),
                ),
                vSpace(context, 8),
                _buildInfoRow(
                  'Expired At',
                  (item['expired_number'] == 0 || item['expired_number'] == 99999 || item['expired_number'] == 9999)
                      ? 'Never'
                      : formatDate(item['expired_at']),
                  color: Colors.orange.shade700,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Actions
          Padding(
            padding: EdgeInsets.symmetric(horizontal: rw(context, 12), vertical: rh(context, 8)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: Icons.copy,
                  color: isExpired ? Colors.grey : Colors.orange.shade400,
                  onTap: () {
                    if (isExpired) {
                      Get.snackbar(
                        'Link Expired',
                        'This link has expired. Please create a new one.',
                        snackPosition: SnackPosition.TOP,
                        backgroundColor: Colors.red,
                        colorText: Colors.white,
                        icon: const Icon(
                          Icons.error_outline,
                          color: Colors.white,
                        ),
                      );
                      return;
                    }
                    showDialog(
                      context: context,
                      builder: (context) => InviteShareLinkDialog(item: item),
                    );
                  },
                ),
                hSpace(context, 12),
                _buildActionButton(
                  icon: Icons.visibility,
                  color: Colors.grey,
                  onTap: () {
                    // Show details logic
                  },
                ),
                hSpace(context, 12),
                _buildActionButton(
                  icon: Icons.delete,
                  color: Colors.red,
                  onTap: () => _confirmDelete(item['id'].toString()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: rw(context, 90),
          child: Text(
            label,
            style: TextStyle(fontSize: rfs(context, 12), color: Colors.grey.shade600),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: rfs(context, 12),
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color ?? Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(rw(context, 8)),
      child: Container(
        padding: EdgeInsets.all(rw(context, 8)),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(rw(context, 8)),
        ),
        child: Icon(icon, size: rw(context, 18), color: color),
      ),
    );
  }

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Share Link'),
        content: const Text('Are you sure you want to delete this share link?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogCtx);
              final success = await controller.deleteShareLinkAction(id);
              if (success) {
                Get.snackbar(
                  'Success',
                  'Share link deleted successfully',
                  backgroundColor: Colors.green,
                  colorText: Colors.white,
                );
              } else {
                Get.snackbar(
                  'Error',
                  'Failed to delete share link',
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                );
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showCreateDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const CreateShareLinkDialog(),
    ).then((_) => controller.fetchShareLinks());
  }
}
