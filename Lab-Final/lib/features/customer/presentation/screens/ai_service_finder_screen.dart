import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/ai/ai_service_client.dart';
import '../../../../data/repositories/fixmate_store.dart';
import '../../../../domain/services/provider_ranking.dart';
import '../../../../shared/ui_helpers.dart';

/// AI Smart Service Finder.
///
/// 1. The customer describes the problem in their own words.
/// 2. The trained ML classifier (FastAPI `ai_service/`) suggests one of the four
///    FixMate categories, with confidence and the words that drove it.
/// 3. The customer confirms or corrects the category (corrections are sent as
///    feedback; the description only with explicit consent).
/// 4. Providers in the chosen category are ordered by [ProviderRanking]
///    (transparent rules, not ML) and the customer continues into the existing
///    booking flow with the description pre-filled.
class AiServiceFinderScreen extends ConsumerStatefulWidget {
  const AiServiceFinderScreen({super.key});

  static const examples = [
    'AC se pani tapak raha hai',
    'Kitchen sink is blocked',
    'Switch board is sparking',
    'Darwaza band nahi ho raha',
  ];

  @override
  ConsumerState<AiServiceFinderScreen> createState() => _AiServiceFinderScreenState();
}

class _AiServiceFinderScreenState extends ConsumerState<AiServiceFinderScreen> {
  final _descCtrl = TextEditingController();
  bool _loading = false;
  String? _inputError;
  String? _serviceError;
  AiPrediction? _prediction;
  String _submittedText = '';
  ServiceCategoryId? _selected;
  bool _shareText = false;
  final Set<ServiceCategoryId> _feedbackSent = {};
  bool _storesFeedback = true;
  bool _slow = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    // An online server that is asleep starts waking up while the user types.
    ref.read(aiServiceClientProvider).warmUp().then((stores) {
      if (mounted && stores != null) setState(() => _storesFeedback = stores);
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final text = _descCtrl.text.trim();
    if (text.length < 3) {
      setState(() => _inputError = 'Describe the problem in a few words.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _slow = false;
      _inputError = null;
      _serviceError = null;
      _prediction = null;
      _selected = null;
      _submittedText = text;
      _feedbackSent.clear();
    });
    _slowTimer?.cancel();
    _slowTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _loading) setState(() => _slow = true);
    });
    try {
      final prediction = await ref.read(aiServiceClientProvider).predict(text);
      if (!mounted) return;
      setState(() {
        _prediction = prediction;
        // A low-confidence suggestion is never applied automatically.
        _selected = prediction.lowConfidence ? null : prediction.categoryId;
      });
    } on AiServiceException catch (e) {
      if (!mounted) return;
      setState(() => _serviceError = e.message);
    } finally {
      _slowTimer?.cancel();
      if (mounted) setState(() => _loading = false);
    }
  }

  void _choose(ServiceCategoryId category) {
    setState(() => _selected = category);
    final p = _prediction;
    if (p == null || category == p.categoryId || _feedbackSent.contains(category)) return;
    _feedbackSent.add(category);
    ref
        .read(aiServiceClientProvider)
        .sendFeedback(
          predicted: p.categoryId,
          corrected: category,
          confidence: p.confidence,
          modelVersion: p.modelVersion,
          consent: _shareText,
          text: _shareText ? _submittedText : null,
        )
        .then((stored) {
      if (mounted) {
        showFixMateSnack(
          context,
          stored ? 'Thanks, your correction was recorded.' : 'Your choice was applied.',
        );
      }
    }).catchError((Object _) {
      if (mounted) {
        showFixMateSnack(context, 'Correction applied here, but it could not be sent.', isError: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return Scaffold(
      appBar: FixMateAppBar(
        glass: true,
        title: const Text('AI Smart Service Finder'),
      ),
      body: FixMateAmbientBackdrop(
        child: FixMateResponsiveContainer(
          maxWidth: 680,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              FixMateSpacing.lg,
              FixMateSpacing.md,
              FixMateSpacing.lg,
              FixMateSpacing.xxl,
            ),
            children: [
              Text(
                'Describe your problem',
                style: context.textTheme.displaySmall?.copyWith(fontSize: 30),
              ),
              const SizedBox(height: 6),
              Text(
                'English or Roman Urdu. The AI suggests a service, and you stay in control of the final choice.',
                style: context.textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateTextField(
                key: const Key('aiFinderInput'),
                controller: _descCtrl,
                hintText: 'e.g. Pankha nahi chal raha aur switch se chingari nikal rahi hai',
                maxLines: 4,
                minLines: 3,
                maxLength: 500,
                errorText: _inputError,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _find(),
              ),
              const SizedBox(height: FixMateSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final ex in AiServiceFinderScreen.examples)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FixMateFilterChip(
                          label: ex,
                          onTap: () => setState(() {
                            _descCtrl.text = ex;
                            _inputError = null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: FixMateSpacing.md),
              FixMateButton(
                key: const Key('aiFinderSubmit'),
                label: 'Find the Right Service',
                icon: Icons.auto_awesome_rounded,
                size: FixMateButtonSize.lg,
                expanded: true,
                isLoading: _loading,
                onPressed: _loading ? null : _find,
              ),
              if (_loading && _slow) ...[
                const SizedBox(height: FixMateSpacing.sm),
                Text(
                  'The AI server is waking up. This can take about a minute.',
                  key: const Key('aiServerWaking'),
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
              const SizedBox(height: FixMateSpacing.lg),
              if (_serviceError != null) ...[
                FixMateDisclaimerBanner(
                  key: const Key('aiServiceError'),
                  icon: Icons.cloud_off_rounded,
                  title: 'AI suggestion unavailable',
                  message: _serviceError!,
                  tone: FixMateBannerTone.error,
                ),
                const SizedBox(height: FixMateSpacing.md),
                _CategoryPicker(
                  title: 'Choose a service yourself',
                  selected: _selected,
                  onChoose: _choose,
                ),
              ],
              if (_prediction != null) ...[
                _PredictionCard(prediction: _prediction!, selected: _selected),
                const SizedBox(height: FixMateSpacing.md),
                _CategoryPicker(
                  title: _prediction!.lowConfidence
                      ? 'Please confirm the right service'
                      : 'Wrong category? Choose the right one',
                  selected: _selected,
                  onChoose: _choose,
                ),
                if (_storesFeedback) CheckboxListTile(
                  key: const Key('aiShareConsent'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _shareText,
                  onChanged: (v) => setState(() => _shareText = v ?? false),
                  title: Text(
                    'Include my description when I correct a category, to help improve FixMate AI.',
                    style: context.textTheme.bodySmall,
                  ),
                  subtitle: Text(
                    'Optional. Phone numbers and emails are masked. Without this, only the categories are sent.',
                    style: context.textTheme.labelSmall?.copyWith(color: colors.textMuted),
                  ),
                ),
              ],
              if (_selected != null) ...[
                const SizedBox(height: FixMateSpacing.md),
                _RankedProviders(category: _selected!, description: _submittedText),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PredictionCard extends StatelessWidget {
  const _PredictionCard({required this.prediction, required this.selected});

  final AiPrediction prediction;
  final ServiceCategoryId? selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final spec = FixMateCategories.byId(prediction.categoryId);
    final pct = (prediction.confidence * 100).round();
    final corrected = selected != null && selected != prediction.categoryId;

    return FixMateCard(
      key: const Key('aiPredictionCard'),
      gradient: FixMatePalette.aiGradient,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: spec.accentBg, shape: BoxShape.circle),
                child: Icon(spec.icon, color: spec.iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI suggestion', style: context.textTheme.labelSmall),
                    Text(
                      spec.label,
                      style: context.textTheme.titleLarge?.copyWith(
                        color: colors.secondary,
                        fontWeight: FontWeight.w600,
                        decoration: corrected ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ],
                ),
              ),
              FixMateStatusBadge(
                label: prediction.lowConfidence ? 'Not sure ($pct%)' : '$pct% confident',
                tone: prediction.lowConfidence ? FixMateBadgeTone.warning : FixMateBadgeTone.emerald,
                compact: true,
              ),
            ],
          ),
          if (prediction.lowConfidence) ...[
            const SizedBox(height: FixMateSpacing.sm),
            Text(
              'The model is not confident about this one. Please pick the service that fits below.',
              style: context.textTheme.bodySmall?.copyWith(color: colors.warning),
            ),
          ],
          if (corrected) ...[
            const SizedBox(height: FixMateSpacing.sm),
            Text(
              'You changed this to ${FixMateCategories.byId(selected!).label}.',
              style: context.textTheme.bodySmall?.copyWith(color: colors.primary),
            ),
          ],
          const SizedBox(height: FixMateSpacing.md),
          Text('Why this suggestion', style: context.textTheme.titleSmall),
          const SizedBox(height: 6),
          if (prediction.topTerms.isEmpty)
            Text(
              'No familiar words were found in your description.',
              style: context.textTheme.bodySmall,
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in prediction.topTerms)
                  FixMateStatusBadge(label: '"${t.term}"', tone: FixMateBadgeTone.info, compact: true),
              ],
            ),
          const SizedBox(height: FixMateSpacing.md),
          Text('All categories', style: context.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final p in prediction.probabilities)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      FixMateCategories.byId(p.categoryId).label,
                      style: context.textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: FixMateRadius.pillAll,
                      child: LinearProgressIndicator(
                        value: p.probability,
                        minHeight: 8,
                        backgroundColor: colors.surfaceSubtle,
                        color: p.categoryId == prediction.categoryId ? colors.primary : colors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${(p.probability * 100).round()}%',
                      textAlign: TextAlign.end,
                      style: context.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'Suggested by a machine-learning model (v${prediction.modelVersion}) trained on synthetic examples. It can be wrong.',
            style: context.textTheme.labelSmall?.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({required this.title, required this.selected, required this.onChoose});

  final String title;
  final ServiceCategoryId? selected;
  final ValueChanged<ServiceCategoryId> onChoose;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.textTheme.titleSmall?.copyWith(color: context.fmColors.secondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in FixMateCategories.initialFour)
              FixMateFilterChip(
                key: Key('aiCategory_${c.id.name}'),
                label: c.label,
                icon: c.icon,
                selected: selected == c.id,
                onTap: () => onChoose(c.id),
              ),
          ],
        ),
      ],
    );
  }
}

class _RankedProviders extends ConsumerWidget {
  const _RankedProviders({required this.category, required this.description});

  final ServiceCategoryId category;
  final String description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(fixMateStoreProvider);
    final colors = context.fmColors;
    final user = platform.activeUser;
    final addresses = platform.addresses.where((a) => a.ownerId == (user?.id ?? '')).toList();
    final address = addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;
    final categoryActive =
        platform.categories.where((c) => c.id == category).firstOrNull?.active ?? true;
    final ranked = ProviderRanking.rank(
      category: category,
      profiles: platform.providerProfiles,
      users: platform.users,
      categories: platform.categories,
      customerArea: address?.area,
    );
    final label = FixMateCategories.byId(category).label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recommended ${label}s',
          style: context.textTheme.titleLarge?.copyWith(
            color: colors.secondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ranked by fixed rules, not by AI: availability 25, service area 25, rating 30 and experience 20 points'
          '${address != null ? ', for ${address.area}' : ''}.',
          style: context.textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: FixMateSpacing.md),
        if (!categoryActive)
          FixMateDisclaimerBanner(
            icon: Icons.pause_circle_outline_rounded,
            title: '$label service is paused',
            message: 'FixMate has temporarily paused new bookings for this service.',
            tone: FixMateBannerTone.warning,
          )
        else if (ranked.isEmpty)
          FixMateEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No $label available',
            message: 'There are no verified ${label}s accepting requests right now.',
          )
        else
          for (final (i, r) in ranked.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: FixMateSpacing.md),
              child: _RankedProviderCard(rank: i + 1, ranked: r, description: description),
            ),
      ],
    );
  }
}

class _RankedProviderCard extends StatelessWidget {
  const _RankedProviderCard({required this.rank, required this.ranked, required this.description});

  final int rank;
  final RankedProvider ranked;
  final String description;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final p = ranked.profile;
    return FixMateCard(
      key: Key('aiRanked_${p.userId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: colors.primarySoft,
                child: Text(p.initials, style: TextStyle(color: colors.primary, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('#$rank  ${p.displayName}', style: context.textTheme.titleSmall),
                    Text(
                      '${p.primaryArea} · ${p.distanceKm.toStringAsFixed(1)} km · from Rs ${p.startingChargePkr}',
                      style: context.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              FixMateStatusBadge(
                label: '${ranked.totalScore.round()}/100',
                tone: FixMateBadgeTone.gold,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: FixMateSpacing.sm),
          for (final f in ranked.factors)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(width: 92, child: Text(f.label, style: context.textTheme.labelSmall)),
                  Expanded(
                    child: Text(
                      f.detail,
                      style: context.textTheme.labelSmall?.copyWith(color: colors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${f.points.toStringAsFixed(f.points % 1 == 0 ? 0 : 1)}/${f.maxPoints.toStringAsFixed(0)}',
                    style: context.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          const SizedBox(height: FixMateSpacing.sm),
          Row(
            children: [
              Expanded(
                child: FixMateButton(
                  label: 'View Profile',
                  variant: FixMateButtonVariant.secondary,
                  size: FixMateButtonSize.sm,
                  onPressed: () => context.push('/customer/provider/${p.userId}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FixMateButton(
                  key: Key('aiBook_${p.userId}'),
                  label: 'Request Booking',
                  size: FixMateButtonSize.sm,
                  icon: Icons.event_available_rounded,
                  onPressed: () => context.push(
                    '/customer/book/${p.userId}?desc=${Uri.encodeComponent(description)}',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
