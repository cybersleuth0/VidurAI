import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/string_x.dart';
import '../../core/widgets.dart';
import '../add_sources/check_provider.dart';
import '../analysis/models/product_report.dart';

// ═══════════════════════════════════════════════════════════════════════════
// SCREEN
// ═══════════════════════════════════════════════════════════════════════════

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<CheckProvider>().report;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: pagePadding(context, top: 12, bottom: 40),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, size: 26),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border),
                    ),
                    tooltip: 'Back',
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    S.report,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (r == null)
                const Text(
                  'Nothing to show yet.',
                  style: TextStyle(fontSize: 18),
                )
              else
                ..._body(context, r),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, ProductReport r) {
    final v = VerdictStyle.of(r.verdict);
    return [
      Text(
        r.name.orPlaceholder('This product'),
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          height: 1.15,
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: v.bg,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            ScoreRing(score: r.score, color: v.color),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${v.icon} ${v.label}',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: v.color,
                    ),
                  ),
                  Text(
                    '${r.score} ${S.outOf}',
                    style: TextStyle(
                      color: v.color,
                      fontWeight: FontWeight.w600,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (r.summary.isNotEmpty)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                S.top3,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              for (final s in r.summary)
                if (s.isUsable)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('•  ', style: TextStyle(fontSize: 18)),
                        Expanded(
                          child: Text(s, style: const TextStyle(fontSize: 18)),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      const Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _Legend('✅', S.proven),
          _Legend('❌', S.conflict),
          _Legend('🚫', S.missing),
          _Legend('⚠️', S.inconsistent),
        ],
      ),
      SectionTitle('${S.problems} (${r.issues.length})', top: 22),
      if (r.issues.isEmpty)
        const AppCard(
          child: Text('✅ ${S.noProblems}', style: TextStyle(fontSize: 18)),
        ),
      ...r.issues.map((i) {
        final bar = switch (i.type) {
          'conflict' || 'recall' => AppColors.problem,
          'inconsistent' => AppColors.accent,
          _ => AppColors.careful,
        };
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 6, color: bar),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_typeIcon[i.type] ?? '⚠️'} ${i.title.orPlaceholder()}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _typeLabel[i.type] ?? i.type,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: bar,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (i.detail.isUsable)
                          Text(i.detail, style: const TextStyle(fontSize: 17)),
                        if (i.citation.isUsable)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              '📜 ${i.citation}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        if (i.sources.isNotEmpty)
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final s in i.sources)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    s,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
      if (r.webSources.isNotEmpty || r.searchQueries.isNotEmpty) ...[
        const SectionTitle(S.webTitle, top: 22),
        if (r.webSources.isNotEmpty) ...[
          const Text(
            S.webSources,
            style: TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in r.webSources)
                ActionChip(
                  avatar: const Icon(Icons.link, size: 18),
                  label: Text((s['title']?.toString()).orPlaceholder()),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '${s['uri']}'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          S.linkCopied,
                          style: TextStyle(color: Colors.white),
                        ),
                        backgroundColor: AppColors.ink,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(20)),
                        ),
                        margin: EdgeInsets.all(20),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
        if (r.searchQueries.isNotEmpty) ...[
          const SizedBox(height: 12),
          // shortcut: Grounding ToS wants the rendered searchEntryPoint; we show the queries instead. Upgrade with a WebView later.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in r.searchQueries)
                Chip(
                  avatar: const Icon(Icons.search, size: 18),
                  label: Text('${S.googleSearch}: $q'),
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                ),
            ],
          ),
        ],
      ],
      if (r.claims.isNotEmpty) ...[
        const SectionTitle(S.claims, top: 22),
        AppCard(
          child: Column(
            children: [
              ...r.claims.map((c) {
                final style = VerdictStyle.of(switch (c.tag) {
                  'proven' => 'ok',
                  'contradicted' => 'problem',
                  _ => 'careful',
                });
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.text.orPlaceholder(),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (c.reason.isUsable)
                              Text(
                                c.reason!,
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: AppColors.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: style.bg,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${_tagIcon[c.tag] ?? '⚠️'} ${_tagLabel[c.tag] ?? c.tag}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: style.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
      if (r.facts.isNotEmpty) ...[
        const SectionTitle(S.facts, top: 22),
        AppCard(
          child: Column(
            children: [
              ...r.facts.map((f) {
                final flag = f.status == 'ok'
                    ? ''
                    : ' ${_typeIcon[f.status] ?? ''}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          f.label.orPlaceholder(),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${f.value.orPlaceholder('❓ ${S.notGiven}')}$flag',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (f.sources.isNotEmpty)
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 6,
                                children: [
                                  for (final s in f.sources)
                                    Container(
                                      margin: const EdgeInsets.only(top: 3),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        s,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
      if (r.safety.isNotEmpty) ...[
        const SectionTitle('🛡️ ${S.safety}', top: 22),
        for (final s in r.safety)
          AppCard(
            color: s.isIssue ? AppColors.problemBg : AppColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.isIssue ? '❗ ' : ''}${s.title.orPlaceholder()}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (s.detail.isUsable)
                  Text(s.detail, style: const TextStyle(fontSize: 17)),
              ],
            ),
          ),
      ],
      const SizedBox(height: 8),
      const Text(
        S.foot,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: AppColors.muted),
      ),
    ];
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// WIDGETS
// ═══════════════════════════════════════════════════════════════════════════

const _typeIcon = {
  'recall': '🚨',
  'conflict': '❌',
  'missing': '🚫',
  'inconsistent': '⚠️',
};
const _typeLabel = {
  'recall': 'Web alert',
  'conflict': S.conflict,
  'missing': S.missing,
  'inconsistent': S.inconsistent,
};
const _tagIcon = {
  'proven': '✅',
  'contradicted': '❌',
  'unproven': '⚠️',
  'missing': '🚫',
};
const _tagLabel = {
  'proven': S.proven,
  'contradicted': S.contradicted,
  'unproven': S.unproven,
  'missing': S.missing,
};

class _Legend extends StatelessWidget {
  const _Legend(this.icon, this.label);
  final String icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: AppColors.border),
    ),
    child: Text(
      '$icon $label',
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  );
}
