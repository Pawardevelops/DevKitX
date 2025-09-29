#!/usr/bin/env bash
# macOS dev cleanup — one confirmation per section; if "y", deletes EVERYTHING in that section.
# Cleans: Docker (NO VOLUMES), Homebrew, Gradle/Android caches, Android SDK, VS Code caches,
# Xcode DerivedData/Archives, and general caches. Your code/personal files are NOT touched.
# Make executable:  chmod +x dev-clean.sh
# Run:               ./dev-clean.sh
set -euo pipefail

# -------- Colors --------
if [ -t 1 ]; then
  RED=$'\033[31m'; YELLOW=$'\033[33m'; GREEN=$'\033[32m'
  CYAN=$'\033[36m'; BLUE=$'\033[34m'; MAGENTA=$'\033[35m'
  BOLD=$'\033[1m'; RESET=$'\033[0m'
else
  RED=""; YELLOW=""; GREEN=""; CYAN=""; BLUE=""; MAGENTA=""; BOLD=""; RESET=""
fi

title()  { printf "%s%s%s\n"   "${CYAN}${BOLD}" "$*" "${RESET}"; }
info()   { printf "%s%s%s\n"   "${BLUE}"        "$*" "${RESET}"; }
warn()   { printf "%s%s%s\n"   "${YELLOW}"      "$*" "${RESET}"; }
ok()     { printf "%s%s%s\n"   "${GREEN}"       "$*" "${RESET}"; }
danger() { printf "%s%s%s\n"   "${RED}${BOLD}"  "$*" "${RESET}"; }
ask()    { read -r -p "$(printf "%s%s%s" "${MAGENTA}${BOLD}" "$1 [y/N] " "${RESET}")" ans; [[ $ans =~ ^[Yy]$ ]]; }
size()   { du -sh "$1" 2>/dev/null || true; }

# -------- Banner --------
title  "==================== WARNING ===================="
danger "This tool performs DESTRUCTIVE CLEANUPS by section."
info   "If you answer 'y' to a section, it deletes EVERYTHING in that section (within scope)."
warn   "- Docker: removes unused images/containers/networks and build cache.  👉 VOLUMES: NOT deleted."
warn   "- Homebrew: old versions, orphans, and cache."
warn   "- Gradle/Android build caches."
warn   "- Android SDK: ALL emulator system-images, old build-tools (keeps newest)."
warn   "- VS Code: Cache, CachedData, workspaceStorage (clears per-workspace state)."
warn   "- Xcode: DerivedData, Archives, iOS DeviceSupport, and unavailable simulators."
warn   "- General: ~/Library/Caches/* (apps will reindex/sign-in again)."
info   "Empty the Trash afterwards to reclaim space."
title  "=================================================="
echo

