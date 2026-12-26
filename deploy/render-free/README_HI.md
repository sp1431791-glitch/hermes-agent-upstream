# Hermes X — सीमित Render Free trial

केवल नया अलग `Hermes-X-Free` बनाएँ। Root `render.yaml` का initial sync भी resource create/deploy करता है। Auto-deploy off रखें। **24/7 uptime, durable memory या successful Render deployment का दावा नहीं है।**

## Proxy और authentication

nginx `0.0.0.0:10000` पर HTTP लेता है; Hermes केवल `127.0.0.1:19120` पर bind होता है। यह recipe Render के TLS termination और HTTP-to-HTTPS redirect के पीछे है। nginx public hostname और HTTPS forwarding headers स्वयं सेट करता है; client के forwarded host/proto/prefix/IP headers को authoritative नहीं मानता। Hermes का proxy trust केवल loopback है। `HERMES_RENDER_TRUSTED_PROXIES` **unset** रखें।

`webapp.public_url` का external HTTPS origin loopback bind पर भी login gate सक्रिय करता है। Basic auth secrets के बिना helper startup रोकता है। `X-Forwarded-For` nginx का actual socket peer है, प्रमाणित browser IP नहीं; login rate limits ingress peers पर साझा हो सकती हैं। Canonical Host और relay headers forwarded requests को direct-local exemption से अलग रखते हैं। nginx access logs बंद हैं। एक process बंद हो तो supervisor दोनों बंद करता है।

## आवश्यक environment variables

नए Render service की **Environment** screen में values जोड़ें। वास्तविक secrets chat, Git, build args, URL या logs में न रखें। Hash के `$` characters literal रहने चाहिए। Root `.env.example` अपरिवर्तित है; nested `.env.example` केवल checklist है।

| Variable | Value/source |
|---|---|
| `PORT` | `10000` |
| `HERMES_HOME` | `/opt/data` — ephemeral |
| `HERMES_DASHBOARD` | `0` — अलग legacy process बंद |
| `HERMES_GATEWAY_NO_SUPERVISE` | `1` |
| `HERMES_DISABLE_LAZY_INSTALLS` | `1` — startup से पहले default downloads बंद |
| `GATEWAY_ALLOW_ALL_USERS` | `false` |
| `TELEGRAM_ALLOW_ALL_USERS` | `false` |
| `OPENROUTER_API_KEY` | केवल free inference; कोई paid credits/addon/fallback नहीं |
| `TELEGRAM_BOT_TOKEN` | BotFather token; दूसरे poller में वही token न चलाएँ |
| `TELEGRAM_ALLOWED_USERS` | numeric IDs, comma-separated, spaces/wildcard नहीं |
| `HERMES_DASHBOARD_BASIC_AUTH_USERNAME` | अपना login username |
| `HERMES_DASHBOARD_BASIC_AUTH_PASSWORD_HASH` | Hermes `plugins.dashboard_auth.basic.hash_password` का hash |
| `HERMES_DASHBOARD_BASIC_AUTH_SECRET` | CSPRNG से कम-से-कम 32 random bytes; password से अलग |
| `RENDER_EXTERNAL_URL` | Render स्वयं देता है; HTTPS `onrender.com` origin |

`HERMES_GATEWAY_BOOTSTRAP_STATE`, webhook/group overrides और external trusted proxies unset रखें। कोई Supabase/अन्य datastore नहीं है। Plaintext dashboard-password env विकल्प इस helper में इस्तेमाल नहीं होता।

## सीमित profile

केवल Basic auth/Telegram/OpenRouter plugin paths रखे हैं; अन्य bundled plugins explicitly disabled हैं। Default catalog downloads और auto-updates बंद हैं। Core memory tool, एक live/concurrent session और अधिकतम 8 turns हैं। Curator/checkpoints/compression/model fallback बंद हैं। Basic-auth plugin को 0.1 CPU पर register होने के लिए default 10 के स्थान पर 120 सेकंड मिलते हैं। Timeout पर auth gate बंद रहता है। Model `openrouter/free`, auxiliary free-only; real inference/availability अभी untested हैं।

Helper हर start पर template से पूरा `/opt/data/config.yaml` atomically replace करता है; dashboard config edits अगली start पर मिटेंगी। Fork/upstream बदलने पर plugin सूची और compatibility फिर review करें।

## स्थानीय प्रमाण — 26 दिसंबर 2026

Base `000940c75f140e73488325142ee5f79228212fe1`; cap 512 MiB, swap बंद, 0.1 CPU।

| परीक्षण | परिणाम |
|---|---|
| Default-plugin baseline | Health नहीं आया; लगभग 455 सेकंड में OOM, sampled peak 511.5 MiB। शुरुआती fixture में setup interpreter भी रुका था; यह production footprint नहीं है। |
| Downloads/optional plugins बंद | 15 मिनट में health नहीं; Basic-auth का 10-second plugin-load timeout समाप्त हुआ। Auth बंद नहीं की गई। |
| छोटा supervisor + 120-second plugin timeout | लगभग 225 सेकंड में health ready; `auth_required: true`। |
| Local login/API | गलत password और unauthorized API 401; सही login/API 200; cookies Secure/HttpOnly। |
| Actual gateway WebSocket | बिना auth reject; authenticated single-use ticket से upgrade पास। |
| Browser | Login form और Auth required state देखा। |
| Memory | Kernel peak cap के आसपास 512 MiB, reclaim हुआ; सफल run में इन tests तक OOM counters 0। एक post-auth sample: gateway RSS लगभग 464 MiB, supervisor 13 MiB, nginx कुल 10 MiB। बहुत कम headroom। |

Local diagnostic build में sandbox की पहले से trusted CA और Docker builder compatibility adjustments थे; **production Dockerfile में वे नहीं हैं**। Full image लगभग 8.24 GB uncompressed था। Production Dockerfile में केवल nginx-light package जोड़ा गया है। Actual Render build अभी untested है।

Telegram polling/reply, real inference, Render build/runtime/HTTPS login/cookies, restart-memory और sleep tests अभी untested हैं। Synthetic local credentials production में इस्तेमाल न करें। यह limited startup/auth result real Telegram/inference load की क्षमता का प्रमाण नहीं है।

## Free और खर्च की सीमाएँ

512 MB/0.1 CPU official Hermes Docker recommended minimum (1 GB/1 core) से नीचे है। 15 मिनट inactivity पर sleep, लगभग 1 मिनट platform cold start **और उसके बाद Hermes startup समय** लग सकता है; local startup अकेला लगभग 225 सेकंड था। Persistent disk नहीं मिलता। SQLite/memory/session/revocation files खो सकती हैं; stable signing secret के साथ ephemeral revocation loss का जोखिम रहता है।

750 Free instance-hours workspace में साझा हैं; build minutes/bandwidth अलग quotas हैं। Existing payment method होने पर supplementary usage bill हो सकती है। Blueprint validation account-level zero spend नहीं सिद्ध करता। Payment/paid plan/disk/worker/cron/datastore/upgrade की आवश्यकता हो तो रुकें; paid fallback न लें।

Sources: https://render.com/docs/web-services , https://render.com/docs/free , https://render.com/docs/compute-plans , https://api-docs.render.com/v1.0/openapi/render-public-api-1.json
