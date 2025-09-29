
---

````markdown
# 🧹 macOS Dev Cleanup Script 🚀

A powerful, interactive developer cleanup script for macOS that reclaims disk space by removing temporary files, caches, and unused development artifacts — **without touching your personal code or data**.

Designed for developers who want to clean their dev environments **safely**, this script offers **section-by-section confirmation prompts**, letting you stay in control of exactly what gets deleted.

---

## ✨ Features

- 🔍 **Interactive per-section cleanup** — Nothing is deleted without your permission.
- 🐳 **Docker cleanup (no volumes)** — Removes unused images, containers, networks, and optionally build caches.
- 🍺 **Homebrew cleanup** — Prunes old versions, orphans, and Homebrew cache.
- 🤖 **Gradle & Android build caches** — Clears `.gradle` and `.android/build-cache`.
- 📱 **Android SDK pruning** — Deletes all emulator system-images and older build-tools (keeps only the newest).
- 🧠 **VS Code cleanup** — Clears `Cache`, `CachedData`, and per-workspace state from `workspaceStorage`.
- 🧰 **Xcode cleanup** — Removes `DerivedData`, `Archives`, `DeviceSupport`, and unavailable simulators.
- 📦 **Package manager cache cleanup** — npm, yarn, pnpm, pip, and pip3.
- 🗂️ **General macOS cache cleanup** — Empties `~/Library/Caches/*` (apps will reindex/sign in again).
- 📈 **Disk space preview** — Optionally view `df` output and a summary of large folders in your system.

---

## ✅ Safety First

- ❗ **Destructive actions only run with your confirmation**
- 🔒 **Script does not delete your source code, projects, or personal files**
- 🛑 Uses `trap` to safely handle `Ctrl+C` interruptions (especially in Docker cleanup)
- 📖 Each major deletion step is explained before execution
- 🌈 Works even without full terminal color support

---

## 🛠️ Usage

Make the script executable:

```bash
chmod +x dev-clean.sh
````

Run the script:

```bash
./dev-clean.sh
```

Follow the interactive prompts.

---

## 💬 Notes

* 💡 This script is ideal for freeing up space before backups, upgrades, or CI/CD issues.
* 🗑️ **Don’t forget to empty your Trash after running** to reclaim actual disk space.
* ⚠️ Use wisely — especially the **Xcode** and **Android SDK** sections, which remove build artifacts that may take time to restore.

---

## 🧪 Tested On

* ✅ macOS 12+ (Monterey, Ventura, Sonoma)
* ✅ Docker (with BuildKit support)
* ✅ Homebrew
* ✅ Android Studio
* ✅ Xcode
* ✅ VS Code

---

## 📎 License

This script is open for **personal and team use**.
Attribution welcome but not required.
Use at your own risk.

---

## 📦 Part of [DevKitX](https://github.com/your-username/DevKitX)

A growing toolbox of scripts to clean, optimize, and automate your development environment on macOS.

