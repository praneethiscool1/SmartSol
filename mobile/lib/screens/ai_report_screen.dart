import 'dart:io';

import 'package:flutter/material.dart';

import '../services/session_export_service.dart';

import '../controllers/session_controller.dart';
import '../models/backend_models.dart';
import '../models/walking_session.dart';
import '../services/backend_gateway.dart';
import '../services/backend_client.dart';
import 'hosted_account_dialog.dart';
import '../services/personal_baseline_service.dart';
import '../services/session_backend_mapper.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pressure_units.dart';
import '../utils/report_presentation.dart';
import '../widgets/demo_banner.dart';

class AiReportScreen extends StatefulWidget {
  const AiReportScreen({
    super.key,
    required this.controller,
    required this.session,
    required this.backend,
  });

  final SessionController controller;
  final WalkingSession session;
  final BackendGateway backend;

  @override
  State<AiReportScreen> createState() => _AiReportScreenState();
}

class _AiReportScreenState extends State<AiReportScreen> {
  BackendClient? get _client => switch (widget.backend) {
    final BackendClient client => client,
    _ => null,
  };
  bool get _hosted => _client?.isHosted ?? false;

  bool _consent = false;
  bool _geminiConsent = false;
  bool _checking = true;
  bool _analysing = false;
  bool _explaining = false;
  String? _connectionError;
  String? _requestMessage;
  BackendHealth? _health;
  BackendModelStatus? _modelStatus;
  BackendAnalysisResponse? _analysis;
  BackendGeminiStatus? _geminiStatus;
  BackendGeminiExplanation? _geminiExplanation;

  @override
  void initState() {
    super.initState();
    _checkBackend();
  }

