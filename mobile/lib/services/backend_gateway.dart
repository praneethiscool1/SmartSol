import '../models/backend_models.dart';
export 'backend_client.dart'
    show BackendConnectionException, BackendResponseException;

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
