from .factory import create_app
from .services.gemini_service import GeminiService

app = create_app(GeminiService())
