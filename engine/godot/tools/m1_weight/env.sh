# the stand-in M1 driver, sourced by weigh.sh and game.sh: unpacked once from the project's files into M1_DIR (README.md)
: "${GODOT:?set GODOT to the Godot binary}"
export M1_DIR=${M1_DIR:-/tmp/m1_weight}; P=/mnt/project-files/tools/m1_weight/driver.tgz
[ -f "$M1_DIR/icd.json" ] || { mkdir -p "$M1_DIR"; tar xzf "$P" -C "$M1_DIR" || exit 1
  printf '{"ICD":{"api_version":"1.4.318","library_arch":"64","library_path":"%s/libvulkan_asahi.so"},"file_format_version":"1.0.1"}' "$M1_DIR" > "$M1_DIR/icd.json"; }
export VK_ICD_FILENAMES=$M1_DIR/icd.json MESA_VK_WSI_DEBUG=sw MESA_VK_WSI_HEADLESS_SWAPCHAIN=1 MESA_SHADER_CACHE_DISABLE=true AGX_CPU_COPY=1 AGX_SPV_DIR=$M1_DIR/spv
export AGX_SHIM=$M1_DIR/libasahi_noop_drm_shim.so; mkdir -p "$AGX_SPV_DIR"
miss=$(ldd "$M1_DIR/libvulkan_asahi.so" | awk '/not found/{print $1}'); [ -z "$miss" ] || { echo "the stand-in driver lacks $miss (apt-get install libxcb-keysyms1): Godot would fall back to OpenGL and weigh nothing" >&2; exit 1; }
