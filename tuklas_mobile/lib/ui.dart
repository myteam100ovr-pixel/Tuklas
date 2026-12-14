import 'package:flutter/material.dart';

import 'api.dart';
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'theme.dart';

AppLocalizations tkL10n(BuildContext context) =>
    AppLocalizations.of(context) ?? AppLocalizationsEn();

String tkWorkspaceLabel(BuildContext context, String label) {
  final l10n = tkL10n(context);
  return switch (label) {
    'Home' => l10n.home,
    'Jobs' || 'Find jobs' => l10n.jobs,
    'Training' => l10n.training,
    'Inbox' => l10n.inbox,
    'Scanner' || 'Document Scanner' => l10n.scanner,
    'More' => l10n.more,
    'Profile' => l10n.profile,
    'Applications' || 'Job applications' => l10n.applications,
    'Programs' => l10n.programs,
    'Users' => l10n.users,
    'Courses' => l10n.courses,
    'Course catalog' => l10n.courseCatalog,
    'Scholarships' => l10n.scholarships,
    'Career paths' || 'Careers' => l10n.careerPaths,
    'Centers' => l10n.centers,
    'Trainers' => l10n.trainers,
    'Dates' || 'Sessions' => l10n.dates,
    'Requests' || 'My requests' => l10n.requests,
    'Results' || 'My results' || 'Assessments' => l10n.results,
    'Messages' => l10n.messages,
    'Notifications' => l10n.notifications,
    'TuklasBot' => l10n.tuklasBot,
    'PESO AI' => l10n.pesoAi,
    'Account & security' => l10n.accountAndSecurity,
    'Patch Notes' => l10n.patchNotes,
    'My courses' || 'My programs' => l10n.myCourses,
    'Training plans' => l10n.trainingPlans,
    'Skills assessment' => l10n.skillsAssessment,
    'Assign trainers' => l10n.assignTrainers,
    'Openings' => l10n.openings,
    'More tools' => l10n.moreTools,
    'Profile and settings' => l10n.profileAndSettings,
    'Workspace' => l10n.workspace,
    'Overview' => l10n.openingOverview,
    _ => label,
  };
}

String tkInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'[\s._-]+'))
      .where((p) => p.isNotEmpty)
      .take(2);
  return parts.map((p) => p[0].toUpperCase()).join();
}

IconData tkIcon(String name) {
  switch (name) {
    case 'user':
      return Icons.person_outline;
    case 'scan':
      return Icons.description_outlined;
    case 'briefcase':
      return Icons.work_outline;
    case 'cap':
      return Icons.school_outlined;
    case 'users':
      return Icons.groups_outlined;
    case 'clipboard':
      return Icons.assignment_outlined;
    default:
      return Icons.circle_outlined;
  }
}

Map<String, dynamic> asMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<dynamic> asList(dynamic value) => value is List ? value : <dynamic>[];

BoxDecoration _navigationPanelDecoration(BuildContext context) => BoxDecoration(
  color: TkColors.of(context).surface,
  border: Border.all(color: TkColors.of(context).line),
  borderRadius: BorderRadius.circular(18),
);

class TkPageHeading extends StatelessWidget {
  const TkPageHeading({super.key, required this.eyebrow, required this.title});

  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final titleSize = constraints.maxWidth < 340
              ? 25.0
              : constraints.maxWidth < 420
              ? 28.0
              : 30.0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: tkText(
                  context,
                  size: 10,
                  weight: 600,
                  spacing: 1.5,
                  color: TkColors.of(context).taskMeta,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: tkText(
                  context,
                  size: titleSize,
                  weight: 600,
                  spacing: -1,
                  height: 1.15,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class TkCard extends StatelessWidget {
  const TkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = TkColors.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
        boxShadow: c.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x06140A3C),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// Shared surface for search and filter controls across every role workspace.
class TkFilterPanel extends StatelessWidget {
  const TkFilterPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = TkColors.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: child,
    );
  }
}

enum TkActionTone { primary, success, danger }

/// Filled action button with consistent primary and decision colors.
class TkActionButton extends StatelessWidget {
  const TkActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = TkActionTone.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final TkActionTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = TkColors.of(context);
    final actionColor = switch (tone) {
      TkActionTone.primary => null,
      TkActionTone.success => colors.good,
      TkActionTone.danger => colors.bad,
    };

    return FilledButton(
      onPressed: onPressed,
      style: actionColor == null
          ? null
          : FilledButton.styleFrom(
              backgroundColor: actionColor,
              foregroundColor: colors.isDark ? colors.bg : Colors.white,
              disabledBackgroundColor: colors.surface2,
              disabledForegroundColor: colors.muted,
            ),
      child: Text(label),
    );
  }
}

class TkChip extends StatelessWidget {
  const TkChip({super.key, required this.label, this.tone = 'neutral'});

  final String label;
  final String tone;

