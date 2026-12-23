#!/bin/sh
set -eu

OMC="${OMC:-$HOME/canon/omega-mv/seed/out/omc}"
SHA256_OM="${SHA256_OM:-$HOME/canon/omega-mv/seed/ng/sha256.om}"
mkdir -p bin

echo "[omega-fleet] compiling bin/fleetd (v2 Sovereign Droid Mesh) with $OMC"
{
  printf 'om2\n'
  cat "$SHA256_OM" \
      backend/state.om backend/mesh_state.om backend/buf.om backend/guardrails.om backend/exec.om \
      backend/bazinga_bridge.om backend/gitlab_bridge.om backend/manager_droid.om \
      backend/worktree.om backend/llm_client.om backend/layout.om \
      backend/store.om backend/cron.om backend/droid.om backend/rsi_cycle.om backend/mrmoe_cascade.om backend/droid_ops.om backend/landing.om \
      backend/mesh_crypto.om backend/mesh_core.om backend/mesh_http.om \
      backend/http.om backend/main.om
} | "$OMC" > bin/fleetd.tmp
chmod +x bin/fleetd.tmp
mv -f bin/fleetd.tmp bin/fleetd

echo "[omega-fleet] compiling bin/fleet-gate (v1+v2 mesh gate) with $OMC"
{
  printf 'om2\n'
  cat "$SHA256_OM" \
      backend/state.om backend/mesh_state.om backend/buf.om backend/guardrails.om backend/exec.om \
      backend/bazinga_bridge.om backend/gitlab_bridge.om backend/manager_droid.om \
      backend/worktree.om backend/llm_client.om backend/layout.om \
      backend/store.om backend/cron.om backend/droid.om backend/rsi_cycle.om backend/mrmoe_cascade.om backend/droid_ops.om backend/landing.om \
      backend/mesh_crypto.om backend/mesh_core.om \
      tests/fleet-gate.om
} | "$OMC" > bin/fleet-gate.tmp
chmod +x bin/fleet-gate.tmp
mv -f bin/fleet-gate.tmp bin/fleet-gate

echo "[omega-fleet] compiling bin/landing-gate (read-only intake) with $OMC"
{
  printf 'om2\n'
  cat "$SHA256_OM" \
      backend/state.om backend/mesh_state.om backend/buf.om backend/guardrails.om backend/exec.om \
      backend/bazinga_bridge.om backend/gitlab_bridge.om backend/manager_droid.om \
      backend/worktree.om backend/llm_client.om backend/layout.om \
      backend/store.om backend/cron.om backend/droid.om backend/rsi_cycle.om backend/mrmoe_cascade.om backend/droid_ops.om backend/landing.om \
      backend/mesh_crypto.om backend/mesh_core.om \
      tests/landing-gate.om
} | "$OMC" > bin/landing-gate.tmp
chmod +x bin/landing-gate.tmp
mv -f bin/landing-gate.tmp bin/landing-gate


echo "[omega-fleet] compiling bin/gitlab-gate (AEGIS-4 <-> GitLab bridge gate) with $OMC"
{
  printf 'om2\n'
  cat "$SHA256_OM" \
      backend/state.om backend/mesh_state.om backend/buf.om backend/guardrails.om backend/exec.om \
      backend/bazinga_bridge.om backend/gitlab_bridge.om backend/manager_droid.om \
      backend/worktree.om backend/llm_client.om backend/layout.om \
      backend/store.om backend/cron.om backend/droid.om backend/rsi_cycle.om backend/mrmoe_cascade.om backend/droid_ops.om backend/landing.om \
      backend/mesh_crypto.om backend/mesh_core.om \
      tests/gitlab-gate.om
} | "$OMC" > bin/gitlab-gate.tmp
chmod +x bin/gitlab-gate.tmp
mv -f bin/gitlab-gate.tmp bin/gitlab-gate

