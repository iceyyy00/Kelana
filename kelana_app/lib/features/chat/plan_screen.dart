import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/navigation/kelana_transitions.dart';
import '../../models/parsed_intent.dart';
import '../../providers/trip_creation_provider.dart';
import '../../widgets/kelana_navigation.dart';

class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _showScrollBorder = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  void _handleScroll() {
    final shouldShowBorder = _scrollController.offset > 0;
    if (_showScrollBorder.value != shouldShowBorder) {
      _showScrollBorder.value = shouldShowBorder;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _showScrollBorder.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _sendMessage([String? value]) {
    final message = (value ?? _messageController.text).trim();
    if (message.isEmpty) return;
    ref.read(tripCreationProvider.notifier).submitPrompt(message).then((_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    });
    _messageController.clear();
  }

  Future<void> _editIntent(ParsedIntent intent) async {
    final location = TextEditingController(text: intent.location);
    final budget = TextEditingController(text: intent.budget.toString());
    final dateTime = TextEditingController(text: intent.dateTime);
    final updated = await showDialog<ParsedIntent>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.htmlSurface,
        title: const Text('Sesuaikan parameter'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: location,
                decoration: const InputDecoration(labelText: 'Destinasi')),
            const SizedBox(height: 10),
            TextField(
                controller: budget,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Budget (Rp)')),
            const SizedBox(height: 10),
            TextField(
                controller: dateTime,
                decoration:
                    const InputDecoration(labelText: 'Waktu perjalanan')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              intent.copyWith(
                location: location.text.trim().isEmpty
                    ? intent.location
                    : location.text.trim(),
                budget: int.tryParse(budget.text) ?? intent.budget,
                dateTime: dateTime.text.trim().isEmpty
                    ? intent.dateTime
                    : dateTime.text.trim(),
              ),
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    location.dispose();
    budget.dispose();
    dateTime.dispose();
    if (updated != null) {
      ref.read(tripCreationProvider.notifier).updateParsedIntent(updated);
    }
  }

  Future<void> _showRecommendations() async {
    if (!KelanaNavigationGuard.canNavigate(context)) return;
    final success =
        await ref.read(tripCreationProvider.notifier).fetchPlacesForIntent();
    if (success && mounted) context.push('/recommendations');
  }

  bool _hasDestination(ParsedIntent? intent) =>
      intent != null && intent.location.trim().isNotEmpty;

  Widget _buildChatMessage(Map<String, String> message) {
    final isUser = message['role'] == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser
              ? AppColors.htmlPrimaryContainer
              : AppColors.htmlSurfaceContainerLow,
          border: isUser ? null : Border.all(color: AppColors.htmlBorder),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
        ),
        child: Text(
          message['text'] ?? '',
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: isUser ? Colors.white : AppColors.htmlPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(tripCreationProvider);
    final intent = state.parsedIntent;
    ref.listen(tripCreationProvider, (previous, next) {
      if (previous?.conversationHistory.length !=
          next.conversationHistory.length) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    });

    return Scaffold(
      backgroundColor: AppColors.htmlBackground,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: _showScrollBorder,
              builder: (context, showBorder, _) {
                final location = intent?.location.trim();
                final locationLabel = location == null || location.isEmpty
                    ? 'Rencana baru'
                    : location;

                return ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        color: AppColors.htmlSurface.withValues(alpha: 0.95),
                        border: showBorder
                            ? Border(
                                bottom: BorderSide(
                                  color: AppColors.htmlBorder.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Flexible(
                            child: Container(
                              constraints: const BoxConstraints(maxHeight: 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.htmlSurfaceContainerHigh,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.htmlBorder.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: AppColors.htmlSecondaryContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Draf Aktif',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.htmlPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const Text(
                                    '·',
                                    style: TextStyle(
                                      color: AppColors.htmlTextTertiary,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      locationLabel,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.htmlPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () =>
                                ref.read(tripCreationProvider.notifier).reset(),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Rencana Baru'),
                            style: TextButton.styleFrom(
                              elevation: 0,
                              foregroundColor: AppColors.htmlPrimaryContainer,
                              backgroundColor: Colors.transparent,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                key: const PageStorageKey<String>('tab_plan_scroll'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                children: [
                  if (state.conversationHistory.isNotEmpty) ...[
                    Center(
                        child: _pill(
                            'Hari ini · ${TimeOfDay.now().format(context)} WIB',
                            AppColors.htmlSurfaceContainer,
                            AppColors.htmlTextTertiary)),
                    const SizedBox(height: 16),
                    ...state.conversationHistory.map(_buildChatMessage),
                  ],
                  if (state.isLoading)
                    _softMessage(
                      child: Row(
                        children: [
                          const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.htmlPrimaryContainer)),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(
                                  state.loadingMessage ??
                                      'Kelana sedang menyusun rencana...',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.htmlTextSecondary))),
                        ],
                      ),
                    ),
                  if (state.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: const Color(0xFFFFEFED),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(state.errorMessage!,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.error)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (intent != null &&
                      _hasDestination(intent) &&
                      !state.isLoading) ...[
                    _softMessage(
                      child: const Text(
                        'Sip! Ini detail perjalanan dan minat wisata yang aku tangkap. Sudah sesuai? Kamu bisa mengubahnya di bawah ini sebelum lanjut.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.htmlPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Row(
                      children: [
                        Text('Parameter Terdeteksi',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.htmlPrimaryContainer)),
                        Spacer(),
                        Text('Otomatis terisi',
                            style: TextStyle(
                                fontSize: 10,
                                color: AppColors.htmlTextTertiary)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _tag(Icons.location_on_outlined, intent.location),
                        _tag(Icons.schedule_rounded, intent.dateTime),
                        _tag(Icons.payments_outlined,
                            'Rp ${_formatBudget(intent.budget)}'),
                        ...intent.categories.take(2).map((category) =>
                            _tag(Icons.interests_outlined, category)),
                        IconButton.filledTonal(
                          tooltip: 'Ubah parameter',
                          onPressed: () => _editIntent(intent),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          style: IconButton.styleFrom(
                              fixedSize: const Size(30, 30),
                              padding: EdgeInsets.zero,
                              backgroundColor: AppColors.htmlSurfaceContainer),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _softMessage(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _showRecommendations,
                              icon: const Icon(Icons.arrow_forward_rounded,
                                  size: 17),
                              label: const Text('Cari Rekomendasi Tempat'),
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    AppColors.htmlSecondaryContainer,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (state.conversationHistory.isEmpty &&
                      !state.isLoading) ...[
                    const SizedBox(height: 70),
                    const Icon(Icons.auto_awesome,
                        size: 38, color: AppColors.htmlPrimaryContainer),
                    const SizedBox(height: 14),
                    const Text('Mau merencanakan perjalanan ke mana?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppColors.htmlPrimary)),
                    const SizedBox(height: 8),
                    const Text(
                        'Ceritakan tujuan, budget, dan suasana perjalanan yang kamu inginkan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: AppColors.htmlTextSecondary)),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        'Weekend santai di Jogja',
                        'Kuliner 2 hari Bandung',
                        'Trip hemat Semarang',
                      ]
                          .map((prompt) => ActionChip(
                              label: Text(prompt),
                              onPressed: () => _sendMessage(prompt)))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              decoration: BoxDecoration(
                  color: AppColors.htmlSurface,
                  border: Border(
                      top: BorderSide(
                          color:
                              AppColors.htmlBorder.withValues(alpha: 0.65)))),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () {},
                    tooltip: 'Lokasi dan preferensi',
                    icon: const Icon(Icons.add_location_alt_outlined, size: 19),
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.htmlSurfaceContainer,
                        foregroundColor: AppColors.htmlTextSecondary,
                        fixedSize: const Size(42, 42)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Ngobrol atau ceritakan tujuan perjalanan...',
                        isDense: true,
                        filled: true,
                        fillColor: Color(0xFFFDF3DE),
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: state.isLoading ? null : () => _sendMessage(),
                    tooltip: 'Kirim pesan',
                    icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.htmlSecondaryContainer,
                        foregroundColor: Colors.white,
                        fixedSize: const Size(42, 42)),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: kelanaFloatingNavBarClearance(context),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const KelanaBottomNavigation(currentPath: '/chat'),
    );
  }

  Widget _buildChatMessage(Map<String, String> message) {
    final isUser = message['role'] == 'user';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
            color: isUser
                ? AppColors.htmlPrimaryContainer
                : AppColors.htmlSurfaceContainerLow,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isUser ? 18 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 18),
            ),
            border: isUser
                ? null
                : Border.all(
                    color: AppColors.htmlBorder.withValues(alpha: 0.8),
                  ),
          ),
          child: Text(
            message['text'] ?? '',
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: isUser ? Colors.white : AppColors.htmlPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _tag(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
            color: AppColors.htmlSurfaceContainer,
            borderRadius: BorderRadius.circular(18),
            border:
                Border.all(color: AppColors.htmlBorder.withValues(alpha: 0.7))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: AppColors.htmlTextSecondary),
          const SizedBox(width: 4),
          Text(text,
              style: const TextStyle(
                  fontSize: 10, color: AppColors.htmlPrimaryContainer))
        ]),
      );

  Widget _pill(String text, Color background, Color foreground) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 10, color: foreground)),
      );

  Widget _softMessage({required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: AppColors.htmlSurfaceContainerLow,
            border: Border.all(color: AppColors.htmlBorder),
            borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  String _formatBudget(int budget) => budget
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
}
