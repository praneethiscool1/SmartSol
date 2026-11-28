import asyncio
from email.message import Message
from types import SimpleNamespace

import pytest

from backend.app.services.worker_protection import InvalidRequestBody, read_bounded_body
from backend.app.services.gemini_worker import MAX_REQUEST_BYTES


class Chunk:
    def __init__(self, body):
        self.body = body
        self.byteLength = len(body)
        self.copied = False

    def to_bytes(self):
        self.copied = True
        return self.body


class BodyStream:
    def __init__(self, *chunks):
        self.chunks = iter(chunks)
        self.reads = 0
        self.locked = False
        self.cancelled = False

    def getReader(self):
        self.locked = True
        return self

    async def read(self):
        self.reads += 1
        value = next(self.chunks, None)
        return SimpleNamespace(done=value is None, value=value)

    async def cancel(self):
        self.cancelled = True

    def releaseLock(self):
        self.locked = False


def request(stream, *lengths):
    headers = Message()
    for length in lengths:
        headers["Content-Length"] = length
    return SimpleNamespace(headers=headers, body=stream)


@pytest.mark.parametrize("size", [3, MAX_REQUEST_BYTES])
def test_bounded_body_accepts_valid_size(size):
    chunk = Chunk(b"x" * size)
    stream = BodyStream(chunk)
    assert asyncio.run(read_bounded_body(request(stream, str(size)))) == chunk.body
    assert chunk.copied
    assert not stream.cancelled
    assert not stream.locked


@pytest.mark.parametrize("lengths", [("bad",), ("-1",), ("4, 4",), ("4", "4")])
def test_invalid_length_rejected_without_reading(lengths):
    stream = BodyStream(Chunk(b"test"))
    with pytest.raises(InvalidRequestBody) as caught:
        asyncio.run(read_bounded_body(request(stream, *lengths)))
    assert caught.value.status == 400
    assert stream.reads == 0


def test_oversized_declared_length_rejected_without_reading():
    stream = BodyStream(Chunk(b"test"))
    with pytest.raises(InvalidRequestBody) as caught:
        asyncio.run(read_bounded_body(request(stream, str(MAX_REQUEST_BYTES + 1))))
    assert caught.value.status == 413
    assert stream.reads == 0


@pytest.mark.parametrize("lengths", [(), ("3",)])
def test_oversized_stream_stops_before_copying_the_overflow(lengths):
    first = Chunk(b"x" * MAX_REQUEST_BYTES)
    overflow = Chunk(b"x")
    stream = BodyStream(first, overflow, Chunk(b"unread"))
    with pytest.raises(InvalidRequestBody) as caught:
        asyncio.run(read_bounded_body(request(stream, *lengths)))
    assert caught.value.status == 413
    assert stream.reads == 2
    assert first.copied
    assert not overflow.copied
    assert stream.cancelled
    assert not stream.locked
