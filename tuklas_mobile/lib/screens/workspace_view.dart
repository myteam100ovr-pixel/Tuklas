import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../date_format.dart';
import '../theme.dart';
import '../ui.dart';
import '../workspace_realtime.dart';
import 'workspace_form.dart';
import 'operations_view.dart';

/// Role-specific workspace backed by the same actions as the website.
class WorkspaceView extends StatefulWidget {
  const WorkspaceView({
    super.key,
    required this.section,
    this.onAssessmentCompleted,
    this.onLogout,
    this.onOpenLink,
  });
  final String section;
  final VoidCallback? onAssessmentCompleted;
  final VoidCallback? onLogout;
  final ValueChanged<String>? onOpenLink;
  @override
  State<WorkspaceView> createState() => _WorkspaceViewState();
}

class _WorkspaceViewState extends State<WorkspaceView> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false, _deleted = false;
  bool _showingAssessmentWalkthrough = false;
  int _page = 1;
  int? _target;
  String _search = '';
  final _assessment = <String, dynamic>{};
  Timer? _syncTimer;
  bool _syncing = false;
  String get _role => '${ApiClient.instance.user?['role']}';
  bool get _centerScopedTesda =>
      _role == 'tesda_admin' &&
      ApiClient.instance.user?['training_center_id'] != null;
  String get _path => switch (widget.section) {
    'Users' => '/admin/users?page=$_page${_deleted ? '&status=deleted' : ''}',
    'My programs' => '/trainer/programs?page=$_page',
    'Training plans' =>
      '/tesda/workspace${_target == null ? '' : '?for_user=$_target'}',
    'Skills assessment' => '/assessment',
    'Notifications' => '/notifications?page=$_page',
    _ => '/security',
  };
  @override
  void initState() {
    super.initState();
    _load();
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!WorkspaceRealtime.instance.isConnected) _sync();
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _sync() async {
    if (!mounted ||
        _busy ||
        _syncing ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _syncing = true;
    try {
      final result = await ApiClient.instance.workspace(_path);
      if (mounted) setState(() => _data = result);
    } catch (_) {
      // Keep the last successful view until the next sync.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ApiClient.instance.workspace(_path);
      if (!mounted) return;
      setState(() {
        _data = result;
        if (widget.section == 'Skills assessment') {
          final profile = asMap(result['profile']);
          _assessment.addAll(asMap(profile['assessment_preferences']));
          final assessmentPreferences = asMap(
            profile['assessment_preferences'],
          );
          final selectedSkills = List<String>.from(
            asList(assessmentPreferences['assessment_skills'])
                .where((skill) => asList(result['skills']).contains(skill)),
          );
          final noPriorExperienceOption =
              '${result['noPriorExperienceOption'] ?? ''}';
          if (assessmentPreferences['no_prior_experience'] == true &&
              noPriorExperienceOption.isNotEmpty) {
            selectedSkills.add(noPriorExperienceOption);
          }
          _assessment['skills'] = selectedSkills;
          _assessment['interests'] = List<String>.from(
            asList(profile['interests']),
          );
        }
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : 'Could not load. Check your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (widget.section == 'Skills assessment' && _data != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_maybeShowAssessmentWalkthrough());
      });
    }
  }

  Future<void> _maybeShowAssessmentWalkthrough() async {
    if (_showingAssessmentWalkthrough ||
        widget.section != 'Skills assessment') {
      return;
    }
    final userId = ApiClient.instance.user?['id'] ?? 'user';
    final key = 'tuklas-assessment-walkthrough-v1-$userId';
    final preferences = await SharedPreferences.getInstance();
    if (!mounted || preferences.getBool(key) == true) return;
    _showingAssessmentWalkthrough = true;
    var step = 0;
    final l10n = tkL10n(context);
    final steps = [
      (l10n.assessmentWalkthroughOneTitle, l10n.assessmentWalkthroughOneBody),
      (l10n.assessmentWalkthroughTwoTitle, l10n.assessmentWalkthroughTwoBody),
      (
        l10n.assessmentWalkthroughThreeTitle,
        l10n.assessmentWalkthroughThreeBody,
      ),
      (l10n.assessmentWalkthroughFourTitle, l10n.assessmentWalkthroughFourBody),
    ];
    final completed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          icon: const Icon(Icons.auto_awesome_rounded, color: TkColors.violet),
          title: Text(steps[step].$1),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.stepOf(step + 1, steps.length)),
              const SizedBox(height: 10),
              Text(steps[step].$2),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.skipWalkthrough),
            ),
            if (step > 0)
              TextButton(
                onPressed: () => updateDialog(() => step--),
                child: Text(l10n.back),
              ),
            FilledButton(
              onPressed: () {
                if (step == steps.length - 1) {
                  Navigator.pop(dialogContext, true);
                } else {
                  updateDialog(() => step++);
                }
              },
              child: Text(
                step == steps.length - 1 ? l10n.letsBegin : l10n.next,
              ),
            ),
          ],
        ),
      ),
    );
    _showingAssessmentWalkthrough = false;
    if (!mounted) return;
    if (completed == true) await preferences.setBool(key, true);
  }

  Future<void> _act(
    String path, {
    String method = 'POST',
    Map<String, dynamic>? data,
    String? confirm,
  }) async {
    if (confirm != null) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(confirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tkL10n(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(tkL10n(context).confirm),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final result = await ApiClient.instance.workspace(
        path,
        method: method,
        data: data,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${result['message'] ?? tkL10n(context).saved}'),
        ),
      );
      await _load();
      if (path == '/assessment' && result['starter_recommendations'] is Map) {
        widget.onAssessmentCompleted?.call();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException ? e.message : 'Could not save. Try again.';
          _busy = false;
        });
      }
    }
  }

  Future<void> _form(
    String title,
    String path,
    List<WorkspaceField> fields, {
    String method = 'POST',
    Map<String, dynamic> initial = const {},
  }) async {
    final result = await openWorkspaceForm(
      context,
      title: title,
      path: path,
      fields: fields,
      method: method,
      initial: initial,
    );
    if (result == null || !mounted) return;
    if (result['user'] is Map) ApiClient.instance.user = asMap(result['user']);
    if (result['manual_setup_key'] != null ||
        result['recovery_codes'] != null) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            result['manual_setup_key'] != null
                ? tkL10n(context).addToAuthenticator
                : tkL10n(context).saveRecoveryCodes,
          ),
          content: SingleChildScrollView(
            child: SelectableText(
              result['manual_setup_key'] != null
                  ? tkL10n(context).authenticatorSetupInstructions(
                      '${result['manual_setup_key']}',
                    )
                  : asList(result['recovery_codes']).join('\n'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(tkL10n(context).done),
            ),
          ],
        ),
      );
    }
    await _load();
  }

  Widget _button(String label, VoidCallback action) => Padding(
    padding: const EdgeInsets.only(right: 8, bottom: 8),
    child: OutlinedButton(
      onPressed: _busy ? null : action,
      child: Text(tkWorkspaceLabel(context, label)),
    ),
  );
  Widget _card(String title, List<Widget> children, {String? subtitle}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tkWorkspaceLabel(context, title),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (subtitle != null) Text(tkWorkspaceLabel(context, subtitle)),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      );

  Widget _userCard(Map<String, dynamic> user) {
    final colors = TkColors.of(context);
    final userId = user['id'];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${user['name']}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface2,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          "${user['role']} • ${user['is_active'] == true ? 'Active' : 'Inactive'}",
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_deleted)
                  IconButton(
                    tooltip: tkL10n(context).deleteAccount,
                    onPressed: _busy
                        ? null
                        : () => _act(
                            '/admin/users/$userId',
                            method: 'DELETE',
                            confirm: tkL10n(context).deleteAccountConfirm,
                          ),
                    icon: const Icon(Icons.delete_outline),
                    color: Theme.of(context).colorScheme.error,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${user['email']}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (_deleted)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _act(
                          '/admin/users/$userId/restore',
                          confirm: tkL10n(context).restoreAccountConfirm,
                        ),
                  icon: const Icon(Icons.restore_outlined),
                  label: Text(tkL10n(context).restoreAccount),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _editUser(user),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(tkL10n(context).edit, maxLines: 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Tooltip(
                      message: 'Request password reset',
                      child: OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _act(
                                '/admin/users/$userId/reset-password',
                                confirm: tkL10n(context)
                                    .requestPasswordResetForAccount,
                              ),
                        icon: const Icon(Icons.lock_reset_outlined, size: 18),
                        label: Text(tkL10n(context).reset, maxLines: 1),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _pages(Map<String, dynamic> pagination) => TkPagination(
    currentPage: _page,
    lastPage: (pagination['last_page'] as num?)?.toInt() ?? 1,
    onPrevious: _page > 1 && !_busy
        ? () {
            _page--;
            _load();
          }
        : null,
    onNext: _page < (pagination['last_page'] as num? ?? 1) && !_busy
        ? () {
            _page++;
            _load();
          }
        : null,
  );
  static const _passwordFields = [
    WorkspaceField('password', 'New password', secret: true, required: true),
    WorkspaceField(
      'password_confirmation',
      'Confirm password',
      secret: true,
      required: true,
    ),
  ];
  static const _currentPassword = WorkspaceField(
    'current_password',
    'Current password',
    secret: true,
    required: true,
  );
  List<Widget> _security() => [
    _card('Account', [
      _button(
        'Edit name and email',
        () => _form(
          'Account details',
          '/account',
          const [
            WorkspaceField('name', 'Full name', required: true),
            WorkspaceField('email', 'Email', required: true),
          ],
          method: 'PUT',
          initial: ApiClient.instance.user ?? {},
        ),
      ),
      _button(
        'Change password',
        () => _form('Change password', '/password', [
          _currentPassword,
          ..._passwordFields,
        ], method: 'PUT'),
      ),
      _button(
        'Send verification email',
        () => _act('/email/verification-notification'),
      ),
      _button('Refresh verification status', () async {
        try {
          await ApiClient.instance.me();
          if (mounted) await _load();
        } catch (e) {
          if (mounted) setState(() => _error = '$e');
        }
      }),
    ]),
    _card('Two-factor authentication', [
      Text(
        _data?['two_factor_enabled'] == true
            ? 'Enabled'
            : _data?['two_factor_setup_pending'] == true
            ? 'Setup needs confirmation'
            : 'Not enabled',
      ),
      const SizedBox(height: 12),
      if (_data?['two_factor_enabled'] != true) ...[
        _button(
          'Set up authenticator',
          () => _form(
            'Set up two-factor authentication',
            '/security/two-factor',
            [_currentPassword],
          ),
        ),
        if (_data?['two_factor_setup_pending'] == true)
          _button(
            'Confirm setup',
            () => _form('Confirm setup', '/security/two-factor/confirm', const [
              WorkspaceField(
                'code',
                'Six-digit authenticator code',
                required: true,
              ),
            ]),
          ),
      ] else ...[
        _button(
          'Generate new recovery codes',
          () => _form(
            'Replace recovery codes',
            '/security/two-factor/recovery-codes',
            [_currentPassword],
          ),
        ),
        _button(
          'Disable two-factor authentication',
          () => _form(
            'Disable two-factor authentication',
            '/security/two-factor',
            [_currentPassword],
            method: 'DELETE',
          ),
        ),
      ],
    ]),
  ];
  List<Widget> _notifications() {
    final pagination = asMap(_data!['notifications']);
    final rows = asList(pagination['data']);
    return [
      _button('Mark all read', () => _act('/notifications/read-all')),
      if (rows.isEmpty) Text(tkL10n(context).noNotificationsYet),
      for (final raw in rows)
        Builder(
          builder: (context) {
            final row = asMap(raw), notice = asMap(asMap(raw)['data']);
            return _card(
              '${notice['title'] ?? 'Notification'}',
              [
                Text('${notice['message'] ?? ''}'),
                if (notice['kind'] == 'hiring' && _role == 'youth')
                  _button(
                    'View job',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const OperationsView(section: 'Jobs'),
                      ),
                    ),
                  ),
                if (row['read_at'] == null)
                  _button(
                    'Mark read',
                    () => _act('/notifications/${row['id']}/read'),
                  ),
                if ('${notice['action_url'] ?? ''}'.contains(
                  '/account/password-reset',
                ))
                  _button(
                    'Reset password',
                    () => _form(
                      'Reset password',
                      '/account/password-reset',
                      _passwordFields,
                      method: 'PUT',
                    ),
                  ),
              ],
              subtitle: formatTuklasDate(row['created_at'], includeTime: true),
            );
          },
        ),
      _pages(pagination),
    ];
  }

  Future<void> _saveAssessment() async {
    final noPriorExperienceOption =
        '${_data?['noPriorExperienceOption'] ?? ''}';
    final selectedSkills = asList(_assessment['skills']);
    final noPriorExperience = selectedSkills.contains(noPriorExperienceOption);
    final missing = <String>[];

    if (selectedSkills.isEmpty) {
      missing.add(
        'Choose practiced skills or select “$noPriorExperienceOption.”',
      );
    }
    if (asList(_assessment['interests']).isEmpty) {
      missing.add('Choose at least one interest.');
    }
    if (asList(_assessment['support_needs']).isEmpty) {
      missing.add(
        'Choose a support preference, including “No additional support needed right now.”',
      );
    }
    for (final key in [
      'priority',
      'work_environment',
      'learning_mode',
      'schedule',
      'weekly_hours',
    ]) {
      if ('${_assessment[key] ?? ''}'.isEmpty) {
        missing.add('Choose an answer for ${key.replaceAll('_', ' ')}.');
      }
    }

    if (missing.isNotEmpty) {
      setState(() => _error = missing.first);
      return;
    }

    final payload = Map<String, dynamic>.from(_assessment)
      ..['skills'] = selectedSkills
          .where((skill) => skill != noPriorExperienceOption)
          .toList()
      ..['no_prior_experience'] = noPriorExperience;
    await _act('/assessment', data: payload);
  }

  List<Widget> _assessmentRecommendations(
    Map<String, dynamic> recommendations,
  ) {
    final isComplete = recommendations.isNotEmpty;
    return [
      _card('Your assessment recommendations', [
        Text(
          isComplete
              ? 'Suggestions use your saved interests and self-reported skills.'
              : 'Complete and save your assessment to see personalized job, career, and training suggestions here. You can start without prior experience, a resume, or an NC certificate.',
        ),
      ]),
      if (isComplete)
        for (final section in [
          ('work', 'Work opportunities'),
          ('careers', 'Career paths'),
          ('training', 'Training programs'),
          ('scholarships', 'Scholarships'),
        ])
          _card(section.$2, [
            if (asList(recommendations[section.$1]).isEmpty)
              const Text(
                'No matching published options are available yet. Check the full catalog for other choices.',
              )
            else
              for (final recommendation in asList(recommendations[section.$1]))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap:
                      widget.onOpenLink != null &&
                          asMap(recommendation)['mobile_route'] is String
                      ? () => widget.onOpenLink!(
                          asMap(recommendation)['mobile_route'] as String,
                        )
                      : null,
                  title: Text('${asMap(recommendation)['title'] ?? ''}'),
                  subtitle: Text(
                    _recommendationDetails(asMap(recommendation), section.$1),
                  ),
                ),
          ]),
    ];
  }

  List<Widget> _assessmentWidgets() {
    final recommendations = asMap(_data!['starterRecommendations']);
    final skillsOptions = [
      ...asList(_data!['skills']),
      _data!['noPriorExperienceOption'],
    ];
    final options = <String, dynamic>{
      'skills': skillsOptions,
      'interests': _data!['interests'],
      ...asMap(_data!['preferenceOptions']),
    };
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _showingAssessmentWalkthrough
              ? null
              : _maybeShowAssessmentWalkthrough,
          icon: const Icon(Icons.explore_outlined),
          label: Text(tkL10n(context).walkMeThrough),
        ),
      ),
      ..._assessmentRecommendations(recommendations),
      const Text(
        'Choose an answer for each required question. “Not sure yet” and “Open to any format” choices are available when you are still deciding. You can start without a resume or NC certificate.',
      ),
      if (_data?['assessmentSkillsRecorded'] == false)
        const Text(
          'Review your skills and select only tasks you have personally practiced. Older profile skills may include document-scan findings, so they are not counted in career matches until you save your assessment choices.',
        ),
      for (final entry in options.entries)
        _card(
          entry.key.replaceAll('_', ' '),
          [
            if (['skills', 'interests', 'support_needs'].contains(entry.key))
              Wrap(
                spacing: 6,
                children: [
                  for (final option in asList(entry.value))
                    FilterChip(
                      label: Text(tkWorkspaceLabel(context, '$option')),
                      selected: asList(_assessment[entry.key]).contains(option),
                      onSelected: _busy
                          ? null
                          : (selected) => setState(() {
                              _error = null;
                              final values = List<dynamic>.from(
                                asList(_assessment[entry.key]),
                              );
                              final noPriorExperienceOption =
                                  '${_data?['noPriorExperienceOption'] ?? ''}';
                              const noAdditionalSupportOption =
                                  'No additional support needed right now';
                              final maximumSelections = switch (entry.key) {
                                'skills' => 16,
                                'interests' => 12,
                                'support_needs' => 8,
                                _ => 100,
                              };
                              final resetToSingleChoice =
                                  (entry.key == 'skills' &&
                                      option == noPriorExperienceOption) ||
                                  (entry.key == 'support_needs' &&
                                      option == noAdditionalSupportOption);
                              if (selected &&
                                  !resetToSingleChoice &&
                                  values.length >= maximumSelections) {
                                _error =
                                    'Choose up to $maximumSelections options for ${entry.key.replaceAll('_', ' ')}.';
                                return;
                              }
                              if (entry.key == 'skills' &&
                                  option == noPriorExperienceOption &&
                                  selected) {
                                values
                                  ..clear()
                                  ..add(option);
                              } else if (entry.key == 'skills' &&
                                  option != noPriorExperienceOption &&
                                  selected) {
                                values
                                  ..remove(noPriorExperienceOption)
                                  ..add(option);
                              } else if (entry.key == 'support_needs' &&
                                  option == noAdditionalSupportOption &&
                                  selected) {
                                values
                                  ..clear()
                                  ..add(option);
                              } else if (entry.key == 'support_needs' &&
                                  option != noAdditionalSupportOption &&
                                  selected) {
                                values
                                  ..remove(noAdditionalSupportOption)
                                  ..add(option);
                              } else {
                                selected
                                    ? values.add(option)
                                    : values.remove(option);
                              }
                              _assessment[entry.key] = values;
                            }),
                    ),
                ],
              )
            else
              DropdownButtonFormField<String>(
                initialValue:
                    asList(entry.value).contains(_assessment[entry.key])
                    ? _assessment[entry.key] as String
                    : null,
                isExpanded: true,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: TkColors.of(context).taskMeta,
                ),
                dropdownColor: TkColors.of(context).surface,
                decoration: InputDecoration(
                  hintText: tkL10n(context).chooseOneOption,
                ),
                items: [
                  for (final option in asList(entry.value))
                    DropdownMenuItem(
                      value: '$option',
                      child: Text(tkWorkspaceLabel(context, '$option')),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _assessment[entry.key] = v;
                  _error = null;
                }),
              ),
          ],
          subtitle:
              [
                'skills',
                'interests',
                'priority',
                'work_environment',
                'learning_mode',
                'schedule',
                'weekly_hours',
                'support_needs',
              ].contains(entry.key)
              ? 'Required · Choose an answer'
              : null,
        ),
      for (final key in ['career_goal', 'experience_example', 'desired_skills'])
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextFormField(
            initialValue: '${_assessment[key] ?? ''}',
            maxLines: 3,
            maxLength: 500,
            decoration: InputDecoration(labelText: key.replaceAll('_', ' ')),
            onChanged: (v) => _assessment[key] = v,
          ),
        ),
      FilledButton(
        onPressed: _busy ? null : _saveAssessment,
        child: Text(tkL10n(context).saveAssessment),
      ),
    ];
  }

  String _recommendationDetails(
    Map<String, dynamic> recommendation,
    String section,
  ) {
    final details = <String>['${recommendation['detail'] ?? ''}'];
    if (section == 'careers' && recommendation['skill_match'] is Map) {
      final match = asMap(recommendation['skill_match']);
      details.add(switch (match['status']) {
        'ready' =>
          '${match['percent']}% skills overlap · ${match['matched']} of ${match['total']} listed path skills selected. This is not a qualification or hiring score.',
        'assessment_update_required' =>
          'Update your skills assessment to see a personal match.',
        _ => 'PESO has not listed enough path skills for a percentage yet.',
      });
    }
    return details.where((detail) => detail.trim().isNotEmpty).join('\n');
  }

  static const _programFields = [
    WorkspaceField('title', 'Course title', required: true),
    WorkspaceField(
      'nc_level',
      'NC level',
      options: ['NC I', 'NC II', 'NC III', 'NC IV'],
    ),
    WorkspaceField('description', 'Description', multiline: true),
    WorkspaceField('duration_hours', 'Duration in hours'),
    WorkspaceField('duration_days', 'Duration in days'),
    WorkspaceField('requirements', 'Requirements', multiline: true),
    WorkspaceField('schedule_note', 'Schedule'),
    WorkspaceField('source_reference', 'Source reference'),
    WorkspaceField(
      'status',
      'Status',
      required: true,
      options: ['draft', 'published', 'archived'],
    ),
  ];
  List<Widget> _programs() {
    final pagination = asMap(_data!['programs']);
    final centers = asList(_data!['centers']);
    List<WorkspaceField> fieldsFor(String status) => [
      ..._programFields.where((field) => field.name != 'status'),
      if (!_centerScopedTesda)
        _programFields.last
      else
        WorkspaceField(
          'status',
          'Publication status (TESDA controlled)',
          required: true,
          options: [status],
        ),
      if (_role == 'tesda_admin')
        WorkspaceField(
          'training_center_id',
          'Training center',
          options: ['', ...centers.map((center) => '${asMap(center)['id']}')],
          optionLabels: {
            '': 'No center',
            for (final center in centers)
              '${asMap(center)['id']}': '${asMap(center)['name']}',
          },
        ),
    ];
    return [
      _button(
        'Add a program',
        () => _form(
          'Add program',
          '/trainer/programs',
          fieldsFor('draft'),
          initial: {'status': 'draft'},
        ),
      ),
      if (asList(pagination['data']).isEmpty)
        Text(tkL10n(context).noProgramsYet),
      for (final raw in asList(pagination['data']))
        _card(
          '${raw['title']}',
          [
            _button(
              'Edit program',
              () => _form(
                'Edit program',
                '/trainer/programs/${raw['id']}',
                fieldsFor('${raw['status']}'),
                method: 'PUT',
                initial: asMap(raw),
              ),
            ),
            _button(
              'Delete program',
              () => _act(
                '/trainer/programs/${raw['id']}',
                method: 'DELETE',
                confirm:
                    'Delete ${raw['title']} permanently? Courses with applications, schedules, trainer assignments, or scholarships cannot be deleted.',
              ),
            ),
          ],
          subtitle:
              '${raw['status']} • ${raw['nc_level'] ?? 'No NC level'} • ${raw['duration_days'] == null ? 'Duration not specified' : '${raw['duration_days']} training days'} • ${(raw['center'] as Map?)?['name'] ?? 'No center assigned'}',
        ),
      _pages(pagination),
      for (final raw in asList(_data!['teachingAssignments']))
        _card('${raw['program']?['title'] ?? 'Course'}', [
          _button(
            'Stop teaching',
            () => _act(
              '/trainer/teaching/${raw['training_program_id']}',
              method: 'DELETE',
              confirm: 'Remove this course from your teaching list?',
            ),
          ),
        ]),
      for (final raw in asList(_data!['trainerQualifications']))
        _card('${raw['title']}', [
          _button(
            'Remove qualification',
            () => _act(
              '/trainer/qualifications/${Uri.encodeComponent('${raw['qualification_id']}')}',
              method: 'DELETE',
              confirm: 'Remove this qualification from your teaching list?',
            ),
          ),
        ]),
    ];
  }

  Future<void> _editUser(Map<String, dynamic>? user) async {
    try {
      final initialPassword = user == null
          ? generateSecureInitialPassword()
          : null;
      final response = user == null
          ? await ApiClient.instance.workspace('/training-centers')
          : await ApiClient.instance.workspace('/admin/users/${user['id']}');
      final details = user == null
          ? <String, dynamic>{'role': 'youth', 'is_active': true}
          : asMap(response['account']);
      final centers = asList(asMap(response['centers'])['data']).isNotEmpty
          ? asList(asMap(response['centers'])['data'])
          : asList(response['centers']);
      final profile = asMap(details['youth_profile']);
      if (!mounted) return;
      await _form(
        user == null ? 'Create account' : 'Edit account',
        '/admin/users${user == null ? '' : '/${user['id']}'}',
        [
          const WorkspaceField('first_name', 'First name', required: true),
          const WorkspaceField('last_name', 'Last name', required: true),
          const WorkspaceField('email', 'Email', required: true),
          const WorkspaceField(
            'role',
            'Role',
            required: true,
            options: ['youth', 'tesda_admin', 'admin'],
          ),
          WorkspaceField(
            'training_center_id',
            'Training center (required for representative)',
            options: ['', ...centers.map((center) => '${asMap(center)['id']}')],
            optionLabels: {
              '': 'No center',
              for (final center in centers)
                '${asMap(center)['id']}': '${asMap(center)['name']}',
            },
          ),
          const WorkspaceField(
            'is_active',
            'Active account',
            required: true,
            options: ['true', 'false'],
          ),
          const WorkspaceField('date_of_birth', 'Birth date (YYYY-MM-DD)'),
          const WorkspaceField('contact_number', 'Contact number'),
          const WorkspaceField('barangay', 'Barangay'),
          if (user == null) ...[
            const WorkspaceField(
              'password',
              'Initial password',
              secret: true,
              required: true,
              passwordStrength: true,
            ),
            const WorkspaceField(
              'password_confirmation',
              'Confirm password',
              secret: true,
              required: true,
              passwordConfirmation: true,
            ),
          ],
        ],
        method: user == null ? 'POST' : 'PUT',
        initial: {
          ...details,
          ...profile,
          'date_of_birth': '${details['date_of_birth'] ?? ''}'.split('T').first,
          if (initialPassword != null) ...{
            'password': initialPassword,
            'password_confirmation': initialPassword,
          },
        },
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? e.message
              : 'Could not load account details.',
        );
      }
    }
  }

  List<Widget> _users() {
    final pagination = asMap(_data!['users']);
    return [
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : () => _editUser(null),
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text(tkL10n(context).createAccount),
        ),
      ),
      SwitchListTile(
        title: Text(tkL10n(context).deletedAccounts),
        value: _deleted,
        contentPadding: EdgeInsets.zero,
        onChanged: _busy
            ? null
            : (v) {
                _deleted = v;
                _page = 1;
                _load();
              },
      ),
      if (asList(pagination['data']).isEmpty)
        Text(tkL10n(context).noAccountsFound),
      for (final raw in asList(pagination['data'])) _userCard(asMap(raw)),
      _pages(pagination),
    ];
  }

  Future<void> _chooseYouth() async {
    final chosen = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const YouthPicker()),
    );
    if (chosen != null && mounted) {
      _target = chosen;
      await _load();
    }
  }

  List<Widget> _plans() {
    final choiceUser = asMap(_data!['choiceUser']);
    final choice = asMap(choiceUser['tesda_choice']);
    final qualifications = asList(
      asMap(_data!['nationalCatalog'])['qualifications'],
    );
    final teaching = asMap(_data!['trainerQualifications']);
    return [
      if (_role != 'youth') _button('Choose youth account', _chooseYouth),
      if (choiceUser.isNotEmpty)
        _card('Training plan for ${choiceUser['name']}', [
          Text(
            '${choice['qualification_title'] ?? 'No training plan selected yet.'}',
          ),
        ]),
      const Text(
        'Choosing a training plan does not enroll you. Confirm schedules and availability with the provider.',
      ),
      const SizedBox(height: 16),
      TkFilterPanel(
        child: TextField(
          decoration: const InputDecoration(labelText: 'Search qualifications'),
          onChanged: (v) => setState(() => _search = v.toLowerCase()),
        ),
      ),
      const SizedBox(height: 16),
      for (final raw in qualifications.where(
        (q) =>
            q['status'] == 'current' &&
            '${q['title']}'.toLowerCase().contains(_search),
      ))
        _card('${raw['title']}', [
          Wrap(
            children: [
              if (_role == 'youth' || _target != null)
                _button(
                  choice['qualification_id'] == raw['id']
                      ? 'Selected plan'
                      : 'Choose plan',
                  () => _act(
                    '/tesda/choice',
                    data: {
                      'qualification_id': raw['id'],
                      if (_target != null) 'user_id': _target,
                    },
                  ),
                ),
              if (_role == 'tesda_admin')
                _button(
                  teaching.containsKey('${raw['id']}')
                      ? 'Stop teaching'
                      : 'Teach qualification',
                  () => teaching.containsKey('${raw['id']}')
                      ? _act(
                          '/trainer/qualifications/${Uri.encodeComponent('${raw['id']}')}',
                          method: 'DELETE',
                          confirm: 'Remove this qualification?',
                        )
                      : _act(
                          '/trainer/qualifications',
                          data: {'qualification_id': raw['id']},
                        ),
                ),
            ],
          ),
        ], subtitle: '${raw['nc_level']}'),
      for (final group in asMap(_data!['programGroups']).values)
        for (final raw in asList(group))
          _card('${raw['title']}', [
            Text('${raw['description'] ?? ''}\n${raw['schedule_note'] ?? ''}'),
            if (_role == 'tesda_admin')
              _button(
                asMap(_data!['teachingByProgram']).containsKey('${raw['id']}')
                    ? 'Stop teaching course'
                    : 'Teach course',
                () => _act(
                  '/trainer/teaching/${raw['id']}',
                  method:
                      asMap(_data!['teachingByProgram'])
                          .containsKey('${raw['id']}')
                      ? 'DELETE'
                      : 'POST',
                ),
              ),
          ]),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.section),
      actions: [
        IconButton(
          onPressed: _busy ? null : _load,
          icon: const Icon(Icons.refresh),
          tooltip: tkL10n(context).refresh,
        ),
        if (widget.onLogout != null)
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout_outlined),
            tooltip: tkL10n(context).logOut,
          ),
      ],
    ),
    body: _data == null && _busy
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_data != null)
                ...switch (widget.section) {
                  'Users' => _users(),
                  'My programs' => _programs(),
                  'Training plans' => _plans(),
                  'Skills assessment' => _assessmentWidgets(),
                  'Notifications' => _notifications(),
                  _ => _security(),
                },
            ],
          ),
  );
}

