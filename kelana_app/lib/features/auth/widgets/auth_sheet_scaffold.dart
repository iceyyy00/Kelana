import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AuthSheetScaffold extends StatefulWidget {
  final double sheetMinHeightRatio;
  final Alignment imageAlignment;
  final bool showHeaderGradient;
  final VoidCallback? onBack;
  final String? headerTitle;
  final EdgeInsetsGeometry sheetPadding;
  final Widget child;

  const AuthSheetScaffold({
    super.key,
    required this.sheetMinHeightRatio,
    this.imageAlignment = const Alignment(0, -0.25),
    this.showHeaderGradient = true,
    this.onBack,
    this.headerTitle,
    this.sheetPadding = const EdgeInsets.fromLTRB(24, 28, 24, 24),
    required this.child,
  });

  @override
  State<AuthSheetScaffold> createState() => _AuthSheetScaffoldState();
}

class _AuthSheetScaffoldState extends State<AuthSheetScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.10),
      end: Offset.zero,
    ).animate(curve);
    _fade = Tween<double>(begin: 0.88, end: 1).animate(curve);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final statusTop = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: theme.colorScheme.surface,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/auth_landscape_bg.jpg',
                fit: BoxFit.cover,
                alignment: widget.imageAlignment,
                errorBuilder: (_, __, ___) => ColoredBox(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            if (widget.showHeaderGradient)
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [Color(0x40000000), Color(0x59000000)],
                    ),
                  ),
                ),
              ),
            if (widget.onBack != null)
              Positioned(
                left: 16,
                top: statusTop + 12,
                child: IconButton(
                  tooltip: 'Kembali',
                  onPressed: widget.onBack,
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.16),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            if (widget.headerTitle != null)
              Positioned(
                left: 24,
                right: 24,
                top: statusTop + 68,
                child: Text(
                  widget.headerTitle!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    height: 1.18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.bottomCenter,
              child: FadeTransition(
                opacity: _fade,
                child: SlideTransition(
                  position: _slide,
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(32)),
                    child: Container(
                      width: double.infinity,
                      constraints: BoxConstraints(
                        minHeight: screenHeight * widget.sheetMinHeightRatio,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                          padding: widget.sheetPadding,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: widget.child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
