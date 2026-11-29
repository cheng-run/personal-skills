"""通用测试夹具：禁真网络、隔离本机环境变量。

两条都是 autouse ——不写就等于没有，因为「忘了用」的用例永远是多数。

源自 MiniMax-H3-prompt/tests/conftest.py，去掉项目专属部分后保留这两条。
"""
from __future__ import annotations

import ipaddress
import os
import socket

import pytest


@pytest.fixture(autouse=True)
def no_real_network(request, monkeypatch):
    """默认禁止用例真实建连；确需联网的用例标 @pytest.mark.allow_network。

    为什么必须有（2026-10-31 实测）：忘了桩掉的用例会真的出网，既烧钱又拖慢
    全量；更糟的是「守卫不咬人时，依赖它的用例不会变红」，问题被静默藏住。

    只拦真正建连这一层（connect / create_connection / connect_ex），造文件、
    起子进程都不受影响。回环地址放行：Starlette 的 TestClient 会在 127.0.0.1
    开真实 socket，若连回环也拦，每个用例都得标 allow_network，反而把外部
    保护一起关掉——最该拦的地方不拦。
    """
    if request.node.get_closest_marker("allow_network") is not None:
        return

    def _is_loopback(address: object) -> bool:
        host = address[0] if isinstance(address, tuple) and address else address
        if not isinstance(host, str) or not host:
            return False
        try:
            return ipaddress.ip_address(host).is_loopback
        except ValueError:
            return host == "localhost"

    real_connect = socket.socket.connect
    real_create_connection = socket.create_connection
    real_connect_ex = socket.socket.connect_ex

    def _guarded_connect(self, address):
        if _is_loopback(address):
            return real_connect(self, address)
        raise RuntimeError(
            f"测试试图连非回环地址 {address!r}；若确实需要，标 @pytest.mark.allow_network。"
        )

    def _guarded_create_connection(address, *args, **kwargs):
        if _is_loopback(address):
            return real_create_connection(address, *args, **kwargs)
        raise RuntimeError(
            f"测试试图连非回环地址 {address!r}；若确实需要，标 @pytest.mark.allow_network。"
        )

    def _guarded_connect_ex(self, address):
        if _is_loopback(address):
            return real_connect_ex(self, address)
        raise RuntimeError(
            f"测试试图连非回环地址 {address!r}；若确实需要，标 @pytest.mark.allow_network。"
        )

    monkeypatch.setattr(socket.socket, "connect", _guarded_connect)
    monkeypatch.setattr(socket, "create_connection", _guarded_create_connection)
    monkeypatch.setattr(socket.socket, "connect_ex", _guarded_connect_ex)


@pytest.fixture(autouse=True)
def isolate_host_env():
    """默认把本机 .env 里的密钥类变量从测试进程里摘掉，用完还原。

    为什么（2026-11-12 实测）：原先只有显式开关才隔离，于是同一个用例在本机
    .env 有 key 时绿、在干净检出红——方向正好反了。现在默认隔离，有真实需求
    时用 TEST_USE_ENV=1 显式放行。

    不碰用户的 .env 文件本身，只影响本进程。隔离开后留一个可观察标记
    TEST_ENV_ISOLATED：干净检出里本来就没有 key，「解析不到 key」在那台机器上
    永远为真，fixture 被改坏也发现不了。
    """
    allowed = os.getenv("TEST_USE_ENV", "").strip().lower() in {"1", "true", "yes"}
    if allowed:
        yield
        return

    suffixes = ("_API_KEY", "_AUTH_TOKEN", "_BASE_URL", "_MODEL", "_MODEL_NAME")
    saved = {
        name: os.environ.pop(name)
        for name in list(os.environ)
        if name.endswith(suffixes) or name == "LLM_PROVIDER"
    }
    os.environ["TEST_ENV_ISOLATED"] = "1"
    try:
        yield
    finally:
        os.environ.pop("TEST_ENV_ISOLATED", None)
        os.environ.update(saved)
