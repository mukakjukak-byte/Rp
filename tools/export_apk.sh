#!/bin/bash
# Сборка APK: номер версии растёт сам, подпись — постоянным ключом (тот же ключ = обновление без удаления).
# Ключ: файл debug.keystore (пароль android, alias androiddebugkey) задаётся в настройках редактора Godot
# (export/android/debug_keystore). В репозиторий ключ НЕ кладём — репозиторий публичный.
set -e
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
code=$(grep -oP '^version/code=\K[0-9]+' export_presets.cfg)
code=$((code + 1))
sed -i "s/^version\/code=.*/version\/code=$code/; s/^version\/name=.*/version\/name=\"0.1.$code\"/" export_presets.cfg
rm -f apk/MultiCityRP.apk apk/MultiCityRP.apk.idsig apk/MultiCityRP.zip
"$GODOT" --headless --export-debug "Android" apk/MultiCityRP.apk
# всё, что игра грузит по имени (машины, звуки), должно попасть в APK — иначе на телефоне этого просто нет
for need in assets/vehicles/ assets/audio/car/ assets/models/characters/man_toon; do
	unzip -l apk/MultiCityRP.apk | grep -q "$need" || { echo "В APK нет $need — проверь include_filter в export_presets.cfg"; exit 1; }
done
(cd apk && zip -q MultiCityRP.zip MultiCityRP.apk)
echo "APK версия 0.1.$code (code $code)"
