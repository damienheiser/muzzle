"""Tests for the JSON-RPC 2.0 protocol."""

import pytest

from mfwa.ipc.protocol import (
    ErrorCode,
    RPCError,
    RPCRequest,
    RPCResponse,
    parse_message,
)


class TestRPCRequest:
    def test_serialize(self) -> None:
        req = RPCRequest(method="proxy.status", id="abc")
        json_str = req.to_json()
        assert '"method":"proxy.status"' in json_str
        assert '"id":"abc"' in json_str
        assert '"jsonrpc":"2.0"' in json_str

    def test_serialize_with_params(self) -> None:
        req = RPCRequest(method="traffic.recent", params={"count": 50}, id="x")
        json_str = req.to_json()
        assert '"count":50' in json_str

    def test_notification_no_id(self) -> None:
        req = RPCRequest(method="traffic.entry", params={"host": "test.com"})
        json_str = req.to_json()
        assert '"id"' not in json_str

    def test_new_id(self) -> None:
        id1 = RPCRequest.new_id()
        id2 = RPCRequest.new_id()
        assert id1 != id2
        assert len(id1) == 8


class TestRPCResponse:
    def test_success(self) -> None:
        resp = RPCResponse.success("abc", {"status": "ok"})
        json_str = resp.to_json()
        assert '"result"' in json_str
        assert '"error"' not in json_str

    def test_error(self) -> None:
        resp = RPCResponse.fail("abc", -32601, "Method not found")
        json_str = resp.to_json()
        assert '"error"' in json_str
        assert '"result"' not in json_str
        assert "-32601" in json_str


class TestParseMessage:
    def test_parse_request(self) -> None:
        msg = parse_message('{"jsonrpc":"2.0","method":"proxy.status","id":"x"}')
        assert isinstance(msg, RPCRequest)
        assert msg.method == "proxy.status"
        assert msg.id == "x"

    def test_parse_notification(self) -> None:
        msg = parse_message('{"jsonrpc":"2.0","method":"traffic.entry","params":{"host":"a.com"}}')
        assert isinstance(msg, RPCRequest)
        assert msg.id is None

    def test_parse_response(self) -> None:
        msg = parse_message('{"jsonrpc":"2.0","id":"x","result":{"status":"ok"}}')
        assert isinstance(msg, RPCResponse)
        assert msg.result == {"status": "ok"}

    def test_parse_error_response(self) -> None:
        msg = parse_message(
            '{"jsonrpc":"2.0","id":"x","error":{"code":-32601,"message":"Not found"}}'
        )
        assert isinstance(msg, RPCResponse)
        assert msg.error is not None

    def test_invalid_json(self) -> None:
        with pytest.raises(RPCError) as exc_info:
            parse_message("not json")
        assert exc_info.value.code == ErrorCode.PARSE_ERROR

    def test_invalid_message(self) -> None:
        with pytest.raises(RPCError) as exc_info:
            parse_message('{"foo":"bar"}')
        assert exc_info.value.code == ErrorCode.INVALID_REQUEST
