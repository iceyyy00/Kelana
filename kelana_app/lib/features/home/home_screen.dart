import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/navigation/kelana_transitions.dart';
import '../../models/itinerary.dart';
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
    _typingTimer = Timer.periodic(const Duration(milliseconds: 42), (timer) {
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
        color: AppColors.htmlPrimaryContainer,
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
  int _greetingIndex = 1;
  int _subGreetingIndex = 1;
  bool _promptFocused = false;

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
      milliseconds: 3200 + _greetingRandom.nextInt(2801),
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
      milliseconds: 4200 + _greetingRandom.nextInt(3201),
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

    ref.read(tripCreationProvider.notifier).submitPrompt(prompt);
    context.push('/chat');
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
    final tripState = ref.watch(tripCreationProvider);
    final userName = auth.user?.name.trim();
    final displayName = userName == null || userName.isEmpty
        ? 'user'
        : userName.split(RegExp(r'\s+')).first;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentHeight =
                constraints.maxHeight < 680 ? 680.0 : constraints.maxHeight;

            return SingleChildScrollView(
              key: const PageStorageKey<String>('tab_home_scroll'),
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 108),
              child: SizedBox(
                height: contentHeight,
                child: Column(
                  children: [
                    _buildProfileShortcut(context),
                    const Spacer(),
                    _buildGreetingAndPrompt(
                      displayName,
                      tripState.isLoading,
                    ),
                    const Spacer(),
                    if (savedList.isNotEmpty)
                      _buildRecentJourney(savedList.first),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const KelanaBottomNavigation(currentPath: '/home'),
    );
  }

  Widget _buildProfileShortcut(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Semantics(
        button: true,
        label: 'Profil pengguna',
        child: Tooltip(
          message: 'Profil',
          child: InkWell(
            onTap: () {
              if (!KelanaNavigationGuard.canNavigate(context)) return;
              context.push('/profile');
            },
            borderRadius: BorderRadius.circular(24),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFFE8E0D5),
                ),
                color: Colors.white,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Container(
                      margin: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFAF7F2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_circle_outlined,
                        color: Color(0xFF0F3D47),
                        size: 23,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 1,
                    bottom: 1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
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

  Widget _buildGreetingAndPrompt(String displayName, bool isLoading) {
    final greetings = [
      'halo, $displayName!',
      'selamat pagi, $displayName!',
      'halo, petualang!',
      'mau rehat sejenak?',
      'mau berkelana lagi?',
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
                duration: const Duration(milliseconds: 520),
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
                    color: AppColors.htmlTextSecondary,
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
        color: const Color(0xFFFAF7F2),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE8E0D5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F3D47).withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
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
                color: AppColors.htmlPrimaryContainer,
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.transparent,
                hintText: 'Ceritakan apa yang ingin kamu jelajahi...',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  color: AppColors.htmlTextSecondary.withValues(alpha: 0.65),
                ),
                constraints: const BoxConstraints(minHeight: 44),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: 'Kirim prompt',
            child: SizedBox(
              width: 36,
              height: 36,
              child: FilledButton(
                onPressed: isLoading
                    ? null
                    : () => _submitPrompt(_promptController.text),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE8613C),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFE8E0D5),
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                  elevation: 4,
                  shadowColor: const Color(0xFFE8613C).withValues(alpha: 0.28),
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
                color: Color(0xFFE8613C),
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
                  color: AppColors.htmlTextSecondary,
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
                  color: const Color(0xFFFAF7F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE8E0D5)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF2A07F),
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
                          color: AppColors.htmlPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.north_east_rounded,
                      size: 16,
                      color: AppColors.htmlTextTertiary,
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
                  color: AppColors.htmlTextSecondary,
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
                          color: Color(0xFFE8613C),
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: Color(0xFFE8613C),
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
                color: const Color(0xFFFAF7F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE8E0D5)),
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
                          color:
                              const Color(0xFFE8E0D5).withValues(alpha: 0.7)),
                    ),
                    child: const Icon(
                      Icons.explore_outlined,
                      size: 20,
                      color: AppColors.htmlPrimaryContainer,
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
                            color: AppColors.htmlPrimaryContainer,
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
                            color: AppColors.htmlTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.htmlTextSecondary,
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