  @override
  Widget build(BuildContext context) {
    final c = TkColors.of(context);
    Color bg = c.surface2;
    Color fg = c.ink2;
    if (tone == 'good') {
      bg = c.goodBg;
      fg = c.good;
    } else if (tone == 'warn') {
      bg = c.warnBg;
      fg = c.warn;
    } else if (tone == 'bad') {
      bg = c.badBg;
      fg = c.bad;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: tkText(context, size: 11.5, weight: 500, color: fg),
      ),
    );
  }
}

class TkAvatar extends StatelessWidget {
  const TkAvatar({super.key, required this.initials, this.size = 43});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: TkColors.violet,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: tkText(context, size: 13.5, weight: 500, color: Colors.white),
      ),
    );
  }
}

class TkIconButton extends StatelessWidget {
  const TkIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = TkColors.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            color: c.surface,
            shape: BoxShape.circle,
            border: Border.all(color: c.line),
          ),
          child: Icon(icon, size: 19, color: c.ink2),
        ),
      ),
    );
  }
}

/// Branded app header with a quick theme control.
class TkHeader extends StatelessWidget {
  const TkHeader({
    super.key,
    this.onMessages,
    this.onNotifications,
    this.unreadNotifications = 0,
  });

  final VoidCallback? onMessages;
  final VoidCallback? onNotifications;
  final int unreadNotifications;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 360;

