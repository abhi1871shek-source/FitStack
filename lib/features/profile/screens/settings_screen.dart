import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/providers/auth_provider.dart';
import '../../day_counter/screens/day_counters_screen.dart';
import '../../diet/providers/diet_preference_provider.dart';
import '../../habits/providers/push_subscription_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _ageController;
  late TextEditingController _weightController;
  late TextEditingController _heightController;
  late TextEditingController _otherHealthController;
  late TextEditingController _calorieTargetController;

  late String _biologicalSex;
  late String _experienceLevel;
  late String _primaryGoal;
  late String _bodyType;
  late List<String> _selectedHealthConcerns;

  bool _isSaving = false;

  final List<String> _sexOptions = ['Male', 'Female', 'Other'];
  final List<String> _levelOptions = ['Beginner', 'Intermediate', 'Advanced'];
  final List<String> _goalOptions = [
    'Weight Loss',
    'Muscle Gain',
    'Maintain Weight',
    'General Fitness',
    'Athletic Performance'
  ];
  final List<String> _bodyTypeOptions = [
    'Average',
    'Ectomorph',
    'Mesomorph',
    'Endomorph'
  ];
  final List<String> _healthConcernOptions = [
    'None',
    'Joint Pain',
    'High Blood Pressure',
    'Diabetes',
    'Asthma',
    'Back Issues'
  ];

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider);
    final dietPref = ref.read(dietPreferenceProvider);
    final currentCalorieTarget = dietPref.calorieTarget ?? ref.read(dietPreferenceProvider.notifier).calculatedCalories;

    _nameController = TextEditingController(text: user?.displayName ?? '');
    _ageController = TextEditingController(
        text: user?.age != null ? user!.age.toString() : '25');
    _weightController = TextEditingController(
        text: user?.weightKg != null ? user!.weightKg.toString() : '70');
    _heightController = TextEditingController(
        text: user?.heightCm != null ? user!.heightCm.toString() : '175');
    _otherHealthController =
        TextEditingController(text: user?.otherHealthConcern ?? '');
    _calorieTargetController =
        TextEditingController(text: currentCalorieTarget.toString());

    _biologicalSex = user?.biologicalSex ?? 'Male';
    if (!_sexOptions.contains(_biologicalSex)) {
      _biologicalSex = 'Male';
    }

    _experienceLevel = user?.experienceLevel ?? 'Intermediate';
    if (!_levelOptions.contains(_experienceLevel)) {
      _experienceLevel = 'Intermediate';
    }

    _primaryGoal = user?.primaryGoal ?? 'Muscle Gain';
    if (!_goalOptions.contains(_primaryGoal)) {
      _primaryGoal = 'Muscle Gain';
    }

    _bodyType = user?.bodyType ?? 'Average';
    if (!_bodyTypeOptions.contains(_bodyType)) {
      _bodyType = 'Average';
    }

    _selectedHealthConcerns = List<String>.from(user?.healthConcerns ?? []);
    if (_selectedHealthConcerns.isEmpty) {
      _selectedHealthConcerns.add('None');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _otherHealthController.dispose();
    _calorieTargetController.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final currentUser = ref.read(authProvider);
    if (currentUser == null) return;

    final updatedUser = currentUser.copyWith(
      displayName: _nameController.text.trim(),
      age: int.tryParse(_ageController.text.trim()) ?? 25,
      weightKg: double.tryParse(_weightController.text.trim()) ?? 70.0,
      heightCm: double.tryParse(_heightController.text.trim()) ?? 175.0,
      biologicalSex: _biologicalSex,
      experienceLevel: _experienceLevel,
      primaryGoal: _primaryGoal,
      bodyType: _bodyType,
      healthConcerns: _selectedHealthConcerns,
      otherHealthConcern: _otherHealthController.text.trim(),
      isProfileComplete: true,
    );

    await ref.read(authProvider.notifier).updateProfile(updatedUser);

    final calorieVal = int.tryParse(_calorieTargetController.text.trim());
    if (calorieVal != null && calorieVal > 0) {
      ref.read(dietPreferenceProvider.notifier).setCalorieTarget(calorieVal);
    }

    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text('Profile & Calorie settings saved to Supabase!'),
            ],
          ),
          backgroundColor: AppColors.primary,
          duration: Duration(seconds: 2),
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Account Settings',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Day Counters Section
                Container(
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(
                    color: AppColors.ofCardSurface(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.ofBorderSubdued(context)),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.timer_outlined, color: AppColors.primary, size: 20),
                    ),
                    title: Text(
                      'Day Counters',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    subtitle: Text(
                      'Track days elapsed or countdown to milestones',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.ofTextMuted(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 20, color: AppColors.primary),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DayCountersScreen()),
                      );
                    },
                  ),
                ),

                // Habit Reminders (Web Push) Section
                _buildHabitPushCard(context),

                const Text(
                  'Profile Information',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),

                // Name & Email (Readonly email)
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name / Display Name',
                    prefixIcon: Icon(Icons.person_outline, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                  ),
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Please enter your name'
                      : null,
                ),
                const SizedBox(height: 14),

                // Metrics Row (Age, Weight, Height)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ageController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Age',
                          suffixText: 'yrs',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                        ),
                        validator: (val) =>
                            val == null || int.tryParse(val) == null
                                ? 'Invalid'
                                : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _weightController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Weight',
                          suffixText: 'kg',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                        ),
                        validator: (val) =>
                            val == null || double.tryParse(val) == null
                                ? 'Invalid'
                                : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _heightController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Height',
                          suffixText: 'cm',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                        ),
                        validator: (val) =>
                            val == null || double.tryParse(val) == null
                                ? 'Invalid'
                                : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                const Text(
                  'Nutrition & Daily Target',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _calorieTargetController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily Calorie Target',
                    suffixText: 'kcal',
                    prefixIcon: Icon(Icons.local_fire_department_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                    helperText: 'Manually override your daily calorie goal',
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter a calorie target';
                    }
                    final parsed = int.tryParse(val.trim());
                    if (parsed == null || parsed < 500 || parsed > 10000) {
                      return 'Enter valid calories (500-10,000)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                const Text(
                  'Fitness Profile & Goals',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),

                // Biological Sex
                DropdownButtonFormField<String>(
                  value: _biologicalSex,
                  decoration: const InputDecoration(
                    labelText: 'Biological Sex',
                    prefixIcon: Icon(Icons.wc, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                  ),
                  items: _sexOptions
                      .map((sex) => DropdownMenuItem(
                            value: sex,
                            child: Text(sex),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _biologicalSex = val);
                  },
                ),
                const SizedBox(height: 14),

                // Primary Goal
                DropdownButtonFormField<String>(
                  value: _primaryGoal,
                  decoration: const InputDecoration(
                    labelText: 'Primary Fitness Goal',
                    prefixIcon: Icon(Icons.flag_outlined, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
                  ),
                  items: _goalOptions
                      .map((goal) => DropdownMenuItem(
                            value: goal,
                            child: Text(goal),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _primaryGoal = val);
                  },
                ),
                const SizedBox(height: 14),

                // Experience Level & Body Type Row
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _experienceLevel,
                        decoration: const InputDecoration(
                          labelText: 'Experience Level',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                        ),
                        items: _levelOptions
                            .map((lvl) => DropdownMenuItem(
                                  value: lvl,
                                  child: Text(lvl,
                                      style: const TextStyle(fontSize: 12)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _experienceLevel = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _bodyType,
                        decoration: const InputDecoration(
                          labelText: 'Body Type',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                        ),
                        items: _bodyTypeOptions
                            .map((bt) => DropdownMenuItem(
                                  value: bt,
                                  child: Text(bt,
                                      style: const TextStyle(fontSize: 12)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _bodyType = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Health Concerns Multi-Select Chips
                const Text(
                  'Health & Physical Conditions',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _healthConcernOptions.map((concern) {
                    final isSelected =
                        _selectedHealthConcerns.contains(concern);
                    return ChoiceChip(
                      label: Text(concern),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: isSelected ? Colors.white : null,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (concern == 'None') {
                            _selectedHealthConcerns = ['None'];
                          } else {
                            _selectedHealthConcerns.remove('None');
                            if (selected) {
                              _selectedHealthConcerns.add(concern);
                            } else {
                              _selectedHealthConcerns.remove(concern);
                            }
                            if (_selectedHealthConcerns.isEmpty) {
                              _selectedHealthConcerns.add('None');
                            }
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),

                // Submit Save Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    onPressed: _isSaving ? null : _saveSettings,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Save Profile Changes',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'Made by Abhishek K',
                    style: AppTypography.labelUpper.copyWith(
                      color: AppColors.ofTextMuted(context),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHabitPushCard(BuildContext context) {
    final pushState = ref.watch(pushSubscriptionProvider);
    final user = ref.watch(authProvider);
    final isDemo = (user?.id == 'demo_user_123') ||
        (kIsWeb && Uri.base.toString().contains('demo=true'));

    final cardColor = AppColors.ofCardSurface(context);
    final borderColor = AppColors.ofBorderSubdued(context);
    final textPrimary = AppColors.ofTextPrimary(context);
    final textMuted = AppColors.ofTextMuted(context);

    final String permLabel;
    final Color permColor;
    final String statusMessage;

    if (isDemo) {
      permLabel = 'DEMO MODE';
      permColor = textMuted;
      statusMessage =
          'Push subscriptions are disabled in Demo Mode. Sign in with an account to enable.';
    } else if (!kIsWeb || !pushState.isSupported) {
      permLabel = 'UNSUPPORTED';
      permColor = textMuted;
      statusMessage = pushState.isIos && !pushState.isStandalonePwa
          ? 'On iPhone/iPad (iOS 16.4+), tap Share → Add to Home Screen and open FitStack from your Home Screen to enable push reminders.'
          : 'Web Push is not supported on this browser or device.';
    } else if (pushState.permissionState == 'denied') {
      permLabel = 'DENIED';
      permColor = AppColors.error;
      statusMessage =
          'Notifications are blocked in your browser. Allow notifications for this site in browser settings and retry.';
    } else if (pushState.permissionState == 'granted') {
      permLabel = 'GRANTED';
      permColor = AppColors.primary;
      statusMessage = pushState.isSubscribed
          ? 'Subscribed on this device (${pushState.timezone}).'
          : 'Permission granted. Turn on to register this device for habit reminders.';
    } else {
      permLabel = 'DEFAULT';
      permColor = Colors.orange;
      statusMessage =
          'Turn on to receive habit reminders even when FitStack is closed.';
    }

    final bool canToggle =
        !isDemo && kIsWeb && pushState.isSupported && !pushState.isLoading;

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Habit reminders (push)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: permColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            permLabel,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: permColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      statusMessage,
                      style: TextStyle(
                        fontSize: 11,
                        color: textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (pushState.isLoading)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                )
              else
                Switch(
                  value: pushState.isSubscribed,
                  activeColor: AppColors.primary,
                  onChanged: canToggle
                      ? (enable) async {
                          final notifier =
                              ref.read(pushSubscriptionProvider.notifier);
                          final ok = enable
                              ? await notifier.enablePushReminders()
                              : await notifier.disablePushReminders();
                          if (!context.mounted) return;
                          final updated = ref.read(pushSubscriptionProvider);
                          if (!ok && updated.errorMessage != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(updated.errorMessage!),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          } else if (ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  enable
                                      ? 'Push habit reminders enabled for this device.'
                                      : 'Push habit reminders disabled for this device.',
                                ),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          }
                        }
                      : null,
                ),
            ],
          ),
          if (pushState.isIos) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.ofSurfaceSubdued(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.phone_iphone,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'iOS requirement: Safari tabs cannot receive Web Push. Tap Share → Add to Home Screen (iOS 16.4+) and open FitStack from your Home Screen.',
                      style: TextStyle(
                        fontSize: 11,
                        color: textMuted,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (pushState.errorMessage != null && !isDemo) ...[
            const SizedBox(height: 8),
            Text(
              pushState.errorMessage!,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
