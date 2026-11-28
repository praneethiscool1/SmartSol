"""Provider errors shared by the local API and Worker."""


class GeminiUnavailableError(RuntimeError):
    pass


class GeminiProviderError(RuntimeError):
    pass


class GeminiTimeoutError(GeminiProviderError):
    pass


class GeminiRateLimitError(RuntimeError):
    pass
