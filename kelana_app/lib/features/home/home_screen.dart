import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/navigation/kelana_transitions.dart';
import '../../models/itinerary.dart';
import '../../providers/ai_conversations_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/saved_itineraries_provider.dart';
import '../../providers/trip_creation_provider.dart';
import '../../widgets/kelana_navigation.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _TypingGreeting extends StatefulWidget {
  const _TypingGreeting({super.key, required this.text});

  final String text;

  @override
  State<_TypingGreeting> createState() => _TypingGreetingState();
}

class _TypingGreetingState extends State<_TypingGreeting> {
  Timer? _typingTimer;
  String _visibleText = '';

  @override
  void initState() {
    super.initState();
    _startTyping();
  }

  @override
  void didUpdateWidget(covariant _TypingGreeting oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _startTyping();
    }
  }

  void _startTyping() {
    _typingTimer?.cancel();
    _visibleText = '';

    var characterIndex = 0;
    _typingTimer = Timer.periodic(const Duration(milliseconds: 90), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (characterIndex >= widget.text.length) {
        timer.cancel();
        return;
      }

      setState(() {
        characterIndex++;
        _visibleText = widget.text.substring(0, characterIndex);
      });
    });
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _visibleText,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 34,
        height: 1.12,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
        color: AppColors.primary,
      ),
    );
  }
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _promptController = TextEditingController();
  final FocusNode _promptFocusNode = FocusNode();
  final Random _greetingRandom = Random();
  Timer? _greetingTimer;
  Timer? _subGreetingTimer;
  int _greetingIndex = 0;
  int _subGreetingIndex = 1;
  bool _promptFocused = false;
  bool _sendPressed = false;

  static const List<String> _promptSuggestions = [
    'Rencanakan slow weekend 2 hari di Jogja',
    'Cari cafe tenang buat kerja santai di Semarang',
    'Eksplor kuliner legendaris Bandung budget 300rb',
  ];

  @override
  void initState() {
    super.initState();
    _promptFocusNode.addListener(_handlePromptFocus);
    _scheduleGreetingChange();
    _scheduleSubGreetingChange();
  }

  void _scheduleGreetingChange() {
    final delay = Duration(
      milliseconds: 10000 + _greetingRandom.nextInt(5001),
    );
    _greetingTimer = Timer(delay, () {
      if (!mounted) return;

      final nextIndex = (_greetingIndex + 1 + _greetingRandom.nextInt(3)) % 5;
      setState(() => _greetingIndex = nextIndex);
      _scheduleGreetingChange();
    });
  }

  void _scheduleSubGreetingChange() {
    final delay = Duration(
      milliseconds: 12000 + _greetingRandom.nextInt(6001),
    );
    _subGreetingTimer = Timer(delay, () {
      if (!mounted) return;

      final nextIndex =
          (_subGreetingIndex + 1 + _greetingRandom.nextInt(3)) % 5;
      setState(() => _subGreetingIndex = nextIndex);
      _scheduleSubGreetingChange();
    });
  }

  void _handlePromptFocus() {
    if (_promptFocused != _promptFocusNode.hasFocus) {
      setState(() => _promptFocused = _promptFocusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _greetingTimer?.cancel();
    _subGreetingTimer?.cancel();
    _promptFocusNode.removeListener(_handlePromptFocus);
    _promptController.dispose();
    _promptFocusNode.dispose();
    super.dispose();
  }

  void _submitPrompt(String query) {
    final prompt = query.trim();
    if (prompt.isEmpty || ref.read(tripCreationProvider).isLoading) return;
    if (!KelanaNavigationGuard.canNavigate(context)) return;

    ref.read(tripCreationProvider.notifier).reset();
    ref.read(tripCreationProvider.notifier).submitPrompt(prompt);
    context.push('/chat');
  }

  Future<void> _openConversation(AiConversation conversation) async {
    if (!KelanaNavigationGuard.canNavigate(context)) return;
    try {
      await ref
          .read(tripCreationProvider.notifier)
          .openConversation(conversation.id);
      if (mounted) context.push('/chat');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuka percakapan: $error')),
      );
    }
  }

  void _prefillPrompt(String prompt) {
    setState(() => _promptController.text = prompt);
    _promptController.selection =
        TextSelection.collapsed(offset: _promptController.text.length);
    _promptFocusNode.requestFocus();
  }

  String _formatLastActivity(String createdAt) {
    final date = DateTime.tryParse(createdAt);
    if (date == null) return 'Aktivitas terakhir';

    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 1) return 'baru saja';
    if (difference.inHours < 1) return '${difference.inMinutes} menit lalu';
    if (difference.inHours < 24) return '${difference.inHours} jam lalu';
    if (difference.inDays < 7) return '${difference.inDays} hari lalu';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final savedList = ref.watch(savedItinerariesProvider);
    final conversationsState = ref.watch(aiConversationsProvider);
    final tripState = ref.watch(tripCreationProvider);
    final userName = auth.user?.name.trim();
    final displayName = userName == null || userName.isEmpty
        ? 'user'
        : userName.split(RegExp(r'\s+')).first;

    return Scaffold(
      backgroundColor: AppColors.bgSand,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentHeight =
                constraints.maxHeight < 680 ? 680.0 : constraints.maxHeight;

            return SingleChildScrollView(
              key: const PageStorageKey<String>('tab_home_scroll'),
              padding: EdgeInsets.fromLTRB(
                24,
                20,
                24,
                kelanaFloatingNavBarClearance(context),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: contentHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(),
                      _buildGreetingAndPrompt(
                        displayName,
                        tripState.isLoading,
                      ),
                      const SizedBox(height: 18),
                      _buildRecentConversations(conversationsState),
                      const Spacer(),
                      if (savedList.isNotEmpty)
                        _buildRecentJourney(savedList.first),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const KelanaBottomNavigation(currentPath: '/home'),
    );
  }

  Widget _buildRecentConversations(
    AsyncValue<List<AiConversation>> conversationsState,
  ) {
    return conversationsState.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Percakapan tersimpan gagal dimuat.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.htmlTextSecondary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(aiConversationsProvider),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
      data: (conversations) {
        if (conversations.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'PERCAKAPAN TERAKHIR',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: AppColors.htmlTextSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(aiConversationsProvider),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Segarkan'),
                  ),
                ],
              ),
            ),
            ...conversations.map(
              (conversation) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Semantics(
                  button: true,
                  label: 'Buka percakapan ${conversation.title}',
                  child: InkWell(
                    onTap: () => _openConversation(conversation),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAF7F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE8E0D5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: AppColors.htmlPrimaryContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  conversation.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.htmlPrimaryContainer,
                                  ),
                                ),
                                Text(
                                  conversation.lastMessage,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.htmlTextSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _formatLastActivity(
                              conversation.updatedAt.toIso8601String(),
                            ),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.htmlTextTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGreetingAndPrompt(String displayName, bool isLoading) {
    final hour = DateTime.now().hour;
    final timeGreeting = switch (hour) {
      >= 4 && < 11 => 'selamat pagi',
      >= 11 && < 15 => 'selamat siang',
      >= 15 && < 18 => 'selamat sore',
      _ => 'selamat malam',
    };
    final greetings = [
      '$timeGreeting, $displayName!',
      'Halo, $displayName!',
      'Halo, petualang!',
      'Mau rehat sejenak?',
      'Mau berkelana lagi?',
    ];
    final subGreetings = [
      'siap berkelana hari ini?',
      'mau liburan ke mana weekend ini?',
      'ada rencana jalan-jalan santai?',
      'temukan tempat tenang di sekitarmu',
      'ceritakan tujuan berikutnya',
    ];
    final greeting = greetings[_greetingIndex];
    final subGreeting = subGreetings[_subGreetingIndex];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 82,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TypingGreeting(
                key: ValueKey('greeting-$_greetingIndex'),
                text: greeting,
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 800),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: Text(
                  subGreeting,
                  key: ValueKey('sub-greeting-$_subGreetingIndex'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        _buildPromptCard(isLoading),
        const SizedBox(height: 24),
        _buildInspirationSection(),
      ],
    );
  }

  Widget _buildPromptCard(bool isLoading) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _promptFocused ? AppColors.primary : AppColors.outline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _promptController,
              focusNode: _promptFocusNode,
              enabled: !isLoading,
              maxLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: isLoading ? null : _submitPrompt,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
              decoration: const InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.transparent,
                hintText: 'Ceritakan apa yang ingin kamu jelajahi...',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  color: AppColors.textSecondary,
                ),
                constraints: BoxConstraints(minHeight: 44),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: EdgeInsets.fromLTRB(0, 12, 0, 10),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: 'Kirim prompt',
            child: GestureDetector(
              onTapDown:
                  isLoading ? null : (_) => setState(() => _sendPressed = true),
              onTapUp: isLoading
                  ? null
                  : (_) => setState(() => _sendPressed = false),
              onTapCancel: () => setState(() => _sendPressed = false),
              child: AnimatedScale(
                scale: _sendPressed ? 0.96 : 1,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOutCubic,
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: FilledButton(
                    onPressed: isLoading
                        ? null
                        : () => _submitPrompt(_promptController.text),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.outline,
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      elevation: 0,
                      shadowColor: AppColors.secondary.withValues(alpha: 0.28),
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.arrow_upward_rounded,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspirationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 8, bottom: 4),
          child: Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 14,
                color: AppColors.primary,
              ),
              SizedBox(width: 6),
              Text(
                'Inspirasi kelana',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        for (var index = 0; index < _promptSuggestions.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          Semantics(
            button: true,
            label: 'Gunakan inspirasi: ${_promptSuggestions[index]}',
            child: InkWell(
              onTap: () => _prefillPrompt(_promptSuggestions[index]),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _promptSuggestions[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.north_east_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRecentJourney(Itinerary itinerary) {
    final title = itinerary.title.trim().isNotEmpty
        ? itinerary.title
        : 'Perjalanan Kelana';
    final agendaCount = itinerary.places.length;
    final location = itinerary.location.trim();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PERJALANAN TERAKHIR',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppColors.textSecondary,
                ),
              ),
              InkWell(
                onTap: () {
                  if (!KelanaNavigationGuard.canNavigate(context)) return;
                  context.push('/trips');
                },
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lihat semua',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Buka perjalanan terbaru: $title',
          child: InkWell(
            onTap: () {
              if (!KelanaNavigationGuard.canNavigate(context)) return;
              ref.read(tripCreationProvider.notifier).loadItinerary(itinerary);
              context.push('/itinerary');
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              constraints: const BoxConstraints(minHeight: 68),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.outline),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.outline.withValues(alpha: 0.7)),
                    ),
                    child: const Icon(
                      Icons.explore_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            'Aktivitas terakhir',
                            _formatLastActivity(itinerary.createdAt),
                            if (agendaCount > 0) '$agendaCount agenda',
                            if (location.isNotEmpty) location,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            height: 1.25,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
