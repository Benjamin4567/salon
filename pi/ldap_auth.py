#!/usr/bin/env python3
"""Auth Active Directory pour le portail Salon (ldapsearch).

Entrée JSON stdin : {"username":"...","password":"..."}
Sortie JSON stdout : {"ok":true,"role":"admin"|"viewer","username":"...","displayName":"..."}
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile


def _env(key: str, default: str = "") -> str:
    return (os.environ.get(key) or default).strip()


LDAP_URL = _env("LDAP_URL", "ldaps://192.168.0.34:636")
LDAP_DOMAIN = _env("LDAP_DOMAIN", "sora.local")
LDAP_BASE_DN = _env("LDAP_BASE_DN", "DC=sora,DC=local")
LDAP_ADMIN_GROUP = _env("LDAP_ADMIN_GROUP", "Domain Admins")
LDAP_ACCESS_GROUP = _env("LDAP_ACCESS_GROUP", "salon")  # obligatoire pour se connecter
LDAP_USER_FILTER = _env(
    "LDAP_USER_FILTER",
    "(&(objectCategory=person)(objectClass=user)(sAMAccountName={username}))",
)
# Membership récursive (groupes imbriqués)
LDAP_MATCHING_RULE = "1.2.840.113556.1.4.1941"


def normalize_username(username: str) -> str:
    username = (username or "").strip()
    if not username:
        return ""
    if "\\" in username:
        username = username.split("\\")[-1]
    if "@" in username:
        username = username.split("@", 1)[0]
    return username.strip().lower()


def ldap_escape(value: str) -> str:
    """Échappe les caractères spéciaux des filtres LDAP."""
    out = []
    for ch in value:
        if ch == "\\":
            out.append("\\5c")
        elif ch == "*":
            out.append("\\2a")
        elif ch == "(":
            out.append("\\28")
        elif ch == ")":
            out.append("\\29")
        elif ch == "\x00":
            out.append("\\00")
        else:
            out.append(ch)
    return "".join(out)


def group_dn(group_name: str) -> str | None:
    group_name = (group_name or "").strip()
    if not group_name:
        return None
    if group_name.upper().startswith("CN="):
        return group_name
    builtin = {
        "administrators",
        "users",
        "guests",
        "account operators",
        "server operators",
        "print operators",
        "backup operators",
        "replicator",
        "remote desktop users",
        "network configuration operators",
        "performance monitor users",
        "performance log users",
        "distributed com users",
        "iis_iusrs",
        "cryptographic operators",
        "event log readers",
        "certificate service dcom access",
    }
    container = "CN=Builtin" if group_name.lower() in builtin else "CN=Users"
    return f"CN={group_name},{container},{LDAP_BASE_DN}"


def ldapsearch(bind_dn: str, password: str, search_filter: str, attrs: list[str]) -> tuple[int, str, str]:
    # Mot de passe via fichier (-y) pour ne pas apparaître dans `ps`.
    pass_path = ""
    try:
        fd, pass_path = tempfile.mkstemp(prefix="salon-ldap-", text=True)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(password)
        try:
            os.chmod(pass_path, 0o600)
        except OSError:
            pass
        cmd = [
            "ldapsearch",
            "-x",
            "-LLL",
            "-o",
            "ldif-wrap=no",
            "-H",
            LDAP_URL,
            "-D",
            bind_dn,
            "-y",
            pass_path,
            "-b",
            LDAP_BASE_DN,
            search_filter,
            *attrs,
        ]
        env = os.environ.copy()
        # Cert Synology souvent auto-signé sur le LAN.
        env.setdefault("LDAPTLS_REQCERT", "never")
        try:
            proc = subprocess.run(
                cmd,
                capture_output=True,
                text=True,
                env=env,
                timeout=12,
                check=False,
            )
        except subprocess.TimeoutExpired:
            return 124, "", "timeout"
        except FileNotFoundError:
            return 127, "", "ldapsearch missing"
        return proc.returncode, proc.stdout or "", proc.stderr or ""
    finally:
        if pass_path:
            try:
                os.unlink(pass_path)
            except OSError:
                pass


def parse_attr(ldif: str, name: str) -> str:
    pattern = re.compile(rf"(?im)^{re.escape(name)}:\s*(.+)$")
    match = pattern.search(ldif or "")
    return (match.group(1).strip() if match else "")


def in_group(upn: str, password: str, username: str, group_name: str) -> bool:
    dn = group_dn(group_name)
    if not dn:
        return False
    safe_user = ldap_escape(username)
    filt = (
        f"(&(objectCategory=person)(objectClass=user)"
        f"(sAMAccountName={safe_user})"
        f"(memberOf:{LDAP_MATCHING_RULE}:={dn}))"
    )
    code, out, _ = ldapsearch(upn, password, filt, ["dn"])
    return code == 0 and "dn:" in out.lower()


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        print(json.dumps({"ok": False, "error": "invalid_json"}))
        return 1

    username = normalize_username(str(payload.get("username") or ""))
    password = str(payload.get("password") or "")
    if not username or not password:
        print(json.dumps({"ok": False, "error": "missing_credentials"}))
        return 1

    upn = f"{username}@{LDAP_DOMAIN}"
    safe_user = ldap_escape(username)
    try:
        user_filter = LDAP_USER_FILTER.format(username=safe_user)
    except (KeyError, ValueError):
        user_filter = (
            f"(&(objectCategory=person)(objectClass=user)"
            f"(sAMAccountName={safe_user}))"
        )
    code, out, err = ldapsearch(
        upn,
        password,
        user_filter,
        ["dn", "displayName", "cn", "mail", "sAMAccountName"],
    )
    if code != 0 or "dn:" not in out.lower():
        print(
            json.dumps(
                {
                    "ok": False,
                    "error": "auth_failed",
                }
            )
        )
        return 2

    if LDAP_ACCESS_GROUP and not in_group(upn, password, username, LDAP_ACCESS_GROUP):
        print(
            json.dumps(
                {
                    "ok": False,
                    "error": "not_in_access_group",
                    "group": LDAP_ACCESS_GROUP,
                }
            )
        )
        return 3

    is_admin = bool(LDAP_ADMIN_GROUP) and in_group(
        upn, password, username, LDAP_ADMIN_GROUP
    )
    display = parse_attr(out, "displayName") or parse_attr(out, "cn") or username

    print(
        json.dumps(
            {
                "ok": True,
                "role": "admin" if is_admin else "viewer",
                "username": username,
                "displayName": display,
                "source": "ad",
            }
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
