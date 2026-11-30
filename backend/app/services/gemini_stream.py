"""Read the final text from a bounded Gemini Interactions event stream."""

import json

MAX_STREAM_BYTES = 524_288
MAX_TEXT_BYTES = 65_536


class InvalidGeminiStream(ValueError):
    """The provider stream ended without a complete report."""


class GeminiStreamProviderError(InvalidGeminiStream):
    def __init__(self, payload):
        self.payload = payload


class GeminiReportStream:
    def __init__(self):
        self._pending = bytearray()
        self._event_data = []
        self._output_steps = {}
        self._open_steps = set()
        self._size = 0
        self._text_size = 0

    def feed(self, chunk: bytes) -> str | None:
        self._size += len(chunk)
        if self._size > MAX_STREAM_BYTES:
            raise InvalidGeminiStream
        self._pending.extend(chunk)
        lines = self._pending.split(b"\n")
        self._pending = lines.pop()
        for line in lines:
            line = line.removesuffix(b"\r")
            if line.startswith(b"data:"):
                self._event_data.append(line[5:].removeprefix(b" "))
            elif not line and self._event_data:
                raw = b"\n".join(self._event_data)
                self._event_data.clear()
                try:
                    output = self._process(json.loads(raw), raw)
                except (AttributeError, KeyError, TypeError, RecursionError, UnicodeError,
                        json.JSONDecodeError) as error:
                    raise InvalidGeminiStream from error
                if output is not None:
                    return output
        return None

    @property
    def output_state(self):
        if not self._output_steps:
            return "none"
        return "partial" if self._open_steps else "finished"

    def finished_output(self):
        # step.stop explicitly closes the model output, independently of the
        # later interaction.completed event that normally carries usage.
        if self.output_state != "finished" or self._pending or self._event_data:
            return None
        return "".join(part for parts in self._output_steps.values() for part in parts)

    def _process(self, event, raw):
        kind = event["event_type"]
        if kind == "error":
            raise GeminiStreamProviderError(raw)
        if kind == "interaction.completed":
            if (event["interaction"]["status"] != "completed"
                    or self._open_steps or not self._output_steps):
                raise InvalidGeminiStream
            return "".join(part for parts in self._output_steps.values() for part in parts)
        if kind == "step.start" and event["step"]["type"] == "model_output":
            index = event["index"]
            if type(index) is not int or index in self._output_steps:
                raise InvalidGeminiStream
            self._open_steps.add(index)
            self._output_steps[index] = []
        elif kind == "step.stop":
            self._open_steps.discard(event["index"])
        elif kind == "step.delta" and event["delta"]["type"] == "text":
            index = event["index"]
            text = event["delta"]["text"]
            if index not in self._open_steps or not isinstance(text, str):
                raise InvalidGeminiStream
            self._text_size += len(text.encode("utf-8"))
            if self._text_size > MAX_TEXT_BYTES:
                raise InvalidGeminiStream
            self._output_steps[index].append(text)
        return None