echo "[omega-fleet] compiling bin/mesh-bench with $OMC"
{
  printf 'om2\n'
  cat "$SHA256_OM" \
      backend/state.om backend/mesh_state.om backend/buf.om backend/guardrails.om backend/exec.om \
      backend/bazinga_bridge.om backend/gitlab_bridge.om backend/manager_droid.om \
      backend/worktree.om backend/llm_client.om backend/layout.om \
      backend/store.om backend/cron.om backend/droid.om backend/rsi_cycle.om backend/mrmoe_cascade.om backend/droid_ops.om backend/landing.om \
      backend/mesh_crypto.om backend/mesh_core.om \
      tests/mesh-bench.om
} | "$OMC" > bin/mesh-bench.tmp
chmod +x bin/mesh-bench.tmp
mv -f bin/mesh-bench.tmp bin/mesh-bench

echo "[omega-fleet] compiling bin/mock-llm with $OMC"
{
  printf 'om2\n'
  cat tests/mock_llm.om
} | "$OMC" > bin/mock-llm.tmp
chmod +x bin/mock-llm.tmp
mv -f bin/mock-llm.tmp bin/mock-llm

echo "[omega-fleet] compiling Wave 5 pure-.om bridges with $OMC"
{ printf 'om2\n'; cat bridges/omegese_wire.om; } | "$OMC" > bin/omegese-wire.tmp
chmod +x bin/omegese-wire.tmp
mv -f bin/omegese-wire.tmp bin/omegese-wire

{ printf 'om2\n'; cat bridges/signal_bridge.om; } | "$OMC" > bin/signal-bridge.tmp
chmod +x bin/signal-bridge.tmp
mv -f bin/signal-bridge.tmp bin/signal-bridge

{ printf 'om2\n'; cat bridges/telegram_bridge.om; } | "$OMC" > bin/telegram-bridge.tmp
chmod +x bin/telegram-bridge.tmp
mv -f bin/telegram-bridge.tmp bin/telegram-bridge

"$OMC" < bridges/omega_trace.om > bin/omega-trace.tmp
chmod +x bin/omega-trace.tmp
mv -f bin/omega-trace.tmp bin/omega-trace

ls -lh bin/fleetd bin/fleet-gate bin/mesh-bench bin/mock-llm bin/omegese-wire bin/signal-bridge bin/telegram-bridge bin/omega-trace

echo "[omega-fleet] compiling bin/manager-gate (Manager/Status Droid gate) with $OMC"
{
  printf 'om2\n'
  cat "$SHA256_OM" \
      backend/state.om backend/mesh_state.om backend/buf.om backend/guardrails.om backend/exec.om \
      backend/bazinga_bridge.om backend/gitlab_bridge.om backend/manager_droid.om \
      backend/worktree.om backend/llm_client.om backend/layout.om \
      backend/store.om backend/cron.om backend/droid.om backend/rsi_cycle.om backend/mrmoe_cascade.om backend/droid_ops.om backend/landing.om \
      backend/mesh_crypto.om backend/mesh_core.om \
      tests/manager-gate.om
} | "$OMC" > bin/manager-gate.tmp
chmod +x bin/manager-gate.tmp
mv -f bin/manager-gate.tmp bin/manager-gate

echo "[omega-fleet] compiling bin/studio-tools-server (Pure OM-2 Studio Tools Server) with $OMC"
{
  printf 'om2\n'
  cat backend/studio_tools_core.om backend/studio_tools_main.om
} | "$OMC" > bin/studio-tools-server.tmp
chmod +x bin/studio-tools-server.tmp
mv -f bin/studio-tools-server.tmp bin/studio-tools-server

echo "[omega-fleet] compiling bin/studio-tools-gate (Studio Tools Server gate) with $OMC"
{
  printf 'om2\n'
  cat backend/studio_tools_core.om tests/studio-tools-gate.om
} | "$OMC" > bin/studio-tools-gate.tmp
chmod +x bin/studio-tools-gate.tmp
mv -f bin/studio-tools-gate.tmp bin/studio-tools-gate