# ---------- Disk overview (read-only) ----------
title "== Disk overview (read-only) =="
if ask "Show disk overview (df) and a quick scan of big folders?"; then
  df -h || true
  echo
  if ask "Run quick scan of big folders in HOME (uses sudo du)?"; then
    sudo du -sh ~/* ~/Library/* 2>/dev/null | sort -h | tail || true
  fi
else
  warn "Skipped disk overview."
fi
echo

# ---------- Docker (NO VOLUMES) ----------
title "== Docker (NO VOLUMES) =="
if command -v docker >/dev/null 2>&1; then
  if ask "Enter Docker cleanup section (NO VOLUMES)?"; then
    info "Current Docker usage:"
    docker system df -v || true
    echo

    # Trap Ctrl+C inside the Docker section so we don't blindly continue
    DOCKER_ABORT=0
    trap 'warn "Interrupted (Ctrl+C)."; DOCKER_ABORT=1' INT

    # Step 1: images/containers/networks (no volumes)
    if ask "Prune Docker images/containers/networks (NO VOLUMES)?"; then
      warn "Pruning images/containers/networks..."
      time docker system prune -a -f || true   # volumes are NOT pruned unless --volumes is provided
      ok  "Done. Current usage:"
      docker system df -v || true
      echo
    else
      warn "Skipped prune of images/containers/networks."
    fi

    # If interrupted above, decide whether to continue with cache step
    if [[ "$DOCKER_ABORT" = "1" ]]; then
      if ask "Docker prune was interrupted. Continue with build-cache prune?"; then
        DOCKER_ABORT=0
      else
        trap - INT
        warn "Skipping remaining Docker steps."
        echo
      fi
    fi

    # Step 2: Build cache (fast/aged/full) — only if not aborted
    if [[ "$DOCKER_ABORT" = "0" ]]; then
      title "-- Build cache cleanup options --"
      info  "A) Fast: keep about 5GB of cache (usually finishes quickly)"
      info  "B) Aged: delete only cache older than 7 days"
      danger "C) Full: delete ALL build cache (can be very slow)"
      read -r -p "$(printf "%sChoose [A/B/C or Enter to skip]: %s" "${MAGENTA}${BOLD}" "${RESET}")" _choice
      _CHOICE_UPPER="$(printf '%s' "$_choice" | tr '[:lower:]' '[:upper:]')"

      # Auto-detect modern BuildKit prune flags
      _PRUNE_HELP="$(docker buildx prune --help 2>/dev/null || true)"
      if grep -q -- '--max-used-space' <<<"$_PRUNE_HELP"; then
        _FAST_FLAG="--max-used-space=5gb"
      elif grep -q -- '--max-storage' <<<"$_PRUNE_HELP"; then
        _FAST_FLAG="--max-storage=5gb"
      else
        _FAST_FLAG="--keep-storage=5gb"
      fi

      case "$_CHOICE_UPPER" in
        A)
          ok "Keeping ~5GB of cache for speed."
          time docker buildx du || true
          time docker buildx prune --all -f $_FAST_FLAG || true
          ;;
        B)
          ok "Deleting cache older than 7 days."
          time docker buildx du || true
          time docker builder prune --all -f --filter until=168h || true
          ;;
        C)
          danger "Full build cache prune — this can take a long time..."
          time docker builder prune --all -f || true
          ;;
        *)
          warn "Skipped build cache prune."
          ;;
      esac
    fi

    trap - INT
    ok "Docker cleanup complete (volumes untouched). Final usage:"
    docker system df -v || true
  else
    warn "Docker section skipped."
  fi
else
  warn "Docker not found; skipping."
fi
echo

# ---------- Homebrew ----------
title "== Homebrew =="
if command -v brew >/dev/null 2>&1 && ask "DELETE Homebrew old versions/orphans and cache?"; then
  info "Running 'brew cleanup --prune=all -s' and 'brew autoremove'..."
  brew cleanup --prune=all -s || true
  brew autoremove || true
  info "Deleting Homebrew cache folder..."
  rm -rf "$HOME/Library/Caches/Homebrew"
  ok  "Homebrew cleanup complete."
else
  warn "brew not found or section skipped."
fi
echo

# ---------- Gradle / Android build cache ----------
title "== Gradle & Android build cache =="
if ask "DELETE Gradle and Android build caches?"; then
  info "Stopping Gradle daemon and clearing ~/.gradle/caches ..."
  gradle --stop >/dev/null 2>&1 || true
  rm -rf "$HOME/.gradle/caches"/*

  info "Clearing ~/.android/build-cache ..."
  rm -rf "$HOME/.android/build-cache" || true

  ok "Gradle/Android build caches removed."
else
  warn "Skipped Gradle/Android build cache section."
fi
echo

# ---------- Android SDK ----------
title "== Android SDK (tools/platforms/system-images) =="
if ask "DELETE Android SDK cruft (ALL emulator system-images; keep ONLY newest build-tools)?"; then
  ANDROID_HOME="${ANDROID_HOME:-}"
  [[ -z "${ANDROID_HOME}" && -d "$HOME/Library/Android/sdk" ]] && ANDROID_HOME="$HOME/Library/Android/sdk"
  [[ -z "${ANDROID_HOME}" && -d "$HOME/Android/Sdk"       ]] && ANDROID_HOME="$HOME/Android/Sdk"

  if [[ -n "${ANDROID_HOME}" && -d "${ANDROID_HOME}" ]]; then
    info "ANDROID_HOME: ${ANDROID_HOME}"
    size "${ANDROID_HOME}/build-tools" ; size "${ANDROID_HOME}/platforms"
    size "${ANDROID_HOME}/system-images" ; size "${ANDROID_HOME}/platform-tools"

    warn "Deleting ALL emulator system-images (you can re-download later)..."
    rm -rf "${ANDROID_HOME}/system-images" || true

    if [[ -d "${ANDROID_HOME}/build-tools" ]]; then
      info "Keeping ONLY the newest build-tools; deleting older versions..."
      if sort -V </dev/null >/dev/null 2>&1; then
        latest="$(ls -1 "${ANDROID_HOME}/build-tools" | sort -V | tail -n1)"
      else
        latest="$(ls -1 "${ANDROID_HOME}/build-tools" | sort | tail -n1)"
      fi
      for d in "${ANDROID_HOME}/build-tools"/*; do
        [[ "$(basename "$d")" != "$latest" ]] && rm -rf "$d"
      done
      ok "Kept build-tools/${latest}"
    fi
    ok "Android SDK cleanup complete."
  else
    warn "Android SDK not found; skipping."
  fi
else
  warn "Skipped Android SDK section."
fi
echo

# ---------- VS Code ----------
title "== VS Code caches =="
CODE_DIR="$HOME/Library/Application Support/Code"
if [[ -d "$CODE_DIR" ]] && ask "DELETE VS Code Cache, CachedData, and workspaceStorage?"; then
  size "${CODE_DIR}/Cache" ; size "${CODE_DIR}/CachedData"
  size "${CODE_DIR}/User/workspaceStorage" ; size "${CODE_DIR}/User/globalStorage"
  size "$HOME/.vscode/extensions"
  warn "Deleting VS Code Cache, CachedData, workspaceStorage..."
  rm -rf "${CODE_DIR}/Cache" "${CODE_DIR}/CachedData" "${CODE_DIR}/User/workspaceStorage"
  info "Not deleting extensions (~/.vscode/extensions) by design."
  ok  "VS Code cleanup complete."
else
  warn "VS Code dir not found or section skipped."
fi
echo

# ---------- Language/package caches ----------
title "== Package manager caches =="
if ask "DELETE npm/yarn/pnpm/pip caches (will re-download later)?"; then
  if command -v npm  >/dev/null 2>&1; then npm  cache clean --force || true; fi
  if command -v yarn >/dev/null 2>&1; then yarn cache clean        || true; fi
  if command -v pnpm >/dev/null 2>&1; then pnpm store prune        || true; fi
  if command -v pip  >/dev/null 2>&1; then pip  cache purge        || true; fi
  if command -v pip3 >/dev/null 2>&1; then pip3 cache purge        || true; fi
  ok "Package manager caches cleaned."
else
  warn "Skipped package manager caches section."
fi
echo

# ---------- Xcode (includes Archives) ----------
title "== Xcode (includes ARCHIVES) =="
if [[ -d "$HOME/Library/Developer/Xcode" ]] && ask "DELETE Xcode DerivedData, Archives, DeviceSupport, and unavailable simulators?"; then
  size "$HOME/Library/Developer/Xcode/DerivedData"
  size "$HOME/Library/Developer/Xcode/Archives"
  size "$HOME/Library/Developer/Xcode/iOS DeviceSupport"

  warn   "Deleting DerivedData..."
  rm -rf "$HOME/Library/Developer/Xcode/DerivedData"/*

  danger "Deleting ALL Archives (signed/exported builds) ..."
  rm -rf "$HOME/Library/Developer/Xcode/Archives"/*

  warn   "Deleting all iOS DeviceSupport ..."
  rm -rf "$HOME/Library/Developer/Xcode/iOS DeviceSupport"/*

  if command -v xcrun >/dev/null 2>&1; then
    info "Deleting unavailable simulators ..."
    xcrun simctl delete unavailable || true
  fi
  ok "Xcode cleanup complete."
else
  warn "Xcode dir not found or section skipped."
fi
echo

# ---------- General caches ----------
title "== General caches (~/Library/Caches) =="
if ask "DELETE ALL app caches under ~/Library/Caches/* ? (apps may reindex/sign-in again)"; then
  size "$HOME/Library/Caches"
  rm -rf "$HOME/Library/Caches"/*
  ok "General caches cleared."
else
  warn "Skipped general caches section."
fi
echo

title "== Final step =="
info  "Empty your Trash to actually reclaim disk space."
ok    "All done. Consider rerunning 'df -h' to see freed space."
info  "Thank you for using this cleanup script!"
exit 0
# End of script
