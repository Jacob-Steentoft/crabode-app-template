#!/usr/bin/env bash
# Installs the app under a real Supervisor, in Home Assistant's own app devcontainer, with its TCP token
# switched off, and checks its log: dry run first, then live, then a stop. Needs Docker that can run
# privileged containers.
set -euo pipefail

devcontainer=ghcr.io/home-assistant/devcontainer:6-apps@sha256:9c08de75a4d91938dab76d44846a2d297d4ce92bf80024ff15a4f6dff766855e
container=crabode-supervisor-test
slug=local_$(sed -n 's/^slug: *//p' automations/config.yaml)
stop_timeout=$(sed -n 's/^timeout: *//p' automations/config.yaml)
stop_timeout=${stop_timeout:-10}

inside() { docker exec "$container" "$@"; }
ha() { inside docker exec hassio_cli ha "$@"; }
log() { ha apps logs "$slug" | sed 's/\x1b\[[0-9;]*m//g'; }
supervisor_api() {
  local token
  token=$(inside docker exec hassio_cli printenv SUPERVISOR_TOKEN)
  inside curl -fsS -X POST -H "Authorization: Bearer $token" -H "Content-Type: application/json" \
    --data "$2" "http://172.30.32.2$1"
}

wait_for() {
  local what=$1 seconds=$2
  shift 2
  local deadline=$((SECONDS + seconds))
  until "$@" >/dev/null 2>&1; do
    if ((SECONDS > deadline)); then
      echo "::error::$what: not ready within ${seconds}s"
      return 1
    fi
    sleep 5
  done
  echo "$what: ready after ${SECONDS}s"
}

expect() {
  local text=$1 lines=$2
  if ! grep -qF -- "$text" <<<"$lines"; then
    echo "::error::the app's log lacks: $text"
    return 1
  fi
  echo "found: $text"
}

refuse() {
  local text=$1 lines=$2
  if grep -qF -- "$text" <<<"$lines"; then
    echo "::error::the app's log has: $text"
    return 1
  fi
}

report() {
  echo "::group::The app's log"; log || true; echo "::endgroup::"
  echo "::group::The Supervisor's log"; ha supervisor logs --lines 200 || true; echo "::endgroup::"
  echo "::group::Home Assistant's log"; ha core logs --lines 200 || true; echo "::endgroup::"
}

core_runs() { ha core info --raw-json | jq -e '.data.version | startswith("20")' && ha core stats; }
started() { ha apps info "$1" --raw-json | jq -e '.data.state == "started"'; }
installed() { ha apps info "$1" --raw-json | jq -e '.data.version != null'; }
last_run() { log | awk '/connecting through the Supervisor/ { run = "" } { run = run $0 "\n" } END { printf "%s", run }'; }
runs_live() { last_run | grep -qF "dry_run_automations=[]"; }
log_has() { log | grep -qF -- "$1"; }

work=$(mktemp -d)
tar --exclude=target -cf - repository.yaml automations | tar -xf - -C "$work"
sed -i '/^image:/d' "$work/automations/config.yaml"
echo "supervisor_api_tcp: false" >>"$work/automations/config.yaml"

docker run -d --name "$container" --privileged \
  -e SUPERVISOR_CHANNEL=stable \
  -v "$work:/mnt/supervisor/apps/local/app-under-test" \
  -v crabode-test-docker:/var/lib/docker \
  -v crabode-test-containerd:/var/lib/containerd \
  -v crabode-test-supervisor:/mnt/supervisor \
  --tmpfs /tmp \
  "$devcontainer" >/dev/null
trap 'report' ERR

wait_for "Docker in the devcontainer" 300 inside docker info
inside bash -c 'nohup supervisor_run >/var/log/supervisor_run.log 2>&1 &'
wait_for "the Supervisor" 900 ha supervisor info
wait_for "Home Assistant" 1800 core_runs
ha core info --raw-json | jq -r '"Home Assistant " + .data.version'

ha apps install core_mosquitto
ha apps start core_mosquitto
wait_for "the Mosquitto broker app" 300 started core_mosquitto

ha store reload
ha apps install "$slug" || wait_for "the app's build" 1800 installed "$slug"
ha apps start "$slug"
wait_for "the app's first start" 300 log_has "dry run: service call not sent"
sleep 5
dry=$(log)
expect "connecting through the Supervisor" "$dry"
expect 'source="SUPERVISOR_SOCKET"' "$dry"
expect 'source="the Supervisor"' "$dry"
expect "connected to the MQTT broker" "$dry"
expect "generation started" "$dry"
expect 'domain="persistent_notification"' "$dry"
expect "dry run: MQTT message not published" "$dry"
refuse "automation failed" "$dry"
refuse "not in the time zone database" "$dry"

supervisor_api "/addons/$slug/options" '{"options": {"live_automations": ["started", "hello_button"]}}'
ha apps restart "$slug"
wait_for "the app's live start" 300 runs_live
sleep 10
live=$(last_run)
expect "connected to the MQTT broker" "$live"
expect 'automation=started' "$live"
expect "automation finished" "$live"
refuse "dry run:" "$live"
refuse "automation failed" "$live"

begin=$SECONDS
ha apps stop "$slug"
took=$((SECONDS - begin))
stopped=$(log)
expect 'signal="SIGTERM"' "$stopped"
expect "generation ended: shutting down" "$stopped"
if ((took >= stop_timeout)); then
  echo "::error::the stop took ${took}s, the app's timeout is ${stop_timeout}s"
  report
  exit 1
fi
echo "stopped in ${took}s"
if ha supervisor logs | grep -qF "App $slug called the Supervisor API over TCP"; then
  echo "::error::the Supervisor says the app called its API over TCP"
  report
  exit 1
fi
report
