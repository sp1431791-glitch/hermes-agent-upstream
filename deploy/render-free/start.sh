#!/bin/sh
# मौजूदा image ENTRYPOINT को ही रहने दें। main-wrapper यह script UID 10000 पर चलाता है।
set -eu
fail() { printf '%s\n' "तैयारी अधूरी: $1" >&2; exit 1; }
[ "${HERMES_HOME:-}" = /opt/data ] || fail 'HERMES_HOME /opt/data होना चाहिए'
[ "${PORT:-}" = 10000 ] || fail 'इस template में PORT 10000 होना चाहिए'
[ "${HERMES_DASHBOARD:-0}" = 0 ] || fail 'अलग dashboard process बंद रखें'
[ "${HERMES_GATEWAY_NO_SUPERVISE:-}" = 1 ] || fail 'gateway foreground mode आवश्यक है'
[ -z "${HERMES_GATEWAY_BOOTSTRAP_STATE:-}" ] || fail 'अलग supervised gateway bootstrap बंद रखें'
[ "${HERMES_CONFIG_BACKEND:-file}" = file ] || fail 'यह template file config backend के लिए है'
[ "${HERMES_DISABLE_LAZY_INSTALLS:-}" = 1 ] || fail 'default plugin downloads बंद रखने के लिए HERMES_DISABLE_LAZY_INSTALLS=1 आवश्यक है'
[ "${GATEWAY_ALLOW_ALL_USERS:-false}" = false ] || fail 'global allow-all बंद रखें'
[ "${TELEGRAM_ALLOW_ALL_USERS:-false}" = false ] || fail 'Telegram allow-all बंद रखें'
[ -z "${TELEGRAM_WEBHOOK_URL:-}" ] || fail 'इस template में केवल long polling है'
[ -z "${TELEGRAM_GROUP_ALLOWED_USERS:-}${TELEGRAM_GROUP_ALLOWED_CHATS:-}" ] || fail 'इस template में group access बंद रखें'
[ -z "${TELEGRAM_ALLOWED_CHATS:-}" ] || fail 'template के group hard-gate को env से override न करें'
[ "${TELEGRAM_GUEST_MODE:-false}" = false ] || fail 'Telegram guest access बंद रखें'
[ "${TELEGRAM_OBSERVE_UNMENTIONED_GROUP_MESSAGES:-false}" = false ] || fail 'group observation बंद रखें'
[ -n "${OPENROUTER_API_KEY:-}" ] || fail 'OPENROUTER_API_KEY आवश्यक है'
[ -n "${TELEGRAM_BOT_TOKEN:-}" ] || fail 'TELEGRAM_BOT_TOKEN आवश्यक है'
[ -n "${TELEGRAM_ALLOWED_USERS:-}" ] || fail 'निजी Telegram user IDs आवश्यक हैं'
[ -n "${HERMES_DASHBOARD_BASIC_AUTH_USERNAME:-}" ] || fail 'Webapp username आवश्यक है'
[ -n "${HERMES_DASHBOARD_BASIC_AUTH_PASSWORD_HASH:-}" ] || fail 'Webapp password hash आवश्यक है'
[ -n "${HERMES_DASHBOARD_BASIC_AUTH_SECRET:-}" ] || fail 'signing secret आवश्यक है'
[ "${#HERMES_DASHBOARD_BASIC_AUTH_SECRET}" -ge 43 ] || fail 'कम-से-कम 32 random bytes का signing secret आवश्यक है'
[ -z "${HERMES_RENDER_TRUSTED_PROXIES:-}" ] || fail 'loopback proxy mode में external trusted proxies unset रखें'
# URL/allowlist जाँच कभी secrets या उनकी values print नहीं करती।
/opt/hermes/.venv/bin/python - <<'PY'
import os, re
from urllib.parse import urlsplit
u = urlsplit(os.environ.get('RENDER_EXTERNAL_URL', ''))
if (u.scheme != 'https' or not u.hostname or u.username or u.password
        or u.query or u.fragment or u.path not in ('', '/')
        or not u.hostname.endswith('.onrender.com')
        or not re.fullmatch(r'[a-z0-9-]+\.onrender\.com', u.hostname)):
    raise SystemExit('RENDER_EXTERNAL_URL का HTTPS onrender.com origin आवश्यक है')
if not re.fullmatch(r'[1-9][0-9]*(,[1-9][0-9]*)*', os.environ['TELEGRAM_ALLOWED_USERS']):
    raise SystemExit('TELEGRAM_ALLOWED_USERS में केवल comma-separated numeric IDs रखें')
PY
umask 077
mkdir -p "$HERMES_HOME"
[ ! -L "$HERMES_HOME/config.yaml" ] || fail 'config.yaml symlink स्वीकार नहीं है'
/opt/hermes/.venv/bin/python - <<'PYCONFIG'
import os
from pathlib import Path
from ruamel.yaml import YAML
from hermes_cli.config import atomic_config_replace
config = YAML().load(Path('/opt/hermes/deploy/render-free/config.yaml.template'))
# This bootstrap intentionally replaces the complete ephemeral trial configuration.
atomic_config_replace(Path(os.environ['HERMES_HOME']) / 'config.yaml', config)
PYCONFIG
exec /opt/hermes/.venv/bin/python /opt/hermes/deploy/render-free/supervise.py