class YouthPicker extends StatefulWidget {
  const YouthPicker({super.key});
  @override
  State<YouthPicker> createState() => _YouthPickerState();
}

class _YouthPickerState extends State<YouthPicker> {
  int _page = 1;
  late Future<Map<String, dynamic>> _future = ApiClient.instance.workspace(
    '/tesda/choices',
  );
  void _load(int page) => setState(() {
    _page = page;
    _future = ApiClient.instance.workspace('/tesda/choices?page=$page');
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tkL10n(context).chooseYouthAccount)),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => _load(_page),
              child: Text(tkL10n(context).couldNotLoadTryAgain),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final page = asMap(snapshot.data!['youthUsers']);
        return ListView(
          children: [
            if (asList(page['data']).isEmpty)
              ListTile(title: Text(tkL10n(context).noActiveYouthAccounts)),
            for (final user in asList(page['data']))
              ListTile(
                title: Text('${user['name']}'),
                subtitle: Text(
                  '${user['tesda_choice']?['qualification_title'] ?? 'No plan selected'}',
                ),
                onTap: () => Navigator.pop(context, user['id']),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                TextButton(
                  onPressed: _page > 1 ? () => _load(_page - 1) : null,
                  child: Text(tkL10n(context).previous),
                ),
                TextButton(
                  onPressed: _page < (page['last_page'] as num? ?? 1)
                      ? () => _load(_page + 1)
                      : null,
                  child: Text(tkL10n(context).next),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}
