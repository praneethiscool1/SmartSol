import '../models/backend_models.dart';

abstract class BackendGateway {
  Future<BackendHealth> checkHealth();
  Future<BackendModelStatus> fetchModelStatus();
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  );
  Future<BackendGeminiStatus> fetchGeminiStatus();
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  );
}