  Future<void> _checkBackend() async {
    setState(() {
      _checking = true;
      _connectionError = null;
    });
    try {
      final values = await Future.wait<Object>(<Future<Object>>[
        widget.backend.checkHealth(),
        widget.backend.fetchModelStatus(),
        widget.backend.fetchGeminiStatus(),
      ]);
      if (!mounted) return;
      setState(() {
        _health = values[0] as BackendHealth;
        _modelStatus = values[1] as BackendModelStatus;
        _geminiStatus = values[2] as BackendGeminiStatus;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _connectionError = error.toString());
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _requestGeminiExplanation() async {
    if (!_consent) {
      setState(() {
        _requestMessage =
            'First consent to sending this summary to SmartSol for validation.';
      });
      return;
    }
    if (!_geminiConsent) {
      setState(() {
        _requestMessage = 'Separate consent is required before sending the selected summary to Gemini.';
      });
      return;
    }
    if (!widget.session.isSimulated) {
      setState(() {
        _requestMessage = 'Gemini explanations are limited to simulated demonstration data in this development phase.';
      });
      return;
    }
    setState(() {
      _explaining = true;
      _requestMessage = null;
    });
    try {
      final priorSessions = widget.controller.history.where(
        (candidate) => candidate.id != widget.session.id,
      );
      final baseline = const PersonalBaselineService().compareMeanLoad(
        widget.session,
        priorSessions,
      );
      final summary = const SessionBackendMapper().map(
        widget.session,
        baselineComparison: baseline,
      );
      final explanation = await widget.backend.explainSessionWithGemini(
        BackendGeminiExplanationRequest(
          sessionSummary: summary,
          consentToCloudProcessing: true,
        ),
      );
      if (!mounted) return;
      setState(() => _geminiExplanation = explanation);
    } on BackendConnectionException catch (error) {
      if (!mounted) return;
      setState(() {
        _requestMessage =
            'Cannot reach the SmartSol backend. Your local analysis remains available. $error';
      });
    } on BackendResponseException catch (error) {
      if (!mounted) return;
      setState(() {
        _requestMessage = error.statusCode == 502
            ? 'Gemini could not provide an explanation right now. Your local SmartSol analysis remains available. Please try again later.'
            : (error.statusCode == 504
                  ? 'Gemini took too long and did’t return an explanation.'
                  : 'Gemini explanation is unavailable: ${error.message} Your local SmartSol analysis remains available.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _requestMessage = 'Gemini explanation is unavailable. Your local SmartSol analysis remains available.';
      });
    } finally {
      if (mounted) setState(() => _explaining = false);
    }
  }

  Future<void> _requestAnalysis() async {
    if (!_consent) {
      setState(() {
        _requestMessage = 'Consent is required before sending this summary for backend analysis.';
      });
      return;
    }
    setState(() {
      _analysing = true;
      _requestMessage = null;
    });
    try {
      final priorSessions = widget.controller.history.where(
        (candidate) => candidate.id != widget.session.id,
      );
      final baseline = const PersonalBaselineService().compareMeanLoad(
        widget.session,
        priorSessions,
      );
      final request = const SessionBackendMapper().map(
        widget.session,
        baselineComparison: baseline,
      );
      final analysis = await widget.backend.analyzeSession(request);
      if (!mounted) return;
      setState(() => _analysis = analysis);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _requestMessage =
            'Backend analysis is unavailable. Your local SmartSol insights remain available. $error';
      });
    } finally {
      if (mounted) setState(() => _analysing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localInsights = widget.controller.insightsFor(widget.session);
    return Scaffold(
      appBar: AppBar(title: const Text('Walking report')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: <Widget>[
            if (widget.session.isSimulated) const DemoBanner(compact: true),
            if (widget.session.isSimulated) const SizedBox(height: 14),
            _SectionCard(
              title: 'Your walking summary',
              icon: Icons.directions_walk_outlined,
              child: Text(
                '${formatDuration(widget.session.activeDuration)} of walking • '
                '${widget.session.metrics.estimatedSteps} estimated steps • '
                '${widget.session.isSimulated ? "Simulated peak pressure" : "Peak load"} '
                '${formatSessionPressure(widget.session.metrics.peakLoad, isSimulated: widget.session.isSimulated)}',
              ),
            ),
            const SizedBox(height: 14),
            _backendStatusCard(),
            const SizedBox(height: 14),
            if (_hosted)
              _SectionCard(
                title: 'SmartSol cloud account',
                icon: Icons.person_outline,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hosted reports require internet and an account. Your on-device insights stay available offline.',
                    ),
                    if (_client?.account case final account?)
                      StreamBuilder(
                        stream: account.changes,
                        builder: (context, snapshot) => OutlinedButton(
                          onPressed: _analysing || _explaining
                              ? null
                              : () async {
                                  final previousUser = account.userId;
                                  await showDialog<void>(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (_) =>
                                        HostedAccountDialog(account: account),
                                  );
                                  if (mounted &&
                                      previousUser != account.userId) {
                                    setState(() {
                                      _consent = false;
                                      _geminiConsent = false;
                                      _analysis = null;
                                      _geminiExplanation = null;
                                      _requestMessage = null;
                                    });
                                  }
                                },
                          child: Text(
                            account.signedIn
                                ? 'Manage cloud account'
                                : 'Sign in or create account',
                          ),
                        ),
                      )
                    else
                      const Text('Cloud sign-in is unavailable in this build.'),
                  ],
                ),
              ),
            CheckboxListTile(
              value: _consent,
              contentPadding: EdgeInsets.zero,
              onChanged: (value) => setState(() => _consent = value ?? false),
              title: Text(
                _hosted
                    ? 'Send this summary to SmartSol cloud'
                    : 'Send this summary for local backend analysis',
              ),
              subtitle: Text(
                _hosted
                    ? 'I consent to send this session summary, quality flags, and optional baseline comparison to the hosted SmartSol backend. Raw recordings and personal history stay on this device.'
                    : 'I consent to send only this session summary, quality flags, and optional baseline comparison. Raw frames and identity data are not sent.',
              ),
            ),
            FilledButton.icon(
              onPressed: _analysing ? null : _requestAnalysis,
              icon: _analysing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(
                _analysing
                    ? 'Requesting analysis…'
                    : 'Request backend analysis',
              ),
            ),
            const SizedBox(height: 14),
            _geminiStatusCard(),
            CheckboxListTile(
              value: _geminiConsent,
              contentPadding: EdgeInsets.zero,
              onChanged: widget.session.isSimulated
                  ? (value) => setState(() => _geminiConsent = value ?? false)
                  : null,
              title: const Text(
                'Allow a Gemini cloud explanation for this demo',
              ),
              subtitle: const Text(
                'Send only the validated simulated session summary to Google Gemini to explain it in plain language. No raw frames, identity data, or device identifiers are sent. This is optional and requires separate consent from SmartSol backend analysis.',
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _explaining || _geminiStatus?.configured != true
                  ? null
                  : _requestGeminiExplanation,
              icon: _explaining
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              label: Text(
                _explaining
                    ? 'Generating Gemini explanation…'
                    : 'Generate Gemini explanation',
              ),
            ),
            if (_requestMessage case final message?) ...<Widget>[
              const SizedBox(height: 12),
              _MessageCard(message: message, caution: true),
            ],
            if (_geminiExplanation case final explanation?) ...<Widget>[
              const SizedBox(height: 12),
              _GeminiExplanationCard(explanation: explanation),
            ],
            const SizedBox(height: 22),
            if (_analysis == null) ...<Widget>[
              Text(
                'What we noticed',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Worked out on this phone. It keeps working without the backend or when you decline consent.',
              ),
              const SizedBox(height: 8),
              ...localInsights.map(
                (insight) => _MessageCard(
                  title: insight.title,
                  message: insight.message,
                  caution: insight.caution,
                ),
              ),
            ] else ...<Widget>[
              Text(
                'What we noticed',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text('SmartSol cloud analysis'),
              const SizedBox(height: 8),
              _MessageCard(
                title:
                    'Status: ${reportStatusLabel(_analysis!.assessmentStatus)}',
                message: _analysis!.uncertainty,
                caution: _analysis!.assessmentStatus != 'pattern_observation',
              ),
              ..._analysis!.observations.map(
                (item) => _MessageCard(
                  title: reportObservationTitle(item.kind),
                  message: useWalkingReportZoneLabels(item.message),
                ),
              ),
              if (uniqueReportMessages(_analysis!.limitations).isNotEmpty)
                _SectionCard(
                  title: 'Things to know',
                  icon: Icons.info_outline,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: uniqueReportMessages(_analysis!.limitations)
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text('• $item'),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
              const SizedBox(height: 8),
              ..._analysis!.safeNextSteps.map(
                (item) => _MessageCard(title: 'Safe next step', message: item),
              ),
            ],
            const SizedBox(height: 8),
            _SectionCard(
              title: 'About this data',
              icon: Icons.fact_check_outlined,
              child: Text(
                widget.session.isSimulated
                    ? 'This is simulated demonstration data. Pressures in kPa are approximate and not an actual sensor measurement. No trained ML prediction is shown.'
                    : 'The report describes recorded sensor measurements that are not yet pressure-calibrated. No trained ML prediction is shown.',
              ),
            ),
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.tune_outlined),
                title: const Text('Technical details'),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Engine: SmartSol rule engine (available with or without Gemini). No trained ML model is available.\n'
                      '${widget.session.metrics.sampleCount} frames • ${widget.session.metrics.gaitAnalysis.cycleCount} candidate loading cycles\n'
                      '${_analysis == null ? "" : "Source: ${_analysis!.dataSource.replaceAll('_', ' ')}\nProvenance: ${_analysis!.provenance}\nModel status: ${_analysis!.modelStatus.replaceAll('_', ' ')}\n"}'
                      '${widget.session.isSimulated ? "Values: simulated kPa (100 index points = 400 demo kPa)." : "Values: normalized load index out of 100. No pressure calibration."}',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _backendStatusCard() {
    if (_checking) {
      return const _SectionCard(
        title: 'Backend connection',
        icon: Icons.sync,
        child: Text('Checking SmartSol backend…'),
      );
    }
    if (_connectionError case final error?) {
      return _SectionCard(
        title: 'Backend connection',
        icon: Icons.cloud_off_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Unavailable — offline fallback is active.'),
            const SizedBox(height: 6),
            Text(error, style: const TextStyle(fontSize: 12)),
            TextButton.icon(
              onPressed: _checkBackend,
              icon: const Icon(Icons.refresh),
              label: const Text('Check again'),
            ),
          ],
        ),
      );
    }
    return _SectionCard(
      title: 'Backend connection',
      icon: Icons.cloud_done_outlined,
      child: Text(
        '${_health?.service ?? 'SmartSol backend'}: ${_health?.status ?? 'ready'}\n'
        'Model: ${_modelStatus?.modelVersion ?? 'unknown'} — ${_modelStatus?.limitation ?? ''}',
      ),
    );
  }

  Widget _geminiStatusCard() {
    if (_checking) {
      return const _SectionCard(
        title: 'Gemini explanation',
        icon: Icons.auto_awesome_outlined,
        child: Text('Checking optional cloud explanation service…'),
      );
    }
    if (_connectionError != null) {
      return const _SectionCard(
        title: 'Gemini explanation',
        icon: Icons.cloud_off_outlined,
        child: Text(
          'Unavailable while the backend is disconnected. Offline analysis remains available.',
        ),
      );
    }
    final status = _geminiStatus;
    if (status == null || !status.configured) {
      return _SectionCard(
        title: 'Gemini explanation',
        icon: Icons.cloud_off_outlined,
        child: Text(
          status?.detail ??
              'Gemini is not configured. Offline analysis remains available.',
        ),
      );
    }
    return _SectionCard(
      title: 'Gemini explanation',
      icon: Icons.auto_awesome_outlined,
      child: Text(
        'Optional external AI service: ${status.model}. ${status.detail} It explains validated results; it is not a measurement or trained ML prediction.',
      ),
    );
  }
}

class _GeminiExplanationCard extends StatelessWidget {
  const _GeminiExplanationCard({required this.explanation});

  final BackendGeminiExplanation explanation;

  Future<void> _saveExplanation(BuildContext context) async {
    Directory? temporary;
    try {
      temporary = await Directory.systemTemp.createTemp('smartsol_report_');
      final report = [
        'SmartSol | Saved Gemini explanation',
        'Model: ${explanation.model}',
        'Educational report for a simulated walking session.',
        explanation.reportTitle,
        explanation.sessionSummary,
        ...explanation.keyObservations,
        explanation.baselineExplanation,
        ...explanation.metricExplanations,
        explanation.dataQualityExplanation,
        ...explanation.safeNextSteps,
        explanation.professionalAssessmentGuidance,
        ...explanation.limitations,
      ].map(useWalkingReportZoneLabels).join('\n\n');
      final file = await File('${temporary.path}/report.txt').writeAsString(report);
      final result = await const SessionExportService().saveFileToDevice(
        file: file,
        suggestedName: 'SmartSol-Gemini-explanation.txt',
        mimeType: 'text/plain',
      );
      if (!context.mounted || result.isCancelled) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.isSaved ? 'Explanation saved for offline viewing.' : 'Could not save the explanation.'),
      ));
    } on FileSystemException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not write the explanation.')));
      }
    } finally {
      if (temporary != null) {
        try {
          await temporary.delete(recursive: true);
        } on FileSystemException {
          // Android can clear app temporary files independently.
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => _SectionCard(
    title: 'Gemini-generated explanation',
    icon: Icons.auto_awesome_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          explanation.isDemo
              ? 'Educational explanation of simulated data — not a measured result, diagnosis, or trained ML prediction.'
              : 'AI-generated explanation — not a measured result, diagnosis, or trained ML prediction.',
        ),
        const SizedBox(height: 10),
        Text(
          useWalkingReportZoneLabels(explanation.reportTitle),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(useWalkingReportZoneLabels(explanation.sessionSummary)),
        const SizedBox(height: 10),
        const Text(
          'Key observations',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        ...explanation.keyObservations.map(
          (item) => Text('• ${useWalkingReportZoneLabels(item)}'),
        ),
        const SizedBox(height: 10),
        Text(useWalkingReportZoneLabels(explanation.baselineExplanation)),
        const SizedBox(height: 10),
        Text(useWalkingReportZoneLabels(explanation.dataQualityExplanation)),
        const SizedBox(height: 10),
        Text(
          useWalkingReportZoneLabels(
            explanation.professionalAssessmentGuidance,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Gemini model: ${explanation.model}',
          style: const TextStyle(fontSize: 12),
        ),
        TextButton.icon(
          onPressed: () => _saveExplanation(context),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Save explanation for offline viewing'),
        ),
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.title, this.caution = false});

  final String message;
  final String? title;
  final bool caution;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Card(
      color: caution ? semantic.warningBackground : null,
      shape: caution
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.panelRadius),
              side: BorderSide(color: semantic.warningBorder),
            )
          : null,
      child: ListTile(
        leading: Icon(
          caution ? Icons.info_outline : Icons.insights_outlined,
          color: caution
              ? semantic.warningText
              : Theme.of(context).colorScheme.primary,
        ),
        title: title == null
            ? null
            : Text(
                title!,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: caution ? semantic.warningText : null,
                ),
              ),
        subtitle: Text(
          message,
          style: TextStyle(
            color: caution ? semantic.warningText.withValues(alpha: 0.9) : null,
          ),
        ),
      ),
    );
  }
}
