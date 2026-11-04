class BackendHealth {
  const BackendHealth({
    required this.status,
    required this.service,
    required this.mode,
  });

  final String status;
  final String service;
  final String mode;
}

class BackendModelStatus {
  const BackendModelStatus({
    required this.modelVersion,
    required this.trainedModelAvailable,
    required this.clinicalValidationAvailable,
    required this.supportedTasks,
    required this.limitation,
  });

  final String modelVersion;
  final bool trainedModelAvailable;
  final bool clinicalValidationAvailable;
  final List<String> supportedTasks;
  final String limitation;
}

class BackendObservation {
  const BackendObservation({required this.kind, required this.message});

  final String kind;
  final String message;
}

class BackendAnalysisResponse {
  const BackendAnalysisResponse({
    required this.schemaVersion,
    required this.provenance,
    required this.dataSource,
    required this.assessmentStatus,
    required this.modelStatus,
    required this.uncertainty,
    required this.observations,
    required this.limitations,
    required this.safeNextSteps,
  });

  final String schemaVersion;
  final String provenance;
  final String dataSource;
  final String assessmentStatus;
  final String modelStatus;
  final String uncertainty;
  final List<BackendObservation> observations;
  final List<String> limitations;
  final List<String> safeNextSteps;
}

class BackendSessionAnalysisRequest {
  const BackendSessionAnalysisRequest(this._body);

  final Map<String, Object?> _body;

  Map<String, Object?> toJson() => Map<String, Object?>.unmodifiable(_body);
}

class BackendGeminiStatus {
  const BackendGeminiStatus({
    required this.configured,
    required this.model,
    required this.simulatedDataOnly,
    required this.detail,
  });

  final bool configured;
  final String model;
  final bool simulatedDataOnly;
  final String detail;
}

class BackendGeminiExplanationRequest {
  const BackendGeminiExplanationRequest({
    required this.sessionSummary,
    required this.consentToCloudProcessing,
  });

  final BackendSessionAnalysisRequest sessionSummary;
  final bool consentToCloudProcessing;

  Map<String, Object?> toJson() => <String, Object?>{
    'session_summary': sessionSummary.toJson(),
    'consent_to_cloud_processing': consentToCloudProcessing,
  };
}

class BackendGeminiExplanation {
  const BackendGeminiExplanation({
    required this.model,
    required this.reportTitle,
    required this.sessionSummary,
    required this.keyObservations,
    required this.baselineExplanation,
    required this.metricExplanations,
    required this.dataQualityExplanation,
    required this.safeNextSteps,
    required this.professionalAssessmentGuidance,
    required this.limitations,
    required this.isDemo,
  });

  final String model;
  final String reportTitle;
  final String sessionSummary;
  final List<String> keyObservations;
  final String baselineExplanation;
  final List<String> metricExplanations;
  final String dataQualityExplanation;
  final List<String> safeNextSteps;
  final String professionalAssessmentGuidance;
  final List<String> limitations;
  final bool isDemo;
}
