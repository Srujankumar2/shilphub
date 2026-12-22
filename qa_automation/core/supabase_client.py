"""Reusable Supabase Auth / REST / RPC / Storage / Edge Function QA client.

- Uses ONLY publishable keys and authenticated user JWTs.
- Supports transient network retries while preserving first-attempt status.
- Enforces staging-only mutation guards via QAEnvironment.
"""

from __future__ import annotations

import time
from typing import Any

import httpx

from qa_automation.config.settings import QAEnvironment


class SupabaseQAClient:
    """Thin, sanitized HTTPX wrapper around a Supabase project."""

    def __init__(self, env: QAEnvironment, timeout: float = 20.0) -> None:
        self.env = env
        self.timeout = timeout
        self._tokens: dict[str, dict[str, Any]] = {}
        self._http = httpx.Client(timeout=timeout, follow_redirects=False)

    def close(self) -> None:
        self._http.close()

    def __enter__(self) -> SupabaseQAClient:
        return self

    def __exit__(self, *args: object) -> None:
        self.close()

    def _base_headers(self, token: str | None = None) -> dict[str, str]:
        headers = {
            "apikey": self.env.publishable_key,
            "Content-Type": "application/json",
            "User-Agent": "ShilpHub-QA-Automation/1.0",
        }
        if token:
            headers["Authorization"] = f"Bearer {token}"
        return headers

    def _request_with_retry(
        self,
        method: str,
        url: str,
        *,
        headers: dict[str, str],
        params: dict[str, Any] | None = None,
        json_body: Any = None,
        content: bytes | None = None,
        retries: int = 1,
    ) -> httpx.Response:
        last_exc: Exception | None = None
        for attempt in range(retries + 1):
            try:
                return self._http.request(
                    method,
                    url,
                    headers=headers,
                    params=params,
                    json=json_body,
                    content=content,
                )
            except (httpx.ConnectError, httpx.ReadTimeout) as exc:
                last_exc = exc
                if attempt < retries:
                    time.sleep(0.6)
        assert last_exc is not None
        raise last_exc

    def login(self, role_key: str) -> dict[str, Any]:
        """Authenticate a configured staging test account and cache its session."""
        if role_key in self._tokens:
            return self._tokens[role_key]
        cred = self.env.accounts.get(role_key)
        if not cred:
            raise KeyError(f"Test account '{role_key}' not configured for env '{self.env.mode}'.")
        resp = self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/auth/v1/token?grant_type=password",
            headers=self._base_headers(),
            json_body={"email": cred.email, "password": cred.password},
        )
        if resp.status_code != 200:
            raise RuntimeError(
                f"Login failed for role '{role_key}': HTTP {resp.status_code}"
            )
        data = resp.json()
        self._tokens[role_key] = data
        return data

    def login_raw(self, email: str, password: str) -> httpx.Response:
        """Send a raw password login request (for negative/boundary auth tests)."""
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/auth/v1/token?grant_type=password",
            headers=self._base_headers(),
            json_body={"email": email, "password": password},
            retries=0,
        )

    def refresh_token(self, refresh_tok: str) -> httpx.Response:
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/auth/v1/token?grant_type=refresh_token",
            headers=self._base_headers(),
            json_body={"refresh_token": refresh_tok},
            retries=0,
        )

    def token_for(self, role_key: str) -> str:
        return str(self.login(role_key)["access_token"])

    def user_id_for(self, role_key: str) -> str:
        return str(self.login(role_key)["user"]["id"])

    def rest_get(
        self,
        table: str,
        *,
        token: str | None = None,
        params: dict[str, Any] | None = None,
    ) -> httpx.Response:
        return self._request_with_retry(
            "GET",
            f"{self.env.supabase_url}/rest/v1/{table}",
            headers=self._base_headers(token),
            params=params,
        )

    def rest_post(
        self,
        table: str,
        payload: dict[str, Any],
        *,
        token: str | None = None,
        prefer: str = "return=minimal",
    ) -> httpx.Response:
        self.env.assert_mutation_allowed(f"POST /rest/v1/{table}")
        headers = self._base_headers(token)
        headers["Prefer"] = prefer
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/rest/v1/{table}",
            headers=headers,
            json_body=payload,
            retries=0,
        )

    def rpc(
        self,
        fn_name: str,
        payload: dict[str, Any] | None = None,
        *,
        token: str | None = None,
        allow_in_readonly: bool = False,
    ) -> httpx.Response:
        if not allow_in_readonly:
            self.env.assert_mutation_allowed(f"RPC {fn_name}")
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/rest/v1/rpc/{fn_name}",
            headers=self._base_headers(token),
            json_body=payload or {},
            retries=0,
        )

    def edge_function(
        self,
        name: str,
        payload: dict[str, Any],
        *,
        token: str | None = None,
    ) -> httpx.Response:
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/functions/v1/{name}",
            headers=self._base_headers(token),
            json_body=payload,
            retries=0,
        )

    def storage_list(self, bucket: str, prefix: str = "", *, token: str | None = None) -> httpx.Response:
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/storage/v1/object/list/{bucket}",
            headers=self._base_headers(token),
            json_body={"prefix": prefix, "limit": 20},
            retries=0,
        )

    def storage_upload(
        self,
        bucket: str,
        object_path: str,
        data: bytes,
        content_type: str,
        *,
        token: str | None = None,
    ) -> httpx.Response:
        self.env.assert_mutation_allowed(f"STORAGE UPLOAD {bucket}/{object_path}")
        headers = {
            "apikey": self.env.publishable_key,
            "Content-Type": content_type,
            "User-Agent": "ShilpHub-QA-Automation/1.0",
        }
        if token:
            headers["Authorization"] = f"Bearer {token}"
        return self._request_with_retry(
            "POST",
            f"{self.env.supabase_url}/storage/v1/object/{bucket}/{object_path}",
            headers=headers,
            content=data,
            retries=0,
        )

    def storage_delete(self, bucket: str, object_path: str, *, token: str | None = None) -> httpx.Response:
        self.env.assert_mutation_allowed(f"STORAGE DELETE {bucket}/{object_path}")
        headers = self._base_headers(token)
        return self._request_with_retry(
            "DELETE",
            f"{self.env.supabase_url}/storage/v1/object/{bucket}/{object_path}",
            headers=headers,
            retries=0,
        )