          return Container(
            key: const ValueKey('top-navigation-panel'),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: 10,
            ),
            decoration: _navigationPanelDecoration(context),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/tuklas-logo.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 8),
                Text(
                  'Tuklas.',
                  style: tkText(
                    context,
                    size: compact ? 24 : 27,
                    weight: 700,
                    spacing: -1.4,
                    height: 1,
                  ),
                ),
                const Spacer(),
                if (!compact &&
                    onMessages == null &&
                    onNotifications == null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: TkColors.violet.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      tkL10n(context).workspaceLabel,
                      style: tkText(
                        context,
                        size: 9,
                        weight: 600,
                        spacing: 1,
                        color: TkColors.of(context).taskMeta,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (onMessages != null)
                  IconButton(
                    tooltip: tkWorkspaceLabel(context, 'Messages'),
                    onPressed: onMessages,
                    icon: const Icon(Icons.chat_bubble_outline),
                  ),
                if (onNotifications != null)
                  IconButton(
                    tooltip: tkWorkspaceLabel(context, 'Notifications'),
                    onPressed: onNotifications,
                    icon: Badge(
                      isLabelVisible: unreadNotifications > 0,
                      label: Text('$unreadNotifications'),
                      child: const Icon(Icons.notifications_none_outlined),
                    ),
                  ),
                TkIconButton(
                  icon: dark
                      ? Icons.dark_mode_outlined
                      : Icons.light_mode_outlined,
                  tooltip: tkL10n(context).lightDarkMode,
                  onTap: () => themeController.toggle(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class TkBottomNavigation extends StatelessWidget {
  const TkBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.onScannerPressed,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback? onScannerPressed;

  @override
  Widget build(BuildContext context) {
    final c = TkColors.of(context);
    final user = ApiClient.instance.user ?? <String, dynamic>{};
    final role = '${user['role'] ?? ''}';
    final hasPrimaryScanner = role == 'admin' || role == 'youth';

    if (hasPrimaryScanner) {
      final List<(int, String, IconData, IconData)> destinations =
          role == 'admin'
          ? [
              (0, 'Home', Icons.dashboard_outlined, Icons.dashboard),
              (1, 'Jobs', Icons.work_outline, Icons.work),
              (3, 'Programs', Icons.menu_book_outlined, Icons.menu_book),
              (4, 'More', Icons.grid_view_outlined, Icons.grid_view),
            ]
          : [
              (0, 'Home', Icons.dashboard_outlined, Icons.dashboard),
              (1, 'Jobs', Icons.work_outline, Icons.work),
              (3, 'Training', Icons.school_outlined, Icons.school),
              (4, 'More', Icons.grid_view_outlined, Icons.grid_view),
            ];
      final colorScheme = Theme.of(context).colorScheme;

      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: SizedBox(
            height: 78,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 12,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    key: const ValueKey('bottom-navigation-panel'),
                    decoration: _navigationPanelDecoration(context),
                    child: Row(
                      children: [
                        for (final destination in destinations.take(2))
                          Expanded(
                            child: _TkNavigationItem(
                              label: tkWorkspaceLabel(context, destination.$2),
                              icon: destination.$3,
                              selectedIcon: destination.$4,
                              selected: selectedIndex == destination.$1,
                              onTap: () =>
                                  onDestinationSelected(destination.$1),
                            ),
                          ),
                        const SizedBox(width: 68),
                        for (final destination in destinations.skip(2))
                          Expanded(
                            child: _TkNavigationItem(
                              label: tkWorkspaceLabel(context, destination.$2),
                              icon: destination.$3,
                              selectedIcon: destination.$4,
                              selected: selectedIndex == destination.$1,
                              onTap: () =>
                                  onDestinationSelected(destination.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 82,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: FloatingActionButton(
                            heroTag: 'tuklas-document-scanner-nav',
                            onPressed: onScannerPressed,
                            tooltip: tkWorkspaceLabel(
                              context,
                              'Document Scanner',
                            ),
                            backgroundColor: colorScheme.primary,
                            foregroundColor: colorScheme.onPrimary,
                            elevation: 4,
                            child: const Icon(
                              Icons.document_scanner_outlined,
                              size: 28,
                            ),
                          ),
                        ),
                        Text(
                          tkWorkspaceLabel(context, 'Scanner'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tkText(
                            context,
                            size: 10,
                            weight: selectedIndex == 2 ? 600 : 500,
                            color: selectedIndex == 2 ? c.taskMeta : c.muted,
                          ),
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

    final destinations = role == 'tesda_admin'
        ? [
            ('Home', Icons.dashboard_outlined, Icons.dashboard),
            ('Training', Icons.school_outlined, Icons.school),
            ('Inbox', Icons.forum_outlined, Icons.forum),
            ('Account', Icons.person_outline, Icons.person),
          ]
        : role == 'admin'
        ? [
            ('Home', Icons.dashboard_outlined, Icons.dashboard),
            ('Applications', Icons.assignment_outlined, Icons.assignment),
            ('Programs', Icons.menu_book_outlined, Icons.menu_book),
            ('Users', Icons.people_outline, Icons.people),
            ('More', Icons.grid_view_outlined, Icons.grid_view),
          ]
        : [
            ('Home', Icons.dashboard_outlined, Icons.dashboard),
            ('Jobs', Icons.work_outline, Icons.work),
            ('Training', Icons.school_outlined, Icons.school),
            ('Inbox', Icons.forum_outlined, Icons.forum),
            ('Profile', Icons.person_outline, Icons.person),
          ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        child: Container(
          key: const ValueKey('bottom-navigation-panel'),
          decoration: _navigationPanelDecoration(context),
          clipBehavior: Clip.antiAlias,
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              iconTheme: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const IconThemeData(color: Colors.white);
                }
                return IconThemeData(color: c.muted);
              }),
            ),
            child: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              backgroundColor: c.surface,
              indicatorColor: TkColors.violet,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              labelPadding: EdgeInsets.zero,
              labelTextStyle: const WidgetStatePropertyAll(
                TextStyle(fontSize: 10, overflow: TextOverflow.ellipsis),
              ),
              animationDuration: motionController.enabled
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              elevation: 0,
              height: 64,
              destinations: [
                for (final destination in destinations)
                  NavigationDestination(
                    icon: Icon(destination.$2),
                    selectedIcon: Icon(destination.$3),
                    label: tkWorkspaceLabel(context, destination.$1),
                    tooltip: tkWorkspaceLabel(context, destination.$1),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TkNavigationItem extends StatelessWidget {
  const _TkNavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = TkColors.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: motionController.enabled
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                width: 40,
                height: 28,
                decoration: BoxDecoration(
                  color: selected ? colorScheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.center,
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 20,
                  color: selected ? colorScheme.onPrimary : colors.muted,
                ),
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: tkText(
                    context,
                    size: 10,
                    weight: selected ? 600 : 400,
                    color: selected ? colors.ink : colors.muted,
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

/// Page controls that stay usable when a card has very little horizontal space.
class TkPagination extends StatelessWidget {
  const TkPagination({
    super.key,
    required this.currentPage,
    required this.lastPage,
    required this.onPrevious,
    required this.onNext,
    this.outlined = false,
  });

  final int currentPage;
  final int lastPage;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final c = TkColors.of(context);
    final label = Text(
      tkL10n(context).pageOf(currentPage, lastPage),
      textAlign: TextAlign.center,
      style: tkText(context, size: 12.5, color: c.muted),
    );

    Widget pageButton(String text, VoidCallback? onPressed) => outlined
        ? OutlinedButton(onPressed: onPressed, child: Text(text))
        : TextButton(onPressed: onPressed, child: Text(text));

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 360) {
          return Column(
            children: [
              label,
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: pageButton(tkL10n(context).previous, onPrevious),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: pageButton(tkL10n(context).next, onNext)),
                ],
              ),
            ],
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            pageButton(tkL10n(context).previous, onPrevious),
            label,
            pageButton(tkL10n(context).next, onNext),
          ],
        );
      },
    );
  }
}

String tkSkillCoverageDetails(Map<dynamic, dynamic> item) {
  final coverage = asMap(item['skillCoverage']);
  return [
    if (coverage.isNotEmpty)
      '${coverage['percent']}% documented skill coverage (${coverage['matched']} of ${coverage['total']} listed skills)',
    if (asList(item['evidencedSkills']).isNotEmpty)
      'Documented: ${asList(item['evidencedSkills']).join(', ')}',
    if (asList(item['skillsToDevelop']).isNotEmpty)
      'To develop: ${asList(item['skillsToDevelop']).join(', ')}',
  ].join('\n');
}
